`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 17.12.2026 16:35:55
// Design Name: 
// Module Name: argmax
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


module argmax (
    input wire [319:0] i_logits_flat,

    output reg [3:0] o_predicted_class
);

    reg signed [31:0] max_value;
    reg signed [31:0] current_value;

    integer class_idx;

    always @(*) begin

        max_value = $signed(i_logits_flat[31:0]);
        o_predicted_class = 4'd0;

        for (class_idx = 1; class_idx < 10;
             class_idx = class_idx + 1) begin

            current_value =
                $signed(i_logits_flat[class_idx*32 +: 32]);

            if (current_value > max_value) begin

                max_value = current_value;
                o_predicted_class = class_idx;

            end
        end
    end

endmodule
