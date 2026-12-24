`timescale 1ns / 1ps
// Run with HARDWARE as the tool working directory, or override ROM_DIR.
// Generated configuration: statlog_heart/256-128. Do not edit manually.
module bnn_statlog_heart_256_128 #(
    parameter ROM_DIR = "parameters/statlog_heart/256-128/tiles"
) (
    input wire i_clk, i_rst, i_start,
    input wire [207:0] i_x_flat,
    output wire o_ready, o_busy, o_done,
    output wire [255:0] o_hidden1,
    output wire [127:0] o_hidden2,
    output wire [65:0] o_logits,
    output wire [0:0] o_prediction
);
    bnn_benchmark_core #(
        .FEATURES(13), .HIDDEN1(256), .HIDDEN2(128), .CLASSES(2),
        .INPUT_BITS(16), .LABEL_BITS(1), .FC1_ACC(20), .FC2_ACC(10),
        .LOGIT_BITS(33), .BIAS_FRAC(24), .LANES(8),
        .INPUT_TILE(16), .BINARY_TILE(32),
        .FC1_WEIGHTS({ROM_DIR, "/fc1_weight_tiles.mem"}), .FC1_PARAMS({ROM_DIR, "/fc1_param_tiles.mem"}),
        .FC2_WEIGHTS({ROM_DIR, "/fc2_weight_tiles.mem"}),
        .FC2_PARAMS({ROM_DIR, "/fc2_param_tiles.mem"}),
        .OUT_WEIGHTS({ROM_DIR, "/output_weight_tiles.mem"}), .OUT_PARAMS({ROM_DIR, "/output_param_tiles.mem"})
    ) u_core (
        .i_clk(i_clk), .i_rst(i_rst), .i_start(i_start), .i_x_flat(i_x_flat),
        .o_ready(o_ready), .o_busy(o_busy), .o_done(o_done),
        .o_hidden1(o_hidden1), .o_hidden2(o_hidden2), .o_logits(o_logits), .o_prediction(o_prediction)
    );
endmodule
