`timescale 1ns / 1ps

module tb_fc1_layer;

    reg [303:0] i_x_flat;
    reg [1215:0] i_weight_flat;
    reg [1343:0] i_threshold_flat;
    wire [63:0] o_activation_bits;

    reg [63:0] expected_activation_bits;

    fc1_layer uut (
        .i_x_flat(i_x_flat),
        .i_weight_flat(i_weight_flat),
        .i_threshold_flat(i_threshold_flat),
        .o_activation_bits(o_activation_bits)
    );

    initial begin
        // Actual test sample 0 from GAS_golden_test_vectors.npz
        i_x_flat = 304'hEE8E0D9811AAEC250BE515EC1FE1068EEC551B890DC3EC2519940C58FC56FCB803CBFB56037F;

        // Actual trained FC1 weights from GAS_FPGA_parameters.npz
        i_weight_flat = 1216'hB75941B537E4AF9A91725BD4EA028EECE02EDAE1C4CE1A550EE4013492DF4D62C7B246869AFF8BF8F27B73CE5FA7C148553B69DB85ACD64A68A6A4FCA46E1DED1BFC2A0BDFA8D64D072C09EF02D2FBD26003D7FFAA65D89103C23FC149F146219E1A639212862733D62E68BBE40B4C0CBEE28003A067C35D4681078A24CE1CC937F611B374DE552D0111C0303C54E1C54669DF7F408B7DDB;

        // Actual integer BN1 thresholds from GAS_integer_thresholds.npz
        i_threshold_flat = 1344'hFFF3A7FFEC7FFF4FFF773003B3001223FFD5A00250FFEDB800C2FFFEBC0038AFFAEC8005D7FFB180021F001900013FFFF20BFFA88FFF9380020FFFB03FFCEC000627FEF2FFF2A4003ED00143801BE7FF8220017000345002FFBFF93E00428001C8000587FF947FF8D0FFBFB8006FFFEECA0073FFFFDF7FD8D7FF557FF97B00191000DAFFF791FFB99FFC607FF4CC00157FFA13FFE99FFFB93FF378001070023D0011BBFF8EA00758;

        // Expected FC1 activations calculated in Python
        expected_activation_bits = 64'hC01995B4131A5FE5;

        #10;

        $display("FC1 RTL output : %h", o_activation_bits);
        $display("Python expected: %h", expected_activation_bits);

        if (o_activation_bits === expected_activation_bits)
            $display("ACTUAL MODEL FC1 TEST PASSED");
        else
            $display("ACTUAL MODEL FC1 TEST FAILED");

        #10;
        $finish;
    end

endmodule
