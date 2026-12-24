module tb_fc2_layer;

    reg [63:0] i_activation_bits;
    reg [2047:0] i_weight_flat;
    reg [255:0] i_threshold_flat;

    wire [31:0] o_activation_bits;

    fc2_layer uut (
        .i_activation_bits(i_activation_bits),
        .i_weight_flat(i_weight_flat),
        .i_threshold_flat(i_threshold_flat),
        .o_activation_bits(o_activation_bits)
    );

    initial begin

        // Actual FC1 activation from the first GAS test sample
        i_activation_bits = 64'hC01995B4131A5FE5;

        // Actual trained FC2 binary weights
        i_weight_flat = 2048'h7395382BA031ACEC520D4CDFA37AA5055289238B3AFAE574B0A9BCEB37496F7897B586FBB50C497D81A3EFEBB0A198209DC841D35B9256D90507750052840BF7FBDFE846FF16B1DE2540D8081B3EB2DB859F6C7F94513A8E7541BA47E176885F8D893315D39F427A1FCA1E5AB09E0156BDBA8730699E43692116CA457064C300355C7CABE1A189194B3C1D37D5AF7DF47A1105345A94638BF2D2D9494E74A3F3F80CA2E991152B146113F72DC461BAD8F576EC66ECA3844A0D904FF9B6CB99096247F563323C4EDAC5765B626EEDD3E285B6063A5E8DCFA8248BFB855E0582EBBCE73480BBC56A388027815D4B12662983B205A4D6FCFD64988B33A2B6E75D6F;

        // Actual BN2 integer thresholds (signed 8-bit values)
        i_threshold_flat = 256'h030401030201FD0001FB0101FCFC01030003FE02020405FE020102FF02FC0401;

        #10;

        $display("FC2 RTL output : %h", o_activation_bits);
        $display("Python expected: %h", 32'h7B4A6887);

        if (o_activation_bits == 32'h7B4A6887)
            $display("ACTUAL MODEL FC2 TEST PASSED");
        else
            $display("ACTUAL MODEL FC2 TEST FAILED");

        $finish;

    end

endmodule
