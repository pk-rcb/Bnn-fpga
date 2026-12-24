`timescale 1ns/1ps
module tb_fc3_layer;
    reg [31:0] i_activation_bits;
    reg [319:0] i_weight_flat;
    reg [319:0] i_bias_flat;
    wire [319:0] o_logits_flat;
    reg [319:0] expected_logits;
    integer i;

    fc3_layer uut (
        .i_activation_bits(i_activation_bits),
        .i_weight_flat(i_weight_flat),
        .i_bias_flat(i_bias_flat),
        .o_logits_flat(o_logits_flat)
    );

    initial begin
        i_activation_bits = 32'h7B4A6887;
        i_weight_flat = 320'hD8B28F80E1D492C00776A91DF4A0C16294F09751314834EE0822C36C5B42698508736356B3FCA09C;
        i_bias_flat = 320'hFFE5C2DAFFF18FDBFFED653A001B83980048475BFFDBE47F000545E8FFF6A330FFF2F8E8FFEACCD6;
        expected_logits = 320'hFBE5C2DAF9F18FDBFFED653AFA1B8398EE48475B07DBE47FFA0545E817F6A330FFF2F8E801EACCD6;
        #10;
        for (i = 0; i < 10; i = i + 1) begin
            $display("Class %0d: RTL=%0d, Python=%0d", i,
                $signed(o_logits_flat[i*32 +: 32]),
                $signed(expected_logits[i*32 +: 32]));
        end
        if (o_logits_flat === expected_logits)
            $display("ACTUAL MODEL FC3 TEST PASSED");
        else
            $display("ACTUAL MODEL FC3 TEST FAILED");
        $finish;
    end
endmodule
