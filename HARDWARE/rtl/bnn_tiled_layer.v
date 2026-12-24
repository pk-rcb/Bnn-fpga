`timescale 1ns / 1ps
// Generic folded BNN layer. Parallel lanes process one tile per clock;
// synchronous weight ROM, registered balanced sum tree, and accumulator.
// Data must remain stable between accepted start and done. Tail features
// and padded neurons are ignored. No overlap between independent samples.
module bnn_tiled_layer #(
    parameter integer INPUTS = 19,
    parameter integer OUTPUTS = 64,
    parameter integer IN_BITS = 16,     // 16 for numerical input, 1 for binary
    parameter integer ACC_BITS = 21,
    parameter integer PARAM_BITS = 21, // threshold or final bias/logit width
    parameter integer IS_OUTPUT = 0,
    parameter integer RESULT_BITS = (IS_OUTPUT != 0 ? PARAM_BITS : 1),
    parameter integer OUT_FRAC = 24,
    parameter integer LANES = 8,
    parameter integer TILE = 16,       // power of two
    parameter WEIGHT_FILE = "weights.mem",
    parameter PARAM_FILE = "params.mem"
)(
    input  wire i_clk,
    input  wire i_rst,
    input  wire i_start,
    input  wire [INPUTS*IN_BITS-1:0] i_data,
    output wire o_ready,
    output wire o_done,
    output wire [OUTPUTS*RESULT_BITS-1:0] o_values
);
    localparam integer CHUNKS = (INPUTS+TILE-1)/TILE;
    localparam integer GROUPS = (OUTPUTS+LANES-1)/LANES;
    localparam integer ROM_DEPTH = GROUPS*CHUNKS;
    localparam integer CHUNK_BITS = (CHUNKS>1 ? $clog2(CHUNKS) : 1);
    localparam integer GROUP_BITS = (GROUPS>1 ? $clog2(GROUPS) : 1);
    localparam integer ADDR_BITS = (ROM_DEPTH>1 ? $clog2(ROM_DEPTH) : 1);
    localparam integer LAST_VALID = INPUTS-(CHUNKS-1)*TILE;
    localparam [2:0] IDLE=3'd0, GROUP_INIT=3'd1, STREAM=3'd2,
                     DRAIN=3'd3, WRITE=3'd4, DONE=3'd5;

    reg [2:0] r_state, w_next_state;
    reg [CHUNK_BITS-1:0] r_chunk;
    reg [GROUP_BITS-1:0] r_group;
    reg [ADDR_BITS-1:0] r_rom_addr;

    // Each ROM word contains all LANES rows for one fan-in tile.
    (* rom_style = "block" *) reg [LANES*TILE-1:0] r_weight_rom [0:ROM_DEPTH-1];
    (* rom_style = "distributed" *) reg [LANES*PARAM_BITS-1:0] r_param_rom [0:GROUPS-1];
    initial begin
        $readmemh(WEIGHT_FILE, r_weight_rom);
        $readmemh(PARAM_FILE, r_param_rom);
    end

    wire [CHUNKS*TILE*IN_BITS-1:0] w_padded_data =
        {{(CHUNKS*TILE*IN_BITS-INPUTS*IN_BITS){1'b0}}, i_data};
    wire [TILE*IN_BITS-1:0] w_chunk_data =
        w_padded_data[r_chunk*TILE*IN_BITS +: TILE*IN_BITS];
    wire [TILE-1:0] w_feature_mask;
    genvar f;
    generate for (f=0; f<TILE; f=f+1) begin: g_mask
        assign w_feature_mask[f] = (f < LAST_VALID) || (r_chunk != CHUNKS-1);
    end endgenerate

    reg [LANES*TILE-1:0] r_weight_s1;
    reg [TILE*IN_BITS-1:0] r_data_s1;
    reg [TILE-1:0] r_mask_s1;
    reg r_valid_s1, r_last_s1, r_valid_s2, r_last_s2;
    reg [LANES*PARAM_BITS-1:0] r_parameter_word;
    reg signed [ACC_BITS-1:0] r_partial_s2 [0:LANES-1];
    reg signed [ACC_BITS-1:0] r_acc [0:LANES-1];
    wire signed [ACC_BITS-1:0] w_partial [0:LANES-1];
    wire [LANES*RESULT_BITS-1:0] w_group_result;

    assign o_ready = (r_state == IDLE) && !i_rst;
    assign o_done = (r_state == DONE) && !i_rst;

    always @* begin
        w_next_state = r_state;
        case (r_state)
            IDLE:       if (i_start) w_next_state = GROUP_INIT;
            GROUP_INIT: w_next_state = STREAM;
            STREAM:    if (r_chunk == CHUNKS-1) w_next_state = DRAIN;
            DRAIN:     if (r_valid_s2 && r_last_s2) w_next_state = WRITE;
            WRITE:     if (r_group == GROUPS-1) w_next_state = DONE;
                       else w_next_state = GROUP_INIT;
            DONE:       w_next_state = IDLE;
            default:    w_next_state = IDLE;
        endcase
    end

    // Only control flops are reset globally. Result registers are fully
    // overwritten before done; accumulation is cleared at each group start.
    always @(posedge i_clk) begin
        if (i_rst) begin
            r_state <= IDLE;
            r_group <= 0;
            r_chunk <= 0;
            r_rom_addr <= 0;
            r_valid_s1 <= 1'b0;
            r_valid_s2 <= 1'b0;
            r_last_s1 <= 1'b0;
            r_last_s2 <= 1'b0;
        end else begin
            r_state <= w_next_state;
            r_valid_s1 <= (r_state == STREAM);
            r_last_s1 <= (r_state == STREAM) && (r_chunk == CHUNKS-1);
            r_valid_s2 <= r_valid_s1;
            r_last_s2 <= r_last_s1;
            if ((r_state == IDLE) && i_start) begin
                r_group <= 0;
                r_rom_addr <= 0;
            end
            if (r_state == GROUP_INIT) r_chunk <= 0;
            if (r_state == STREAM) begin
                if (r_chunk != CHUNKS-1) r_chunk <= r_chunk + 1'b1;
                r_rom_addr <= r_rom_addr + 1'b1;
            end
            if ((r_state == WRITE) && (r_group != GROUPS-1))
                r_group <= r_group + 1'b1;
        end
    end

    // Synchronous ROM and input tile capture. The weight ROM is internal
    // to the synthesized accelerator; stimulus/golden memories are not.
    always @(posedge i_clk) begin
        if (!i_rst && (r_state == GROUP_INIT))
            r_parameter_word <= r_param_rom[r_group];
        if (!i_rst && (r_state == STREAM)) begin
            r_weight_s1 <= r_weight_rom[r_rom_addr];
            r_data_s1 <= w_chunk_data;
            r_mask_s1 <= w_feature_mask;
        end
    end

    genvar lane, leaf, node;
    generate for (lane=0; lane<LANES; lane=lane+1) begin: g_lane
        wire signed [ACC_BITS-1:0] w_tree [0:2*TILE-2];
        for (leaf=0; leaf<TILE; leaf=leaf+1) begin: g_leaf
            if (IN_BITS == 1) begin: g_binary
                localparam signed [ACC_BITS-1:0] PLUS_ONE = 1;
                assign w_tree[TILE-1+leaf] = (r_mask_s1[leaf] &&
                    (r_data_s1[leaf] == r_weight_s1[lane*TILE+leaf])) ? PLUS_ONE : {ACC_BITS{1'b0}};
            end else begin: g_numeric
                wire signed [ACC_BITS-1:0] w_input_extended =
                    $signed(r_data_s1[leaf*IN_BITS +: IN_BITS]);
                assign w_tree[TILE-1+leaf] = !r_mask_s1[leaf] ? {ACC_BITS{1'b0}} :
                    (r_weight_s1[lane*TILE+leaf] ? w_input_extended : -w_input_extended);
            end
        end
        // Power-of-two balanced addition tree instead of a serial adder chain.
        for (node=0; node<TILE-1; node=node+1) begin: g_node
            assign w_tree[node] = w_tree[2*node+1] + w_tree[2*node+2];
        end
        if (IN_BITS == 1) begin: g_popcount
            // Dot product = twice the XNOR match count - valid fan-in.
            wire signed [ACC_BITS:0] w_match_count = $signed(w_tree[0]);
            wire signed [ACC_BITS:0] w_valid_count = r_last_s1 ? LAST_VALID : TILE;
            wire signed [ACC_BITS:0] w_binary_dot = (w_match_count <<< 1) - w_valid_count;
            assign w_partial[lane] = w_binary_dot[ACC_BITS-1:0];
        end else begin: g_numeric_sum
            assign w_partial[lane] = w_tree[0];
        end

        always @(posedge i_clk) begin
            if (!i_rst) begin
                if (r_valid_s1) r_partial_s2[lane] <= w_partial[lane];
                if (r_state == GROUP_INIT) r_acc[lane] <= 0;
                else if (r_valid_s2) r_acc[lane] <= r_acc[lane] + r_partial_s2[lane];
            end
        end

        if (IS_OUTPUT != 0) begin: g_score
            wire signed [PARAM_BITS-1:0] w_extended = $signed(r_acc[lane]);
            wire signed [PARAM_BITS-1:0] w_bias =
                $signed(r_parameter_word[lane*PARAM_BITS +: PARAM_BITS]);
            wire signed [PARAM_BITS-1:0] w_score = (w_extended <<< OUT_FRAC) + w_bias;
            assign w_group_result[lane*RESULT_BITS +: RESULT_BITS] = w_score;
        end else begin: g_threshold
            wire signed [PARAM_BITS-1:0] w_threshold =
                $signed(r_parameter_word[lane*PARAM_BITS +: PARAM_BITS]);
            assign w_group_result[lane] = ($signed(r_acc[lane]) >= w_threshold);
        end
    end endgenerate

    // Constant-address writes avoid creating a variable-wide output shifter.
    genvar neuron;
    generate for (neuron=0; neuron<OUTPUTS; neuron=neuron+1) begin: g_result
        reg [RESULT_BITS-1:0] r_value;
        always @(posedge i_clk) begin
            if (!i_rst && (r_state==WRITE) && (r_group==neuron/LANES))
                r_value <= w_group_result[(neuron%LANES)*RESULT_BITS +: RESULT_BITS];
        end
        assign o_values[neuron*RESULT_BITS +: RESULT_BITS] = r_value;
    end endgenerate
endmodule
