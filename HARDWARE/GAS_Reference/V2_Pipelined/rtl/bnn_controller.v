`timescale 1ns / 1ps

// GAS BNN transaction controller.
// Accept a sample only when ready; capture the combinational result
// one clock after the input register is loaded. Done marks a valid result.
module bnn_controller (
    input  wire i_clk,
    input  wire i_rst,
    input  wire i_start,
    input  wire i_params_ready,

    output wire o_ready,
    output wire o_busy,
    output wire o_done,
    output wire o_capture_input,
    output wire o_capture_result
);

    localparam [1:0] WAIT_PARAMS = 2'd0;
    localparam [1:0] IDLE        = 2'd1;
    localparam [1:0] EXECUTE     = 2'd2;
    localparam [1:0] DONE        = 2'd3;

    reg [1:0] r_state;
    reg [1:0] w_next_state;

    // Synchronous, active-high state reset.
    always @(posedge i_clk) begin
        if (i_rst)
            r_state <= WAIT_PARAMS;
        else
            r_state <= w_next_state;
    end

    // Next-state logic.
    always @(*) begin
        w_next_state = r_state;

        case (r_state)
            WAIT_PARAMS: begin
                if (i_params_ready)
                    w_next_state = IDLE;
            end

            IDLE: begin
                if (!i_params_ready)
                    w_next_state = WAIT_PARAMS;
                else if (i_start)
                    w_next_state = EXECUTE;
            end

            EXECUTE: begin
                if (i_params_ready)
                    w_next_state = DONE;
                else
                    w_next_state = WAIT_PARAMS;
            end

            DONE: begin
                if (i_params_ready)
                    w_next_state = IDLE;
                else
                    w_next_state = WAIT_PARAMS;
            end

            default: w_next_state = WAIT_PARAMS;
        endcase
    end

    // Status and synchronous register enables for the top-level engine.
    assign o_ready          = !i_rst && i_params_ready && (r_state == IDLE);
    assign o_busy           = !i_rst && (r_state == EXECUTE);
    assign o_done           = !i_rst && (r_state == DONE);

    assign o_capture_input  = o_ready && i_start;
    assign o_capture_result = o_busy && i_params_ready;

endmodule
