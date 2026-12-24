`timescale 1ns / 1ps
// Verify the parameter loader: ROM-to-packed-bus mapping, ready, and reset/reload.
module tb_parameter_loader;
    reg r_clk;
    reg r_rst;
    wire w_ready;
    integer words_passed, words_failed, control_failed;
    integer cycle;

    wire [1215:0] w_fc1_weights;
    reg [18:0] expected_fc1_weights [0:63];
    wire [1343:0] w_fc1_thresholds;
    reg [20:0] expected_fc1_thresholds [0:63];
    wire [2047:0] w_fc2_weights;
    reg [63:0] expected_fc2_weights [0:31];
    wire [255:0] w_fc2_thresholds;
    reg [7:0] expected_fc2_thresholds [0:31];
    wire [319:0] w_fc3_weights;
    reg [31:0] expected_fc3_weights [0:9];
    wire [319:0] w_fc3_bias;
    reg [31:0] expected_fc3_bias [0:9];

    parameter_memory uut (
        .i_clk(r_clk),
        .i_rst(r_rst),
        .o_fc1_weights(w_fc1_weights),
        .o_fc1_thresholds(w_fc1_thresholds),
        .o_fc2_weights(w_fc2_weights),
        .o_fc2_thresholds(w_fc2_thresholds),
        .o_fc3_weights(w_fc3_weights),
        .o_fc3_bias(w_fc3_bias),
        .o_ready(w_ready)
    );

    initial r_clk = 1'b0;
    always #5 r_clk = ~r_clk;

    task check_words;
        integer i;
        begin
            for (i = 0; i < 64; i = i + 1) begin
                if (w_fc1_weights[i*19 +: 19] === expected_fc1_weights[i])
                    words_passed = words_passed + 1;
                else begin
                    words_failed = words_failed + 1;
                    $display("FAIL fc1_weights neuron %0d: RTL=%h expected=%h",
                        i, w_fc1_weights[i*19 +: 19], expected_fc1_weights[i]);
                end
            end
            for (i = 0; i < 64; i = i + 1) begin
                if (w_fc1_thresholds[i*21 +: 21] === expected_fc1_thresholds[i])
                    words_passed = words_passed + 1;
                else begin
                    words_failed = words_failed + 1;
                    $display("FAIL fc1_thresholds neuron %0d: RTL=%h expected=%h",
                        i, w_fc1_thresholds[i*21 +: 21], expected_fc1_thresholds[i]);
                end
            end
            for (i = 0; i < 32; i = i + 1) begin
                if (w_fc2_weights[i*64 +: 64] === expected_fc2_weights[i])
                    words_passed = words_passed + 1;
                else begin
                    words_failed = words_failed + 1;
                    $display("FAIL fc2_weights neuron %0d: RTL=%h expected=%h",
                        i, w_fc2_weights[i*64 +: 64], expected_fc2_weights[i]);
                end
            end
            for (i = 0; i < 32; i = i + 1) begin
                if (w_fc2_thresholds[i*8 +: 8] === expected_fc2_thresholds[i])
                    words_passed = words_passed + 1;
                else begin
                    words_failed = words_failed + 1;
                    $display("FAIL fc2_thresholds neuron %0d: RTL=%h expected=%h",
                        i, w_fc2_thresholds[i*8 +: 8], expected_fc2_thresholds[i]);
                end
            end
            for (i = 0; i < 10; i = i + 1) begin
                if (w_fc3_weights[i*32 +: 32] === expected_fc3_weights[i])
                    words_passed = words_passed + 1;
                else begin
                    words_failed = words_failed + 1;
                    $display("FAIL fc3_weights neuron %0d: RTL=%h expected=%h",
                        i, w_fc3_weights[i*32 +: 32], expected_fc3_weights[i]);
                end
            end
            for (i = 0; i < 10; i = i + 1) begin
                if (w_fc3_bias[i*32 +: 32] === expected_fc3_bias[i])
                    words_passed = words_passed + 1;
                else begin
                    words_failed = words_failed + 1;
                    $display("FAIL fc3_bias neuron %0d: RTL=%h expected=%h",
                        i, w_fc3_bias[i*32 +: 32], expected_fc3_bias[i]);
                end
            end
        end
    endtask

    task reset_and_load;
        begin
            // Drive on falling edge and sample after NBA updates.
            @(negedge r_clk);
            r_rst = 1'b1;
            repeat (2) @(posedge r_clk);
            #1;
            if (w_ready !== 1'b0) begin
                control_failed = control_failed + 1;
                $display("FAIL: ready did not clear on reset");
            end
            @(negedge r_clk);
            r_rst = 1'b0;
            for (cycle = 1; cycle <= 65; cycle = cycle + 1) begin
                @(posedge r_clk);
                #1;
                if (w_ready !== (cycle == 65)) begin
                    control_failed = control_failed + 1;
                    $display("FAIL: unexpected ready at cycle %0d: %b", cycle, w_ready);
                end
            end
            if (w_ready === 1'b1)
                $display("Ready observed after 65 clock cycles");
            check_words;
            // After loading, parameters must remain valid without reloading.
            repeat (5) begin
                @(posedge r_clk);
                #1;
                if (w_ready !== 1'b1) begin
                    control_failed = control_failed + 1;
                    $display("FAIL: ready dropped after loading");
                end
            end
            check_words;
        end
    endtask

    initial begin
        r_rst = 1'b1;
        words_passed = 0;
        words_failed = 0;
        control_failed = 0;
        // Golden words generated from the six original COE files.
        expected_fc1_weights[0] = 19'h37DDB;
        expected_fc1_weights[1] = 19'h7E811;
        expected_fc1_weights[2] = 19'h1A77D;
        expected_fc1_weights[3] = 19'h0E2A3;
        expected_fc1_weights[4] = 19'h3C54E;
        expected_fc1_weights[5] = 19'h38060;
        expected_fc1_weights[6] = 19'h34044;
        expected_fc1_weights[7] = 19'h6F2A9;
        expected_fc1_weights[8] = 19'h1B374;
        expected_fc1_weights[9] = 19'h6FEC2;
        expected_fc1_weights[10] = 19'h07324;
        expected_fc1_weights[11] = 19'h51267;
        expected_fc1_weights[12] = 19'h01078;
        expected_fc1_weights[13] = 19'h6BA8D;
        expected_fc1_weights[14] = 19'h019F0;
        expected_fc1_weights[15] = 19'h4001D;
        expected_fc1_weights[16] = 19'h4BEE2;
        expected_fc1_weights[17] = 19'h16981;
        expected_fc1_weights[18] = 19'h2EF90;
        expected_fc1_weights[19] = 19'h31734;
        expected_fc1_weights[20] = 19'h2733D;
        expected_fc1_weights[21] = 19'h4250C;
        expected_fc1_weights[22] = 19'h698E4;
        expected_fc1_weights[23] = 19'h10CF0;
        expected_fc1_weights[24] = 19'h1F146;
        expected_fc1_weights[25] = 19'h7F829;
        expected_fc1_weights[26] = 19'h40F08;
        expected_fc1_weights[27] = 19'h2EC48;
        expected_fc1_weights[28] = 19'h7FAA6;
        expected_fc1_weights[29] = 19'h007AF;
        expected_fc1_weights[30] = 19'h6F498;
        expected_fc1_weights[31] = 19'h01697;
        expected_fc1_weights[32] = 19'h409EF;
        expected_fc1_weights[33] = 19'h1A0E5;
        expected_fc1_weights[34] = 19'h6A359;
        expected_fc1_weights[35] = 19'h505EF;
        expected_fc1_weights[36] = 19'h1BFC2;
        expected_fc1_weights[37] = 19'h43BDA;
        expected_fc1_weights[38] = 19'h7291B;
        expected_fc1_weights[39] = 19'h53527;
        expected_fc1_weights[40] = 19'h64A68;
        expected_fc1_weights[41] = 19'h0B59A;
        expected_fc1_weights[42] = 19'h5A76E;
        expected_fc1_weights[43] = 19'h42A9D;
        expected_fc1_weights[44] = 19'h27C14;
        expected_fc1_weights[45] = 19'h79CBF;
        expected_fc1_weights[46] = 19'h49EDC;
        expected_fc1_weights[47] = 19'h45FC7;
        expected_fc1_weights[48] = 19'h69AFF;
        expected_fc1_weights[49] = 19'h648D0;
        expected_fc1_weights[50] = 19'h58B1E;
        expected_fc1_weights[51] = 19'h16FA6;
        expected_fc1_weights[52] = 19'h01349;
        expected_fc1_weights[53] = 19'h21DC8;
        expected_fc1_weights[54] = 19'h38695;
        expected_fc1_weights[55] = 19'h70E26;
        expected_fc1_weights[56] = 19'h02EDA;
        expected_fc1_weights[57] = 19'h1DD9C;
        expected_fc1_weights[58] = 19'h3A80A;
        expected_fc1_weights[59] = 19'h12DEA;
        expected_fc1_weights[60] = 19'h1A917;
        expected_fc1_weights[61] = 19'h7C95F;
        expected_fc1_weights[62] = 19'h06D4D;
        expected_fc1_weights[63] = 19'h5BACA;
        expected_fc1_thresholds[0] = 21'h000758;
        expected_fc1_thresholds[1] = 21'h1FFC75;
        expected_fc1_thresholds[2] = 21'h00046E;
        expected_fc1_thresholds[3] = 21'h00047A;
        expected_fc1_thresholds[4] = 21'h000107;
        expected_fc1_thresholds[5] = 21'h1FF9BC;
        expected_fc1_thresholds[6] = 21'h1FFEE4;
        expected_fc1_thresholds[7] = 21'h1FFD33;
        expected_fc1_thresholds[8] = 21'h1FFA13;
        expected_fc1_thresholds[9] = 21'h0000AB;
        expected_fc1_thresholds[10] = 21'h1FFD33;
        expected_fc1_thresholds[11] = 21'h1FF8C0;
        expected_fc1_thresholds[12] = 21'h1FFB99;
        expected_fc1_thresholds[13] = 21'h1FFBC8;
        expected_fc1_thresholds[14] = 21'h00036B;
        expected_fc1_thresholds[15] = 21'h000322;
        expected_fc1_thresholds[16] = 21'h1FF97B;
        expected_fc1_thresholds[17] = 21'h1FFAAB;
        expected_fc1_thresholds[18] = 21'h1FF635;
        expected_fc1_thresholds[19] = 21'h1FFFBE;
        expected_fc1_thresholds[20] = 21'h00073F;
        expected_fc1_thresholds[21] = 21'h1FF765;
        expected_fc1_thresholds[22] = 21'h0001BF;
        expected_fc1_thresholds[23] = 21'h1FF7F7;
        expected_fc1_thresholds[24] = 21'h1FF8D0;
        expected_fc1_thresholds[25] = 21'h1FFCA3;
        expected_fc1_thresholds[26] = 21'h000161;
        expected_fc1_thresholds[27] = 21'h000390;
        expected_fc1_thresholds[28] = 21'h000428;
        expected_fc1_thresholds[29] = 21'h1FFC9F;
        expected_fc1_thresholds[30] = 21'h000BFE;
        expected_fc1_thresholds[31] = 21'h00068A;
        expected_fc1_thresholds[32] = 21'h000170;
        expected_fc1_thresholds[33] = 21'h1FFC11;
        expected_fc1_thresholds[34] = 21'h0006F9;
        expected_fc1_thresholds[35] = 21'h000287;
        expected_fc1_thresholds[36] = 21'h0003ED;
        expected_fc1_thresholds[37] = 21'h1FF952;
        expected_fc1_thresholds[38] = 21'h1FFBCB;
        expected_fc1_thresholds[39] = 21'h0000C4;
        expected_fc1_thresholds[40] = 21'h1FFCEC;
        expected_fc1_thresholds[41] = 21'h1FFD81;
        expected_fc1_thresholds[42] = 21'h000083;
        expected_fc1_thresholds[43] = 21'h1FFF27;
        expected_fc1_thresholds[44] = 21'h1FFA88;
        expected_fc1_thresholds[45] = 21'h1FF905;
        expected_fc1_thresholds[46] = 21'h0004FF;
        expected_fc1_thresholds[47] = 21'h000320;
        expected_fc1_thresholds[48] = 21'h00021F;
        expected_fc1_thresholds[49] = 21'h1FFD8C;
        expected_fc1_thresholds[50] = 21'h000175;
        expected_fc1_thresholds[51] = 21'h1FF5D9;
        expected_fc1_thresholds[52] = 21'h00038A;
        expected_fc1_thresholds[53] = 21'h1FFF5E;
        expected_fc1_thresholds[54] = 21'h00030B;
        expected_fc1_thresholds[55] = 21'h1FFDB7;
        expected_fc1_thresholds[56] = 21'h000250;
        expected_fc1_thresholds[57] = 21'h1FFEAD;
        expected_fc1_thresholds[58] = 21'h000488;
        expected_fc1_thresholds[59] = 21'h000766;
        expected_fc1_thresholds[60] = 21'h1FF773;
        expected_fc1_thresholds[61] = 21'h1FFFA7;
        expected_fc1_thresholds[62] = 21'h1FFFB1;
        expected_fc1_thresholds[63] = 21'h1FFE74;
        expected_fc2_weights[0] = 64'h988B33A2B6E75D6F;
        expected_fc2_weights[1] = 64'h83B205A4D6FCFD64;
        expected_fc2_weights[2] = 64'h8027815D4B126629;
        expected_fc2_weights[3] = 64'hBCE73480BBC56A38;
        expected_fc2_weights[4] = 64'h248BFB855E0582EB;
        expected_fc2_weights[5] = 64'h85B6063A5E8DCFA8;
        expected_fc2_weights[6] = 64'hC5765B626EEDD3E2;
        expected_fc2_weights[7] = 64'h6247F563323C4EDA;
        expected_fc2_weights[8] = 64'h0D904FF9B6CB9909;
        expected_fc2_weights[9] = 64'hF576EC66ECA3844A;
        expected_fc2_weights[10] = 64'h6113F72DC461BAD8;
        expected_fc2_weights[11] = 64'hF80CA2E991152B14;
        expected_fc2_weights[12] = 64'hF2D2D9494E74A3F3;
        expected_fc2_weights[13] = 64'h7A1105345A94638B;
        expected_fc2_weights[14] = 64'h4B3C1D37D5AF7DF4;
        expected_fc2_weights[15] = 64'h355C7CABE1A18919;
        expected_fc2_weights[16] = 64'h2116CA457064C300;
        expected_fc2_weights[17] = 64'hBDBA8730699E4369;
        expected_fc2_weights[18] = 64'h1FCA1E5AB09E0156;
        expected_fc2_weights[19] = 64'h8D893315D39F427A;
        expected_fc2_weights[20] = 64'h7541BA47E176885F;
        expected_fc2_weights[21] = 64'h859F6C7F94513A8E;
        expected_fc2_weights[22] = 64'h2540D8081B3EB2DB;
        expected_fc2_weights[23] = 64'hFBDFE846FF16B1DE;
        expected_fc2_weights[24] = 64'h0507750052840BF7;
        expected_fc2_weights[25] = 64'h9DC841D35B9256D9;
        expected_fc2_weights[26] = 64'h81A3EFEBB0A19820;
        expected_fc2_weights[27] = 64'h97B586FBB50C497D;
        expected_fc2_weights[28] = 64'hB0A9BCEB37496F78;
        expected_fc2_weights[29] = 64'h5289238B3AFAE574;
        expected_fc2_weights[30] = 64'h520D4CDFA37AA505;
        expected_fc2_weights[31] = 64'h7395382BA031ACEC;
        expected_fc2_thresholds[0] = 8'h01;
        expected_fc2_thresholds[1] = 8'h04;
        expected_fc2_thresholds[2] = 8'hFC;
        expected_fc2_thresholds[3] = 8'h02;
        expected_fc2_thresholds[4] = 8'hFF;
        expected_fc2_thresholds[5] = 8'h02;
        expected_fc2_thresholds[6] = 8'h01;
        expected_fc2_thresholds[7] = 8'h02;
        expected_fc2_thresholds[8] = 8'hFE;
        expected_fc2_thresholds[9] = 8'h05;
        expected_fc2_thresholds[10] = 8'h04;
        expected_fc2_thresholds[11] = 8'h02;
        expected_fc2_thresholds[12] = 8'h02;
        expected_fc2_thresholds[13] = 8'hFE;
        expected_fc2_thresholds[14] = 8'h03;
        expected_fc2_thresholds[15] = 8'h00;
        expected_fc2_thresholds[16] = 8'h03;
        expected_fc2_thresholds[17] = 8'h01;
        expected_fc2_thresholds[18] = 8'hFC;
        expected_fc2_thresholds[19] = 8'hFC;
        expected_fc2_thresholds[20] = 8'h01;
        expected_fc2_thresholds[21] = 8'h01;
        expected_fc2_thresholds[22] = 8'hFB;
        expected_fc2_thresholds[23] = 8'h01;
        expected_fc2_thresholds[24] = 8'h00;
        expected_fc2_thresholds[25] = 8'hFD;
        expected_fc2_thresholds[26] = 8'h01;
        expected_fc2_thresholds[27] = 8'h02;
        expected_fc2_thresholds[28] = 8'h03;
        expected_fc2_thresholds[29] = 8'h01;
        expected_fc2_thresholds[30] = 8'h04;
        expected_fc2_thresholds[31] = 8'h03;
        expected_fc3_weights[0] = 32'hB3FCA09C;
        expected_fc3_weights[1] = 32'h08736356;
        expected_fc3_weights[2] = 32'h5B426985;
        expected_fc3_weights[3] = 32'h0822C36C;
        expected_fc3_weights[4] = 32'h314834EE;
        expected_fc3_weights[5] = 32'h94F09751;
        expected_fc3_weights[6] = 32'hF4A0C162;
        expected_fc3_weights[7] = 32'h0776A91D;
        expected_fc3_weights[8] = 32'hE1D492C0;
        expected_fc3_weights[9] = 32'hD8B28F80;
        expected_fc3_bias[0] = 32'hFFEACCD6;
        expected_fc3_bias[1] = 32'hFFF2F8E8;
        expected_fc3_bias[2] = 32'hFFF6A330;
        expected_fc3_bias[3] = 32'h000545E8;
        expected_fc3_bias[4] = 32'hFFDBE47F;
        expected_fc3_bias[5] = 32'h0048475B;
        expected_fc3_bias[6] = 32'h001B8398;
        expected_fc3_bias[7] = 32'hFFED653A;
        expected_fc3_bias[8] = 32'hFFF18FDB;
        expected_fc3_bias[9] = 32'hFFE5C2DA;

        $display("TEST 1: Initial parameter load");
        reset_and_load;
        $display("TEST 2: Reset and reload");
        reset_and_load;
        $display("--------------------------------");
        $display("Words checked : %0d", words_passed + words_failed);
        $display("Words passed  : %0d", words_passed);
        $display("Words failed  : %0d", words_failed);
        $display("Control errors: %0d", control_failed);
        if (words_failed == 0 && control_failed == 0)
            $display("ALL PARAMETER LOADER TESTS PASSED");
        else
            $display("PARAMETER LOADER TEST FAILED");
        $finish;
    end
endmodule
