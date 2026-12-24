`timescale 1ns / 1ps

// GAS BNN layer-wise pipeline transaction controller.
// One sample is in flight at a time. Parameters must remain ready
// throughout the four compute stages. DONE marks the registered result.
module bnn_controller_pipelined (
    input  wire i_clk,
    input  wire i_rst,
    input  wire i_start,
    input  wire i_params_ready,

    output wire o_ready,
    output wire o_busy,
    output wire o_done,
    output wire o_capture_input,
    output wire o_capture_fc1,
    output wire o_capture_fc2,
    output wire o_capture_fc3,
    output wire o_capture_result
);

    localparam [2:0] WAIT_PARAMS = 3'd0;
    localparam [2:0] IDLE        = 3'd1;
    localparam [2:0] EXEC_FC1    = 3'd2;
    localparam [2:0] EXEC_FC2    = 3'd3;
    localparam [2:0] EXEC_FC3    = 3'd4;
    localparam [2:0] EXEC_ARGMAX = 3'd5;
    localparam [2:0] DONE        = 3'd6;

    reg [2:0] r_state;
    reg [2:0] w_next_state;
    wire      w_compute_active;

    // Synchronous active-high reset.
    always @(posedge i_clk) begin
        if (i_rst)
            r_state <= WAIT_PARAMS;
        else
            r_state <= w_next_state;
    end

    // Parameter loss aborts an unfinished transaction.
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
                    w_next_state = EXEC_FC1;
            end

            EXEC_FC1:
                w_next_state = i_params_ready ? EXEC_FC2 : WAIT_PARAMS;

            EXEC_FC2:
                w_next_state = i_params_ready ? EXEC_FC3 : WAIT_PARAMS;

            EXEC_FC3:
                w_next_state = i_params_ready ? EXEC_ARGMAX : WAIT_PARAMS;

            EXEC_ARGMAX:
                w_next_state = i_params_ready ? DONE : WAIT_PARAMS;

            DONE:
                w_next_state = i_params_ready ? IDLE : WAIT_PARAMS;

            default:
                w_next_state = WAIT_PARAMS;
        endcase
    end

    assign w_compute_active = (r_state == EXEC_FC1) ||
                              (r_state == EXEC_FC2) ||
                              (r_state == EXEC_FC3) ||
                              (r_state == EXEC_ARGMAX);

    // Preserve the original external transaction handshake.
    assign o_ready = !i_rst && i_params_ready && (r_state == IDLE);
    assign o_busy  = !i_rst && w_compute_active;
    assign o_done  = !i_rst && (r_state == DONE);

    // Capture enables are sampled on the rising edge ending each stage.
    // Reset or parameter loss prevents any in-flight result from advancing.
    assign o_capture_input  = o_ready && i_start;
    assign o_capture_fc1    = !i_rst && i_params_ready && (r_state == EXEC_FC1);
    assign o_capture_fc2    = !i_rst && i_params_ready && (r_state == EXEC_FC2);
    assign o_capture_fc3    = !i_rst && i_params_ready && (r_state == EXEC_FC3);
    assign o_capture_result = !i_rst && i_params_ready && (r_state == EXEC_ARGMAX);

endmodule
