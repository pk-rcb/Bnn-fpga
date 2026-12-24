`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 18.12.2026 15:23:41
// Design Name: 
// Module Name: parameter_memory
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


module parameter_memory (

    input wire i_clk,
    input wire i_rst,

    output reg [1215:0] o_fc1_weights,
    output reg [1343:0] o_fc1_thresholds,

    output reg [2047:0] o_fc2_weights,
    output reg [255:0]  o_fc2_thresholds,

    output reg [319:0] o_fc3_weights,
    output reg [319:0] o_fc3_bias,

    output reg o_ready
);

    // ROM address and capture counters
    reg [5:0] read_addr;
    reg [5:0] capture_addr;

    reg primed;

    // Individual ROM outputs
    wire [18:0] fc1_weight_data;
    wire [20:0] fc1_threshold_data;

    wire [63:0] fc2_weight_data;
    wire [7:0]  fc2_threshold_data;

    wire [31:0] fc3_weight_data;
    wire [31:0] fc3_bias_data;

    // Address buses for smaller ROMs
    wire [4:0] fc2_addr;
    wire [3:0] fc3_addr;

    assign fc2_addr =
        (read_addr < 6'd32) ? read_addr[4:0] : 5'd31;

    assign fc3_addr =
        (read_addr < 6'd10) ? read_addr[3:0] : 4'd9;


    // FC1 weight ROM
    fc1_weights_rom rom_w1 (
        .clka(i_clk),
        .addra(read_addr),
        .douta(fc1_weight_data)
    );

    // FC1 threshold ROM
    fc1_thresholds_rom rom_t1 (
        .clka(i_clk),
        .addra(read_addr),
        .douta(fc1_threshold_data)
    );

    // FC2 weight ROM
    fc2_weights_rom rom_w2 (
        .clka(i_clk),
        .addra(fc2_addr),
        .douta(fc2_weight_data)
    );

    // FC2 threshold ROM
    fc2_thresholds_rom rom_t2 (
        .clka(i_clk),
        .addra(fc2_addr),
        .douta(fc2_threshold_data)
    );

    // FC3 weight ROM
    fc3_weights_rom rom_w3 (
        .clka(i_clk),
        .addra(fc3_addr),
        .douta(fc3_weight_data)
    );

    // FC3 bias ROM
    fc3_bias_rom rom_b3 (
        .clka(i_clk),
        .addra(fc3_addr),
        .douta(fc3_bias_data)
    );


    // Parameter loading logic
    always @(posedge i_clk) begin

        if (i_rst) begin

            read_addr    <= 6'd0;
            capture_addr <= 6'd0;

            primed  <= 1'b0;
            o_ready <= 1'b0;

            o_fc1_weights    <= 1216'b0;
            o_fc1_thresholds <= 1344'b0;

            o_fc2_weights    <= 2048'b0;
            o_fc2_thresholds <= 256'b0;

            o_fc3_weights <= 320'b0;
            o_fc3_bias    <= 320'b0;

        end

        else if (!o_ready) begin

            // Allow the first ROM read to complete
            if (!primed) begin

                primed    <= 1'b1;
                read_addr <= 6'd1;

            end

            else begin

                // Capture FC1 parameters
                o_fc1_weights[capture_addr*19 +: 19]
                    <= fc1_weight_data;

                o_fc1_thresholds[capture_addr*21 +: 21]
                    <= fc1_threshold_data;


                // Capture FC2 parameters
                if (capture_addr < 6'd32) begin

                    o_fc2_weights[capture_addr*64 +: 64]
                        <= fc2_weight_data;

                    o_fc2_thresholds[capture_addr*8 +: 8]
                        <= fc2_threshold_data;

                end


                // Capture FC3 parameters
                if (capture_addr < 6'd10) begin

                    o_fc3_weights[capture_addr*32 +: 32]
                        <= fc3_weight_data;

                    o_fc3_bias[capture_addr*32 +: 32]
                        <= fc3_bias_data;

                end


                // Check loading completion
                if (capture_addr == 6'd63) begin

                    o_ready <= 1'b1;

                end

                else begin

                    capture_addr <= capture_addr + 1'b1;

                    if (read_addr < 6'd63)
                        read_addr <= read_addr + 1'b1;

                end

            end
        end
    end

endmodule
