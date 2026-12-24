`timescale 1ns / 1ps

// GAS test-set evaluation controller.
// The two ROMs have a one-clock read latency and share o_rom_addr.
// The BNN accepts o_bnn_start on a rising edge when i_bnn_ready is high.
// All counters are cleared on reset or a new dataset run.
module dataset_controller (
    input  wire         i_clk,
    input  wire         i_rst,
    input  wire         i_start,

    // Dataset ROM outputs.
    output reg  [10:0]  o_rom_addr,
    input  wire [303:0] i_x_data,
    input  wire [3:0]   i_y_data,

    // BNN inference interface.
    input  wire         i_bnn_ready,
    input  wire         i_bnn_done,
    input  wire [3:0]   i_predicted_class,
    output wire         o_bnn_start,
    output wire [303:0] o_bnn_x_flat,

    // Dataset-level status and counters.
    output wire         o_busy,
    output wire         o_done,
    output reg  [10:0]  o_processed_count,
    output reg  [10:0]  o_correct_count,
    output reg  [10:0]  o_incorrect_count,

    // Per-sample debug/result interface for verification.
    output reg          o_result_valid,
    output reg  [10:0]  o_result_index,
    output reg  [3:0]   o_result_prediction,
    output reg  [3:0]   o_result_label
);

    localparam [10:0] LAST_ADDR = 11'd1106;

    localparam [2:0] IDLE        = 3'd0;
    localparam [2:0] READ_ROM    = 3'd1;
    localparam [2:0] CAPTURE_ROM = 3'd2;
    localparam [2:0] ISSUE      = 3'd3;
    localparam [2:0] WAIT_RESULT = 3'd4;
    localparam [2:0] FINISHED    = 3'd5;

    reg [2:0]    r_state;
    reg [2:0]    w_next_state;
    reg [303:0]  r_x_flat;
    reg [3:0]    r_label;

    wire w_new_run;
    wire w_count_result;

    assign o_busy = !i_rst &&
                    (r_state != IDLE) && (r_state != FINISHED);
    // Sticky completion flag; hold counters until reset or a new run.
    assign o_done = !i_rst && (r_state == FINISHED);

    assign w_new_run = !i_rst && i_start &&
                       ((r_state == IDLE) || (r_state == FINISHED));
    assign o_bnn_start = !i_rst && (r_state == ISSUE) && i_bnn_ready;
    assign o_bnn_x_flat = r_x_flat;
    assign w_count_result = !i_rst && (r_state == WAIT_RESULT) && i_bnn_done;

    // FSM state register: synchronous active-high reset.
    always @(posedge i_clk) begin
        if (i_rst)
            r_state <= IDLE;
        else
            r_state <= w_next_state;
    end

    always @(*) begin
        w_next_state = r_state;
        case (r_state)
            IDLE, FINISHED: begin
                if (i_start)
                    w_next_state = READ_ROM;
            end
            READ_ROM: begin
                // Allow both synchronous ROMs to sample the current address.
                w_next_state = CAPTURE_ROM;
            end
            CAPTURE_ROM: begin
                // Register both ROM words before requesting inference.
                w_next_state = ISSUE;
            end
            ISSUE: begin
                if (i_bnn_ready)
                    w_next_state = WAIT_RESULT;
            end
            WAIT_RESULT: begin
                if (i_bnn_done) begin
                    if (o_rom_addr == LAST_ADDR)
                        w_next_state = FINISHED;
                    else
                        w_next_state = READ_ROM;
                end
            end
            default: w_next_state = IDLE;
        endcase
    end

    // ROM data capture, address advancement, and evaluation counters.
    always @(posedge i_clk) begin
        if (i_rst) begin
            o_rom_addr          <= 11'd0;
            r_x_flat            <= 304'd0;
            r_label             <= 4'd0;
            o_processed_count   <= 11'd0;
            o_correct_count     <= 11'd0;
            o_incorrect_count   <= 11'd0;
            o_result_valid      <= 1'b0;
            o_result_index      <= 11'd0;
            o_result_prediction <= 4'd0;
            o_result_label      <= 4'd0;
        end else begin
            // A one-clock result record is emitted for each completed sample.
            o_result_valid <= 1'b0;

            if (w_new_run) begin
                o_rom_addr        <= 11'd0;
                o_processed_count <= 11'd0;
                o_correct_count   <= 11'd0;
                o_incorrect_count <= 11'd0;
            end else if (r_state == CAPTURE_ROM) begin
                r_x_flat <= i_x_data;
                r_label  <= i_y_data;
            end else if (w_count_result) begin
                o_processed_count <= o_processed_count + 11'd1;
                if (i_predicted_class == r_label)
                    o_correct_count <= o_correct_count + 11'd1;
                else
                    o_incorrect_count <= o_incorrect_count + 11'd1;

                o_result_valid      <= 1'b1;
                o_result_index      <= o_rom_addr;
                o_result_prediction <= i_predicted_class;
                o_result_label      <= r_label;

                // Never address past the final dataset sample.
                if (o_rom_addr != LAST_ADDR)
                    o_rom_addr <= o_rom_addr + 11'd1;
            end
        end
    end
endmodule
