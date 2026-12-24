`timescale 1ns / 1ps

// GAS BNN layer-wise pipelined inference datapath.
// Each capture enable is asserted for one rising clock edge.
// The parent module registers the input and final Argmax result.
// Inputs are preprocessed Q5.11 features and packed trained parameters.
// Intermediate outputs are exposed for layer-by-layer verification.
module bnn_datapath_pipelined (
    input wire          i_clk,
    input wire          i_rst,
    input wire          i_capture_fc1,
    input wire          i_capture_fc2,
    input wire          i_capture_fc3,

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

    // Separate combinational results from stored stage outputs.
    wire [63:0]  w_fc1_activation_bits;
    wire [31:0]  w_fc2_activation_bits;
    wire [319:0] w_fc3_logits_flat;

    reg [63:0]  r_fc1_activation_s1;
    reg [31:0]  r_fc2_activation_s2;
    reg [319:0] r_fc3_logits_s3;

    assign o_fc1_activation_bits = r_fc1_activation_s1;
    assign o_fc2_activation_bits = r_fc2_activation_s2;
    assign o_logits_flat = r_fc3_logits_s3;

    // Store the result of one layer per enabled rising edge.
    always @(posedge i_clk) begin
        if (i_rst) begin
            r_fc1_activation_s1 <= 64'd0;
            r_fc2_activation_s2 <= 32'd0;
            r_fc3_logits_s3     <= 320'd0;
        end else begin
            if (i_capture_fc1)
                r_fc1_activation_s1 <= w_fc1_activation_bits;
            if (i_capture_fc2)
                r_fc2_activation_s2 <= w_fc2_activation_bits;
            if (i_capture_fc3)
                r_fc3_logits_s3 <= w_fc3_logits_flat;
        end
    end

    // FC1: 19 numerical features -> 64 binary activations.
    fc1_layer u_fc1 (
        .i_x_flat(i_x_flat),
        .i_weight_flat(i_fc1_weights),
        .i_threshold_flat(i_fc1_thresholds),
        .o_activation_bits(w_fc1_activation_bits)
    );

    // FC2: 64 binary activations -> 32 binary activations.
    fc2_layer u_fc2 (
        .i_activation_bits(r_fc1_activation_s1),
        .i_weight_flat(i_fc2_weights),
        .i_threshold_flat(i_fc2_thresholds),
        .o_activation_bits(w_fc2_activation_bits)
    );

    // FC3: 32 binary activations -> 10 signed 32-bit logits.
    fc3_layer u_fc3 (
        .i_activation_bits(r_fc2_activation_s2),
        .i_weight_flat(i_fc3_weights),
        .i_bias_flat(i_fc3_bias),
        .o_logits_flat(w_fc3_logits_flat)
    );

    // Argmax: select the highest signed logit.
    argmax u_argmax (
        .i_logits_flat(r_fc3_logits_s3),
        .o_predicted_class(o_predicted_class)
    );

endmodule
