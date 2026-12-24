`timescale 1ns / 1ps
// One-sample-at-a-time stage-pipelined, tiled BNN inference core.
// Two or three FC layers, with registered hidden activations and logits.
// Valid outputs are retained until overwritten by the next transaction.
// i_rst is active-high synchronous. Start is accepted only when o_ready.
module bnn_benchmark_core #(
    parameter integer FEATURES=19, HIDDEN1=64, HIDDEN2=32, CLASSES=10,
    parameter integer INPUT_BITS=16, LABEL_BITS=4,
    parameter integer FC1_ACC=21, FC2_ACC=8, LOGIT_BITS=32,
    parameter integer BIAS_FRAC=24, LANES=8, INPUT_TILE=16, BINARY_TILE=32,
    parameter integer H2_PORT=(HIDDEN2>0 ? HIDDEN2 : 1),
    parameter integer LAST_H=(HIDDEN2>0 ? HIDDEN2 : HIDDEN1),
    parameter integer OUT_ACC=$clog2(LAST_H+1)+1,
    parameter FC1_WEIGHTS="fc1_weight_tiles.mem",
    parameter FC1_PARAMS="fc1_param_tiles.mem",
    parameter FC2_WEIGHTS="fc2_weight_tiles.mem",
    parameter FC2_PARAMS="fc2_param_tiles.mem",
    parameter OUT_WEIGHTS="output_weight_tiles.mem",
    parameter OUT_PARAMS="output_param_tiles.mem"
)(
    input wire i_clk, i_rst, i_start,
    input wire [FEATURES*INPUT_BITS-1:0] i_x_flat,
    output wire o_ready, o_busy, o_done,
    output wire [HIDDEN1-1:0] o_hidden1,
    output wire [H2_PORT-1:0] o_hidden2,
    output wire [CLASSES*LOGIT_BITS-1:0] o_logits,
    output wire [LABEL_BITS-1:0] o_prediction
);
    localparam [3:0] IDLE=4'd0, START_H1=4'd1, WAIT_H1=4'd2,
                     START_H2=4'd3, WAIT_H2=4'd4, START_OUT=4'd5,
                     WAIT_OUT=4'd6, ARGMAX=4'd7, DONE=4'd8;
    reg [3:0] r_state, w_next_state;
    reg [FEATURES*INPUT_BITS-1:0] r_input;
    reg [LABEL_BITS-1:0] r_prediction;
    reg [LABEL_BITS-1:0] w_prediction;
    reg signed [LOGIT_BITS-1:0] w_best, w_candidate;
    integer cls;
    wire w_h1_done, w_h2_done, w_out_done;
    wire [LAST_H-1:0] w_last_hidden;

    assign o_ready=(r_state==IDLE) && !i_rst;
    assign o_busy=(r_state!=IDLE) && (r_state!=DONE) && !i_rst;
    assign o_done=(r_state==DONE) && !i_rst;
    assign o_prediction=r_prediction;

    always @* begin
        w_next_state=r_state;
        case(r_state)
            IDLE:      if(i_start) w_next_state=START_H1;
            START_H1:  w_next_state=WAIT_H1;
            WAIT_H1:   if(w_h1_done) begin
                            if(HIDDEN2>0) w_next_state=START_H2;
                            else w_next_state=START_OUT;
                       end
            START_H2:  w_next_state=WAIT_H2;
            WAIT_H2:   if(w_h2_done) w_next_state=START_OUT;
            START_OUT: w_next_state=WAIT_OUT;
            WAIT_OUT:  if(w_out_done) w_next_state=ARGMAX;
            ARGMAX:    w_next_state=DONE;
            DONE:      w_next_state=IDLE;
            default:   w_next_state=IDLE;
        endcase
    end

    always @* begin
        w_prediction=0;
        w_best=$signed(o_logits[0 +: LOGIT_BITS]);
        w_candidate=w_best;
        for(cls=1; cls<CLASSES; cls=cls+1) begin
            w_candidate=$signed(o_logits[cls*LOGIT_BITS +: LOGIT_BITS]);
            if(w_candidate>w_best) begin // strict: lowest index wins ties
                w_best=w_candidate;
                w_prediction=cls[LABEL_BITS-1:0];
            end
        end
    end
    always @(posedge i_clk) begin
        if(i_rst) begin
            r_state<=IDLE;
            r_prediction<=0;
        end else begin
            r_state<=w_next_state;
            if((r_state==IDLE)&&i_start) r_input<=i_x_flat;
            if(r_state==ARGMAX) r_prediction<=w_prediction;
        end
    end

    bnn_tiled_layer #(.INPUTS(FEATURES),.OUTPUTS(HIDDEN1),.IN_BITS(INPUT_BITS),
        .ACC_BITS(FC1_ACC),.PARAM_BITS(FC1_ACC),.LANES(LANES),.TILE(INPUT_TILE),
        .WEIGHT_FILE(FC1_WEIGHTS),.PARAM_FILE(FC1_PARAMS)) u_fc1 (
        .i_clk(i_clk),.i_rst(i_rst),.i_start(r_state==START_H1),.i_data(r_input),
        .o_ready(),.o_done(w_h1_done),.o_values(o_hidden1));

    generate if(HIDDEN2>0) begin: g_two_hidden
        bnn_tiled_layer #(.INPUTS(HIDDEN1),.OUTPUTS(HIDDEN2),.IN_BITS(1),
            .ACC_BITS(FC2_ACC),.PARAM_BITS(FC2_ACC),.LANES(LANES),.TILE(BINARY_TILE),
            .WEIGHT_FILE(FC2_WEIGHTS),.PARAM_FILE(FC2_PARAMS)) u_fc2 (
            .i_clk(i_clk),.i_rst(i_rst),.i_start(r_state==START_H2),.i_data(o_hidden1),
            .o_ready(),.o_done(w_h2_done),.o_values(o_hidden2));
        assign w_last_hidden=o_hidden2;
    end else begin: g_single_hidden
        assign o_hidden2={H2_PORT{1'b0}};
        assign w_h2_done=1'b0;
        assign w_last_hidden=o_hidden1;
    end endgenerate

    bnn_tiled_layer #(.INPUTS(LAST_H),.OUTPUTS(CLASSES),.IN_BITS(1),
        .ACC_BITS(OUT_ACC),.PARAM_BITS(LOGIT_BITS),.IS_OUTPUT(1),.OUT_FRAC(BIAS_FRAC),
        .LANES(LANES),.TILE(BINARY_TILE),.WEIGHT_FILE(OUT_WEIGHTS),.PARAM_FILE(OUT_PARAMS)) u_output (
        .i_clk(i_clk),.i_rst(i_rst),.i_start(r_state==START_OUT),.i_data(w_last_hidden),
        .o_ready(),.o_done(w_out_done),.o_values(o_logits));
endmodule
