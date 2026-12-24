`timescale 1ns / 1ps

// GAS BNN combinational inference datapath.
// Inputs are preprocessed Q5.11 features and packed trained parameters.
// Intermediate outputs are exposed for layer-by-layer verification.
module bnn_datapath (
    input  wire [303:0]  i_x_flat,

    input  wire [1215:0] i_fc1_weights,
    input  wire [1343:0] i_fc1_thresholds,

    input  wire [2047:0] i_fc2_weights,
    input  wire [255:0]  i_fc2_thresholds,

    input  wire [319:0]  i_fc3_weights,
    input  wire [319:0]  i_fc3_bias,

    output wire [63:0]   o_fc1_activation_bits,
    output wire [31:0]   o_fc2_activation_bits,
    output wire [319:0]  o_logits_flat,
    output wire [3:0]    o_predicted_class
);

    // FC1: 19 numerical features -> 64 binary activations.
    fc1_layer u_fc1 (
        .i_x_flat(i_x_flat),
        .i_weight_flat(i_fc1_weights),
        .i_threshold_flat(i_fc1_thresholds),
        .o_activation_bits(o_fc1_activation_bits)
    );

    // FC2: 64 binary activations -> 32 binary activations.
    fc2_layer u_fc2 (
        .i_activation_bits(o_fc1_activation_bits),
        .i_weight_flat(i_fc2_weights),
        .i_threshold_flat(i_fc2_thresholds),
        .o_activation_bits(o_fc2_activation_bits)
    );

    // FC3: 32 binary activations -> 10 signed 32-bit logits.
    fc3_layer u_fc3 (
        .i_activation_bits(o_fc2_activation_bits),
        .i_weight_flat(i_fc3_weights),
        .i_bias_flat(i_fc3_bias),
        .o_logits_flat(o_logits_flat)
    );

    // Argmax: select the highest signed logit.
    argmax u_argmax (
        .i_logits_flat(o_logits_flat),
        .o_predicted_class(o_predicted_class)
    );

endmodule
