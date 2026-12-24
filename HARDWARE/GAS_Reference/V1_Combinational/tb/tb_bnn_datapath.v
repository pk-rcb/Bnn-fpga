`timescale 1ns / 1ps
// End-to-end combinational GAS datapath test using real test sample 0.
module tb_bnn_datapath;
    reg [303:0] r_x_flat;
    reg [1215:0] r_fc1_weights;
    reg [1343:0] r_fc1_thresholds;
    reg [2047:0] r_fc2_weights;
    reg [255:0] r_fc2_thresholds;
    reg [319:0] r_fc3_weights;
    reg [319:0] r_fc3_bias;
    wire [63:0] w_fc1_activation_bits;
    wire [31:0] w_fc2_activation_bits;
    wire [319:0] w_logits_flat;
    wire [3:0] w_predicted_class;
    integer passed, failed, i;

    localparam [63:0] EXPECTED_FC1 = 64'hC01995B4131A5FE5;
    localparam [31:0] EXPECTED_FC2 = 32'h7B4A6887;
    localparam [319:0] EXPECTED_LOGITS = 320'hFBE5C2DAF9F18FDBFFED653AFA1B8398EE48475B07DBE47FFA0545E817F6A330FFF2F8E801EACCD6;
    localparam [3:0] EXPECTED_CLASS = 4'd2;

    bnn_datapath uut (
        .i_x_flat(r_x_flat),
        .i_fc1_weights(r_fc1_weights),
        .i_fc1_thresholds(r_fc1_thresholds),
        .i_fc2_weights(r_fc2_weights),
        .i_fc2_thresholds(r_fc2_thresholds),
        .i_fc3_weights(r_fc3_weights),
        .i_fc3_bias(r_fc3_bias),
        .o_fc1_activation_bits(w_fc1_activation_bits),
        .o_fc2_activation_bits(w_fc2_activation_bits),
        .o_logits_flat(w_logits_flat),
        .o_predicted_class(w_predicted_class)
    );

    initial begin
        passed = 0;
        failed = 0;
        r_x_flat = 304'hEE8E0D9811AAEC250BE515EC1FE1068EEC551B890DC3EC2519940C58FC56FCB803CBFB56037F;
        // Packed parameter buses: neuron 0 at the least significant end.
        r_fc1_weights = 1216'hB75941B537E4AF9A91725BD4EA028EECE02EDAE1C4CE1A550EE4013492DF4D62C7B246869AFF8BF8F27B73CE5FA7C148553B69DB85ACD64A68A6A4FCA46E1DED1BFC2A0BDFA8D64D072C09EF02D2FBD26003D7FFAA65D89103C23FC149F146219E1A639212862733D62E68BBE40B4C0CBEE28003A067C35D4681078A24CE1CC937F611B374DE552D0111C0303C54E1C54669DF7F408B7DDB;
        r_fc1_thresholds = 1344'hFFF3A7FFEC7FFF4FFF773003B3001223FFD5A00250FFEDB800C2FFFEBC0038AFFAEC8005D7FFB180021F001900013FFFF20BFFA88FFF9380020FFFB03FFCEC000627FEF2FFF2A4003ED00143801BE7FF8220017000345002FFBFF93E00428001C8000587FF947FF8D0FFBFB8006FFFEECA0073FFFFDF7FD8D7FF557FF97B00191000DAFFF791FFB99FFC607FF4CC00157FFA13FFE99FFFB93FF378001070023D0011BBFF8EA00758;
        r_fc2_weights = 2048'h7395382BA031ACEC520D4CDFA37AA5055289238B3AFAE574B0A9BCEB37496F7897B586FBB50C497D81A3EFEBB0A198209DC841D35B9256D90507750052840BF7FBDFE846FF16B1DE2540D8081B3EB2DB859F6C7F94513A8E7541BA47E176885F8D893315D39F427A1FCA1E5AB09E0156BDBA8730699E43692116CA457064C300355C7CABE1A189194B3C1D37D5AF7DF47A1105345A94638BF2D2D9494E74A3F3F80CA2E991152B146113F72DC461BAD8F576EC66ECA3844A0D904FF9B6CB99096247F563323C4EDAC5765B626EEDD3E285B6063A5E8DCFA8248BFB855E0582EBBCE73480BBC56A388027815D4B12662983B205A4D6FCFD64988B33A2B6E75D6F;
        r_fc2_thresholds = 256'h030401030201FD0001FB0101FCFC01030003FE02020405FE020102FF02FC0401;
        r_fc3_weights = 320'hD8B28F80E1D492C00776A91DF4A0C16294F09751314834EE0822C36C5B42698508736356B3FCA09C;
        r_fc3_bias = 320'hFFE5C2DAFFF18FDBFFED653A001B83980048475BFFDBE47F000545E8FFF6A330FFF2F8E8FFEACCD6;

        // Allow combinational outputs to settle in behavioral simulation.
        #10;
        $display("GAS BNN DATAPATH: TEST SAMPLE 0");
        $display("FC1: RTL=%h Python=%h", w_fc1_activation_bits, EXPECTED_FC1);
        if (w_fc1_activation_bits === EXPECTED_FC1) begin
            passed = passed + 1;
            $display("FC1 PASSED");
        end else begin
            failed = failed + 1;
            $display("FC1 FAILED");
        end
        $display("FC2: RTL=%h Python=%h", w_fc2_activation_bits, EXPECTED_FC2);
        if (w_fc2_activation_bits === EXPECTED_FC2) begin
            passed = passed + 1;
            $display("FC2 PASSED");
        end else begin
            failed = failed + 1;
            $display("FC2 FAILED");
        end

        // Verify all ten signed logits individually.
        for (i = 0; i < 10; i = i + 1) begin
            $display("Class %0d: RTL=%0d Python=%0d", i,
                $signed(w_logits_flat[i*32 +: 32]),
                $signed(EXPECTED_LOGITS[i*32 +: 32]));
            if (w_logits_flat[i*32 +: 32] === EXPECTED_LOGITS[i*32 +: 32])
                passed = passed + 1;
            else begin
                failed = failed + 1;
                $display("FC3 class %0d FAILED", i);
            end
        end
        $display("Predicted class: RTL=%0d Python=%0d", w_predicted_class, EXPECTED_CLASS);
        if (w_predicted_class === EXPECTED_CLASS) begin
            passed = passed + 1;
            $display("ARGMAX PASSED");
        end else begin
            failed = failed + 1;
            $display("ARGMAX FAILED");
        end

        $display("--------------------------------");
        $display("Checks passed: %0d", passed);
        $display("Checks failed: %0d", failed);
        if (failed == 0 && passed == 13)
            $display("COMPLETE BNN DATAPATH TEST PASSED");
        else
            $display("COMPLETE BNN DATAPATH TEST FAILED");
        $finish;
    end
endmodule
