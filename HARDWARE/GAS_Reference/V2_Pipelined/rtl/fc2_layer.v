`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 17.12.2026 15:54:22
// Design Name: 
// Module Name: fc2_layer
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



module fc2_layer (
    input wire [63:0] i_activation_bits,
    input wire [2047:0] i_weight_flat,
    input wire [255:0] i_threshold_flat,

    output reg [31:0] o_activation_bits
);

    reg signed [7:0] accumulator;
    reg signed [7:0] threshold_value;

    integer neuron_idx;
    integer feature_idx;

    always @(*) begin

        o_activation_bits = 32'b0;

        for (neuron_idx = 0; neuron_idx < 32; neuron_idx = neuron_idx + 1) begin

            accumulator = 8'sd0;

            for (feature_idx = 0; feature_idx < 64; feature_idx = feature_idx + 1) begin

                if (i_activation_bits[feature_idx] == i_weight_flat[neuron_idx*64 + feature_idx])
                    accumulator = accumulator + 1;
                else
                    accumulator = accumulator - 1;

            end

            threshold_value = $signed(i_threshold_flat[neuron_idx*8 +: 8]);

            if (accumulator >= threshold_value)
                o_activation_bits[neuron_idx] = 1'b1;
            else
                o_activation_bits[neuron_idx] = 1'b0;

        end
    end

endmodule

