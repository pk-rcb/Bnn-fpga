`timescale 1ns / 1ps
// Verify pipeline stages, holds and reset with two real GAS samples.
module tb_bnn_datapath_pipelined;
    reg r_clk, r_rst;
    reg r_capture_fc1, r_capture_fc2, r_capture_fc3;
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
    integer passed, failed;

    localparam [303:0] X_0 = 304'hEE8E0D9811AAEC250BE515EC1FE1068EEC551B890DC3EC2519940C58FC56FCB803CBFB56037F;
    localparam [63:0] FC1_0 = 64'hC01995B4131A5FE5;
    localparam [31:0] FC2_0 = 32'h7B4A6887;
    localparam [319:0] LOGITS_0 = 320'hFBE5C2DAF9F18FDBFFED653AFA1B8398EE48475B07DBE47FFA0545E817F6A330FFF2F8E801EACCD6;
    localparam [3:0] CLASS_0 = 4'd2;
    localparam [303:0] X_1 = 304'hFC66075A025900670AB0FE9800BC0490FD4C121FF921F03FFE1A0196FEE1FCB80B7108CD0B0E;
    localparam [63:0] FC1_1 = 64'h70CDBD80B3182FDE;
    localparam [31:0] FC2_1 = 32'hF3DCA899;
    localparam [319:0] LOGITS_1 = 320'hFFE5C2DA09F18FDB07ED653AFA1B8398FE48475BFFDBE47FEE0545E803F6A330EFF2F8E815EACCD6;
    localparam [3:0] CLASS_1 = 4'd0;

    bnn_datapath_pipelined uut (
        .i_clk(r_clk),
        .i_rst(r_rst),
        .i_capture_fc1(r_capture_fc1),
        .i_capture_fc2(r_capture_fc2),
        .i_capture_fc3(r_capture_fc3),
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


    initial r_clk = 1'b0;
    always #5 r_clk = ~r_clk;

    task tick;
        begin
            @(posedge r_clk);
            #1;
        end
    endtask

    task check_condition;
        input [8*80-1:0] description;
        input condition;
        begin
            if (condition === 1'b1) begin
                passed = passed + 1;
                $display("PASS: %0s", description);
            end else begin
                failed = failed + 1;
                $display("FAIL: %0s at %0t", description, $time);
            end
        end
    endtask

    task capture;
        input [2:0] enables;
        begin
            @(negedge r_clk);
            {r_capture_fc1, r_capture_fc2, r_capture_fc3} = enables;
            tick;
        end
    endtask

    initial begin
        passed = 0;
        failed = 0;
        r_rst = 1'b1;
        {r_capture_fc1, r_capture_fc2, r_capture_fc3} = 3'b000;
        r_x_flat = X_0;
        r_fc1_weights = 1216'hB75941B537E4AF9A91725BD4EA028EECE02EDAE1C4CE1A550EE4013492DF4D62C7B246869AFF8BF8F27B73CE5FA7C148553B69DB85ACD64A68A6A4FCA46E1DED1BFC2A0BDFA8D64D072C09EF02D2FBD26003D7FFAA65D89103C23FC149F146219E1A639212862733D62E68BBE40B4C0CBEE28003A067C35D4681078A24CE1CC937F611B374DE552D0111C0303C54E1C54669DF7F408B7DDB;
        r_fc1_thresholds = 1344'hFFF3A7FFEC7FFF4FFF773003B3001223FFD5A00250FFEDB800C2FFFEBC0038AFFAEC8005D7FFB180021F001900013FFFF20BFFA88FFF9380020FFFB03FFCEC000627FEF2FFF2A4003ED00143801BE7FF8220017000345002FFBFF93E00428001C8000587FF947FF8D0FFBFB8006FFFEECA0073FFFFDF7FD8D7FF557FF97B00191000DAFFF791FFB99FFC607FF4CC00157FFA13FFE99FFFB93FF378001070023D0011BBFF8EA00758;
        r_fc2_weights = 2048'h7395382BA031ACEC520D4CDFA37AA5055289238B3AFAE574B0A9BCEB37496F7897B586FBB50C497D81A3EFEBB0A198209DC841D35B9256D90507750052840BF7FBDFE846FF16B1DE2540D8081B3EB2DB859F6C7F94513A8E7541BA47E176885F8D893315D39F427A1FCA1E5AB09E0156BDBA8730699E43692116CA457064C300355C7CABE1A189194B3C1D37D5AF7DF47A1105345A94638BF2D2D9494E74A3F3F80CA2E991152B146113F72DC461BAD8F576EC66ECA3844A0D904FF9B6CB99096247F563323C4EDAC5765B626EEDD3E285B6063A5E8DCFA8248BFB855E0582EBBCE73480BBC56A388027815D4B12662983B205A4D6FCFD64988B33A2B6E75D6F;
        r_fc2_thresholds = 256'h030401030201FD0001FB0101FCFC01030003FE02020405FE020102FF02FC0401;
        r_fc3_weights = 320'hD8B28F80E1D492C00776A91DF4A0C16294F09751314834EE0822C36C5B42698508736356B3FCA09C;
        r_fc3_bias = 320'hFFE5C2DAFFF18FDBFFED653A001B83980048475BFFDBE47F000545E8FFF6A330FFF2F8E8FFEACCD6;

        tick;
        check_condition("Reset clears stage registers",
            {w_fc1_activation_bits,w_fc2_activation_bits,w_logits_flat}
                === 416'd0);
        @(negedge r_clk);
        r_rst = 1'b0;
        tick;
        check_condition("Disabled stages hold reset values",
            {w_fc1_activation_bits,w_fc2_activation_bits,w_logits_flat}
                === 416'd0);

        $display("SAMPLE 0");
        capture(3'b100);
        check_condition("FC1 sample 0", w_fc1_activation_bits === FC1_0);
        check_condition("FC2 and FC3 hold", {w_fc2_activation_bits,w_logits_flat}
            === 352'd0);
        capture(3'b010);
        check_condition("FC2 sample 0", w_fc2_activation_bits === FC2_0);
        check_condition("FC3 holds", w_logits_flat === 320'd0);
        capture(3'b001);
        check_condition("FC3 sample 0 all ten logits", w_logits_flat === LOGITS_0);
        check_condition("Argmax sample 0", w_predicted_class === CLASS_0);

        // Change input while all stage enables are low.
        @(negedge r_clk);
        {r_capture_fc1, r_capture_fc2, r_capture_fc3} = 3'b000;
        r_x_flat = X_1;
        repeat (2) tick;
        check_condition("All stages hold despite changing input",
            {w_fc1_activation_bits,w_fc2_activation_bits,w_logits_flat,w_predicted_class}
                === {FC1_0,FC2_0,LOGITS_0,CLASS_0});

        $display("SAMPLE 1");
        capture(3'b100);
        check_condition("FC1 sample 1", w_fc1_activation_bits === FC1_1);
        check_condition("FC2 and FC3 retain sample 0",
            {w_fc2_activation_bits,w_logits_flat} === {FC2_0,LOGITS_0});
        capture(3'b010);
        check_condition("FC2 sample 1", w_fc2_activation_bits === FC2_1);
        check_condition("FC3 retains sample 0", w_logits_flat === LOGITS_0);
        capture(3'b001);
        check_condition("FC3 sample 1 all ten logits", w_logits_flat === LOGITS_1);
        check_condition("Argmax sample 1", w_predicted_class === CLASS_1);

        @(negedge r_clk);
        r_rst = 1'b1;
        {r_capture_fc1, r_capture_fc2, r_capture_fc3} = 3'b111;
        tick;
        check_condition("Reset overrides all capture enables",
            {w_fc1_activation_bits,w_fc2_activation_bits,w_logits_flat,w_predicted_class}
                === 420'd0);
        $display("--------------------------------");
        $display("Checks passed: %0d", passed);
        $display("Checks failed: %0d", failed);
        if (failed == 0 && passed == 16)
            $display("ALL PIPELINED DATAPATH TESTS PASSED");
        else
            $display("PIPELINED DATAPATH TEST FAILED");
        $finish;
    end
endmodule
