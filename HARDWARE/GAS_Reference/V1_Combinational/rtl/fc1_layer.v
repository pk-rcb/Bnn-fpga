`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 17.12.2026 12:44:09
// Design Name: 
// Module Name: fc1_layer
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



module fc1_layer (
    input wire [303:0] i_x_flat,
    input wire [1215:0] i_weight_flat,
    input wire [1343:0] i_threshold_flat,

    output reg [63:0] o_activation_bits
);

    reg signed [15:0] input_value;
    reg signed [20:0] accumulator;
    reg signed [20:0] threshold_value;

    integer neuron_idx;
    integer feature_idx;

    always @(*) begin

        o_activation_bits = 64'b0;

        for (neuron_idx = 0; neuron_idx < 64; neuron_idx = neuron_idx + 1) begin

            accumulator = 21'sd0;

            for (feature_idx = 0; feature_idx < 19; feature_idx = feature_idx + 1) begin

                input_value = $signed(i_x_flat[feature_idx*16 +: 16]);

                if (i_weight_flat[neuron_idx*19 + feature_idx] == 1'b1)
                    accumulator = accumulator + input_value;
                else
                    accumulator = accumulator - input_value;

            end

            threshold_value = $signed(i_threshold_flat[neuron_idx*21 +: 21]);

            if (accumulator >= threshold_value)
                o_activation_bits[neuron_idx] = 1'b1;
            else
                o_activation_bits[neuron_idx] = 1'b0;

        end
    end

endmodule

