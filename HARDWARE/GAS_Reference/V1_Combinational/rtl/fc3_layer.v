`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 17.12.2026 16:13:28
// Design Name: 
// Module Name: fc3_layer
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module fc3_layer (
    input wire [31:0] i_activation_bits,
    input wire [319:0] i_weight_flat,

    // 10 signed 32-bit biases in Q8.24 format
    input wire [319:0] i_bias_flat,

    // 10 signed 32-bit logits in Q8.24 format
    output reg [319:0] o_logits_flat
);

    reg signed [7:0] accumulator;
    reg signed [31:0] bias_value;
    reg signed [31:0] accumulator_q8_24;

    integer neuron_idx;
    integer feature_idx;

    always @(*) begin

        o_logits_flat = 320'b0;

        for (neuron_idx = 0; neuron_idx < 10; neuron_idx = neuron_idx + 1) begin

            accumulator = 8'sd0;

            for (feature_idx = 0; feature_idx < 32; feature_idx = feature_idx + 1) begin

                if (i_activation_bits[feature_idx] == i_weight_flat[neuron_idx*32 + feature_idx])
                    accumulator = accumulator + 1;
                else
                    accumulator = accumulator - 1;

            end

            // Read the signed Q8.24 bias
            bias_value = $signed(i_bias_flat[neuron_idx*32 +: 32]);

            // Convert integer dot product into Q8.24
            accumulator_q8_24 = {accumulator, 24'b0};

            // Add bias and store the final logit
            o_logits_flat[neuron_idx*32 +: 32] =
                accumulator_q8_24 + bias_value;

        end
    end

endmodule
