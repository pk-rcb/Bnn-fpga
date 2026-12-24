`timescale 1ns / 1ps

// GAS BNN pipelined inference core: parameter ROMs, controller, and datapath.
// One transaction at a time, four clock intervals from sample capture to result.
// Accept i_x_flat on a rising edge with i_start and o_ready asserted.
// o_done pulses for one cycle when o_predicted_class is updated.
module bnn_top_pipelined (
    input  wire         i_clk,
    input  wire         i_rst,
    input  wire         i_start,
    input  wire [303:0] i_x_flat,

    output wire         o_params_ready,
    output wire         o_ready,
    output wire         o_busy,
    output wire         o_done,
    output reg  [3:0]   o_predicted_class
);

    // Packed trained parameters loaded from the six ROM IPs.
    wire [1215:0] w_fc1_weights;
    wire [1343:0] w_fc1_thresholds;
    wire [2047:0] w_fc2_weights;
    wire [255:0]  w_fc2_thresholds;
    wire [319:0]  w_fc3_weights;
    wire [319:0]  w_fc3_bias;
    wire          w_params_ready;

    // Transaction control and registered sample.
    wire          w_capture_input;
    wire          w_capture_fc1;
    wire          w_capture_fc2;
    wire          w_capture_fc3;
    wire          w_capture_result;
    reg  [303:0]  r_x_flat;

    // Datapath intermediate outputs retained for RTL verification.
    wire [63:0]  w_fc1_activation_bits;
    wire [31:0]  w_fc2_activation_bits;
    wire [319:0] w_logits_flat;
    wire [3:0]   w_predicted_class;

    assign o_params_ready = w_params_ready;

    parameter_memory u_parameter_memory (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .o_fc1_weights(w_fc1_weights),
        .o_fc1_thresholds(w_fc1_thresholds),
        .o_fc2_weights(w_fc2_weights),
        .o_fc2_thresholds(w_fc2_thresholds),
        .o_fc3_weights(w_fc3_weights),
        .o_fc3_bias(w_fc3_bias),
        .o_ready(w_params_ready)
    );

    bnn_controller_pipelined u_controller (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_start(i_start),
        .i_params_ready(w_params_ready),
        .o_ready(o_ready),
        .o_busy(o_busy),
        .o_done(o_done),
        .o_capture_input(w_capture_input),
        .o_capture_fc1(w_capture_fc1),
        .o_capture_fc2(w_capture_fc2),
        .o_capture_fc3(w_capture_fc3),
        .o_capture_result(w_capture_result)
    );

    bnn_datapath_pipelined u_datapath (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_capture_fc1(w_capture_fc1),
        .i_capture_fc2(w_capture_fc2),
        .i_capture_fc3(w_capture_fc3),
        .i_x_flat(r_x_flat),
        .i_fc1_weights(w_fc1_weights),
        .i_fc1_thresholds(w_fc1_thresholds),
        .i_fc2_weights(w_fc2_weights),
        .i_fc2_thresholds(w_fc2_thresholds),
        .i_fc3_weights(w_fc3_weights),
        .i_fc3_bias(w_fc3_bias),
        .o_fc1_activation_bits(w_fc1_activation_bits),
        .o_fc2_activation_bits(w_fc2_activation_bits),
        .o_logits_flat(w_logits_flat),
        .o_predicted_class(w_predicted_class)
    );

    // Input register isolates the in-flight sample from external changes.
    // Output register retains the last completed prediction until reset
    // or a subsequent completed transaction.
    always @(posedge i_clk) begin
        if (i_rst) begin
            r_x_flat          <= 304'd0;
            o_predicted_class <= 4'd0;
        end else begin
            if (w_capture_input)
                r_x_flat <= i_x_flat;

            if (w_capture_result)
                o_predicted_class <= w_predicted_class;
        end
    end

endmodule
