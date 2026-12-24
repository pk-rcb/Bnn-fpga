`timescale 1ns / 1ps
module tb_parameter_memory;
    reg clka;
    integer i;
    integer passed, failed;
    initial clka = 0;
    always #5 clka = ~clka;
    reg [5:0] fc1_weights_addr;
    wire [18:0] fc1_weights_data;
    reg [18:0] fc1_weights_expected [0:63];
    fc1_weights_rom u_fc1_weights (
        .clka(clka), .addra(fc1_weights_addr), .douta(fc1_weights_data)
    );
    reg [5:0] fc1_thresholds_addr;
    wire [20:0] fc1_thresholds_data;
    reg [20:0] fc1_thresholds_expected [0:63];
    fc1_thresholds_rom u_fc1_thresholds (
        .clka(clka), .addra(fc1_thresholds_addr), .douta(fc1_thresholds_data)
    );
    reg [4:0] fc2_weights_addr;
    wire [63:0] fc2_weights_data;
    reg [63:0] fc2_weights_expected [0:31];
    fc2_weights_rom u_fc2_weights (
        .clka(clka), .addra(fc2_weights_addr), .douta(fc2_weights_data)
    );
    reg [4:0] fc2_thresholds_addr;
    wire [7:0] fc2_thresholds_data;
    reg [7:0] fc2_thresholds_expected [0:31];
    fc2_thresholds_rom u_fc2_thresholds (
        .clka(clka), .addra(fc2_thresholds_addr), .douta(fc2_thresholds_data)
    );
    reg [3:0] fc3_weights_addr;
    wire [31:0] fc3_weights_data;
    reg [31:0] fc3_weights_expected [0:9];
    fc3_weights_rom u_fc3_weights (
        .clka(clka), .addra(fc3_weights_addr), .douta(fc3_weights_data)
    );
    reg [3:0] fc3_bias_addr;
    wire [31:0] fc3_bias_data;
    reg [31:0] fc3_bias_expected [0:9];
    fc3_bias_rom u_fc3_bias (
        .clka(clka), .addra(fc3_bias_addr), .douta(fc3_bias_data)
    );
    initial begin
        passed = 0;
        failed = 0;
        fc1_weights_addr = 0;
        fc1_weights_expected[0] = 19'h37DDB;
        fc1_weights_expected[1] = 19'h7E811;
        fc1_weights_expected[2] = 19'h1A77D;
        fc1_weights_expected[3] = 19'h0E2A3;
        fc1_weights_expected[4] = 19'h3C54E;
        fc1_weights_expected[5] = 19'h38060;
        fc1_weights_expected[6] = 19'h34044;
        fc1_weights_expected[7] = 19'h6F2A9;
        fc1_weights_expected[8] = 19'h1B374;
        fc1_weights_expected[9] = 19'h6FEC2;
        fc1_weights_expected[10] = 19'h07324;
        fc1_weights_expected[11] = 19'h51267;
        fc1_weights_expected[12] = 19'h01078;
        fc1_weights_expected[13] = 19'h6BA8D;
        fc1_weights_expected[14] = 19'h019F0;
        fc1_weights_expected[15] = 19'h4001D;
        fc1_weights_expected[16] = 19'h4BEE2;
        fc1_weights_expected[17] = 19'h16981;
        fc1_weights_expected[18] = 19'h2EF90;
        fc1_weights_expected[19] = 19'h31734;
        fc1_weights_expected[20] = 19'h2733D;
        fc1_weights_expected[21] = 19'h4250C;
        fc1_weights_expected[22] = 19'h698E4;
        fc1_weights_expected[23] = 19'h10CF0;
        fc1_weights_expected[24] = 19'h1F146;
        fc1_weights_expected[25] = 19'h7F829;
        fc1_weights_expected[26] = 19'h40F08;
        fc1_weights_expected[27] = 19'h2EC48;
        fc1_weights_expected[28] = 19'h7FAA6;
        fc1_weights_expected[29] = 19'h007AF;
        fc1_weights_expected[30] = 19'h6F498;
        fc1_weights_expected[31] = 19'h01697;
        fc1_weights_expected[32] = 19'h409EF;
        fc1_weights_expected[33] = 19'h1A0E5;
        fc1_weights_expected[34] = 19'h6A359;
        fc1_weights_expected[35] = 19'h505EF;
        fc1_weights_expected[36] = 19'h1BFC2;
        fc1_weights_expected[37] = 19'h43BDA;
        fc1_weights_expected[38] = 19'h7291B;
        fc1_weights_expected[39] = 19'h53527;
        fc1_weights_expected[40] = 19'h64A68;
        fc1_weights_expected[41] = 19'h0B59A;
        fc1_weights_expected[42] = 19'h5A76E;
        fc1_weights_expected[43] = 19'h42A9D;
        fc1_weights_expected[44] = 19'h27C14;
        fc1_weights_expected[45] = 19'h79CBF;
        fc1_weights_expected[46] = 19'h49EDC;
        fc1_weights_expected[47] = 19'h45FC7;
        fc1_weights_expected[48] = 19'h69AFF;
        fc1_weights_expected[49] = 19'h648D0;
        fc1_weights_expected[50] = 19'h58B1E;
        fc1_weights_expected[51] = 19'h16FA6;
        fc1_weights_expected[52] = 19'h01349;
        fc1_weights_expected[53] = 19'h21DC8;
        fc1_weights_expected[54] = 19'h38695;
        fc1_weights_expected[55] = 19'h70E26;
        fc1_weights_expected[56] = 19'h02EDA;
        fc1_weights_expected[57] = 19'h1DD9C;
        fc1_weights_expected[58] = 19'h3A80A;
        fc1_weights_expected[59] = 19'h12DEA;
        fc1_weights_expected[60] = 19'h1A917;
        fc1_weights_expected[61] = 19'h7C95F;
        fc1_weights_expected[62] = 19'h06D4D;
        fc1_weights_expected[63] = 19'h5BACA;
        fc1_thresholds_addr = 0;
        fc1_thresholds_expected[0] = 21'h000758;
        fc1_thresholds_expected[1] = 21'h1FFC75;
        fc1_thresholds_expected[2] = 21'h00046E;
        fc1_thresholds_expected[3] = 21'h00047A;
        fc1_thresholds_expected[4] = 21'h000107;
        fc1_thresholds_expected[5] = 21'h1FF9BC;
        fc1_thresholds_expected[6] = 21'h1FFEE4;
        fc1_thresholds_expected[7] = 21'h1FFD33;
        fc1_thresholds_expected[8] = 21'h1FFA13;
        fc1_thresholds_expected[9] = 21'h0000AB;
        fc1_thresholds_expected[10] = 21'h1FFD33;
        fc1_thresholds_expected[11] = 21'h1FF8C0;
        fc1_thresholds_expected[12] = 21'h1FFB99;
        fc1_thresholds_expected[13] = 21'h1FFBC8;
        fc1_thresholds_expected[14] = 21'h00036B;
        fc1_thresholds_expected[15] = 21'h000322;
        fc1_thresholds_expected[16] = 21'h1FF97B;
        fc1_thresholds_expected[17] = 21'h1FFAAB;
        fc1_thresholds_expected[18] = 21'h1FF635;
        fc1_thresholds_expected[19] = 21'h1FFFBE;
        fc1_thresholds_expected[20] = 21'h00073F;
        fc1_thresholds_expected[21] = 21'h1FF765;
        fc1_thresholds_expected[22] = 21'h0001BF;
        fc1_thresholds_expected[23] = 21'h1FF7F7;
        fc1_thresholds_expected[24] = 21'h1FF8D0;
        fc1_thresholds_expected[25] = 21'h1FFCA3;
        fc1_thresholds_expected[26] = 21'h000161;
        fc1_thresholds_expected[27] = 21'h000390;
        fc1_thresholds_expected[28] = 21'h000428;
        fc1_thresholds_expected[29] = 21'h1FFC9F;
        fc1_thresholds_expected[30] = 21'h000BFE;
        fc1_thresholds_expected[31] = 21'h00068A;
        fc1_thresholds_expected[32] = 21'h000170;
        fc1_thresholds_expected[33] = 21'h1FFC11;
        fc1_thresholds_expected[34] = 21'h0006F9;
        fc1_thresholds_expected[35] = 21'h000287;
        fc1_thresholds_expected[36] = 21'h0003ED;
        fc1_thresholds_expected[37] = 21'h1FF952;
        fc1_thresholds_expected[38] = 21'h1FFBCB;
        fc1_thresholds_expected[39] = 21'h0000C4;
        fc1_thresholds_expected[40] = 21'h1FFCEC;
        fc1_thresholds_expected[41] = 21'h1FFD81;
        fc1_thresholds_expected[42] = 21'h000083;
        fc1_thresholds_expected[43] = 21'h1FFF27;
        fc1_thresholds_expected[44] = 21'h1FFA88;
        fc1_thresholds_expected[45] = 21'h1FF905;
        fc1_thresholds_expected[46] = 21'h0004FF;
        fc1_thresholds_expected[47] = 21'h000320;
        fc1_thresholds_expected[48] = 21'h00021F;
        fc1_thresholds_expected[49] = 21'h1FFD8C;
        fc1_thresholds_expected[50] = 21'h000175;
        fc1_thresholds_expected[51] = 21'h1FF5D9;
        fc1_thresholds_expected[52] = 21'h00038A;
        fc1_thresholds_expected[53] = 21'h1FFF5E;
        fc1_thresholds_expected[54] = 21'h00030B;
        fc1_thresholds_expected[55] = 21'h1FFDB7;
        fc1_thresholds_expected[56] = 21'h000250;
        fc1_thresholds_expected[57] = 21'h1FFEAD;
        fc1_thresholds_expected[58] = 21'h000488;
        fc1_thresholds_expected[59] = 21'h000766;
        fc1_thresholds_expected[60] = 21'h1FF773;
        fc1_thresholds_expected[61] = 21'h1FFFA7;
        fc1_thresholds_expected[62] = 21'h1FFFB1;
        fc1_thresholds_expected[63] = 21'h1FFE74;
        fc2_weights_addr = 0;
        fc2_weights_expected[0] = 64'h988B33A2B6E75D6F;
        fc2_weights_expected[1] = 64'h83B205A4D6FCFD64;
        fc2_weights_expected[2] = 64'h8027815D4B126629;
        fc2_weights_expected[3] = 64'hBCE73480BBC56A38;
        fc2_weights_expected[4] = 64'h248BFB855E0582EB;
        fc2_weights_expected[5] = 64'h85B6063A5E8DCFA8;
        fc2_weights_expected[6] = 64'hC5765B626EEDD3E2;
        fc2_weights_expected[7] = 64'h6247F563323C4EDA;
        fc2_weights_expected[8] = 64'h0D904FF9B6CB9909;
        fc2_weights_expected[9] = 64'hF576EC66ECA3844A;
        fc2_weights_expected[10] = 64'h6113F72DC461BAD8;
        fc2_weights_expected[11] = 64'hF80CA2E991152B14;
        fc2_weights_expected[12] = 64'hF2D2D9494E74A3F3;
        fc2_weights_expected[13] = 64'h7A1105345A94638B;
        fc2_weights_expected[14] = 64'h4B3C1D37D5AF7DF4;
        fc2_weights_expected[15] = 64'h355C7CABE1A18919;
        fc2_weights_expected[16] = 64'h2116CA457064C300;
        fc2_weights_expected[17] = 64'hBDBA8730699E4369;
        fc2_weights_expected[18] = 64'h1FCA1E5AB09E0156;
        fc2_weights_expected[19] = 64'h8D893315D39F427A;
        fc2_weights_expected[20] = 64'h7541BA47E176885F;
        fc2_weights_expected[21] = 64'h859F6C7F94513A8E;
        fc2_weights_expected[22] = 64'h2540D8081B3EB2DB;
        fc2_weights_expected[23] = 64'hFBDFE846FF16B1DE;
        fc2_weights_expected[24] = 64'h0507750052840BF7;
        fc2_weights_expected[25] = 64'h9DC841D35B9256D9;
        fc2_weights_expected[26] = 64'h81A3EFEBB0A19820;
        fc2_weights_expected[27] = 64'h97B586FBB50C497D;
        fc2_weights_expected[28] = 64'hB0A9BCEB37496F78;
        fc2_weights_expected[29] = 64'h5289238B3AFAE574;
        fc2_weights_expected[30] = 64'h520D4CDFA37AA505;
        fc2_weights_expected[31] = 64'h7395382BA031ACEC;
        fc2_thresholds_addr = 0;
        fc2_thresholds_expected[0] = 8'h01;
        fc2_thresholds_expected[1] = 8'h04;
        fc2_thresholds_expected[2] = 8'hFC;
        fc2_thresholds_expected[3] = 8'h02;
        fc2_thresholds_expected[4] = 8'hFF;
        fc2_thresholds_expected[5] = 8'h02;
        fc2_thresholds_expected[6] = 8'h01;
        fc2_thresholds_expected[7] = 8'h02;
        fc2_thresholds_expected[8] = 8'hFE;
        fc2_thresholds_expected[9] = 8'h05;
        fc2_thresholds_expected[10] = 8'h04;
        fc2_thresholds_expected[11] = 8'h02;
        fc2_thresholds_expected[12] = 8'h02;
        fc2_thresholds_expected[13] = 8'hFE;
        fc2_thresholds_expected[14] = 8'h03;
        fc2_thresholds_expected[15] = 8'h00;
        fc2_thresholds_expected[16] = 8'h03;
        fc2_thresholds_expected[17] = 8'h01;
        fc2_thresholds_expected[18] = 8'hFC;
        fc2_thresholds_expected[19] = 8'hFC;
        fc2_thresholds_expected[20] = 8'h01;
        fc2_thresholds_expected[21] = 8'h01;
        fc2_thresholds_expected[22] = 8'hFB;
        fc2_thresholds_expected[23] = 8'h01;
        fc2_thresholds_expected[24] = 8'h00;
        fc2_thresholds_expected[25] = 8'hFD;
        fc2_thresholds_expected[26] = 8'h01;
        fc2_thresholds_expected[27] = 8'h02;
        fc2_thresholds_expected[28] = 8'h03;
        fc2_thresholds_expected[29] = 8'h01;
        fc2_thresholds_expected[30] = 8'h04;
        fc2_thresholds_expected[31] = 8'h03;
        fc3_weights_addr = 0;
        fc3_weights_expected[0] = 32'hB3FCA09C;
        fc3_weights_expected[1] = 32'h08736356;
        fc3_weights_expected[2] = 32'h5B426985;
        fc3_weights_expected[3] = 32'h0822C36C;
        fc3_weights_expected[4] = 32'h314834EE;
        fc3_weights_expected[5] = 32'h94F09751;
        fc3_weights_expected[6] = 32'hF4A0C162;
        fc3_weights_expected[7] = 32'h0776A91D;
        fc3_weights_expected[8] = 32'hE1D492C0;
        fc3_weights_expected[9] = 32'hD8B28F80;
        fc3_bias_addr = 0;
        fc3_bias_expected[0] = 32'hFFEACCD6;
        fc3_bias_expected[1] = 32'hFFF2F8E8;
        fc3_bias_expected[2] = 32'hFFF6A330;
        fc3_bias_expected[3] = 32'h000545E8;
        fc3_bias_expected[4] = 32'hFFDBE47F;
        fc3_bias_expected[5] = 32'h0048475B;
        fc3_bias_expected[6] = 32'h001B8398;
        fc3_bias_expected[7] = 32'hFFED653A;
        fc3_bias_expected[8] = 32'hFFF18FDB;
        fc3_bias_expected[9] = 32'hFFE5C2DA;
        $display("Testing fc1_weights_rom");
        for (i = 0; i < 64; i = i + 1) begin
            @(negedge clka);
            fc1_weights_addr = i;
            @(posedge clka);
            #1;
            if (fc1_weights_data === fc1_weights_expected[i])
                passed = passed + 1;
            else begin
                failed = failed + 1;
                $display("FAIL fc1_weights addr=%0d RTL=%h Expected=%h",
                         i, fc1_weights_data, fc1_weights_expected[i]);
            end
        end
        $display("Testing fc1_thresholds_rom");
        for (i = 0; i < 64; i = i + 1) begin
            @(negedge clka);
            fc1_thresholds_addr = i;
            @(posedge clka);
            #1;
            if (fc1_thresholds_data === fc1_thresholds_expected[i])
                passed = passed + 1;
            else begin
                failed = failed + 1;
                $display("FAIL fc1_thresholds addr=%0d RTL=%h Expected=%h",
                         i, fc1_thresholds_data, fc1_thresholds_expected[i]);
            end
        end
        $display("Testing fc2_weights_rom");
        for (i = 0; i < 32; i = i + 1) begin
            @(negedge clka);
            fc2_weights_addr = i;
            @(posedge clka);
            #1;
            if (fc2_weights_data === fc2_weights_expected[i])
                passed = passed + 1;
            else begin
                failed = failed + 1;
                $display("FAIL fc2_weights addr=%0d RTL=%h Expected=%h",
                         i, fc2_weights_data, fc2_weights_expected[i]);
            end
        end
        $display("Testing fc2_thresholds_rom");
        for (i = 0; i < 32; i = i + 1) begin
            @(negedge clka);
            fc2_thresholds_addr = i;
            @(posedge clka);
            #1;
            if (fc2_thresholds_data === fc2_thresholds_expected[i])
                passed = passed + 1;
            else begin
                failed = failed + 1;
                $display("FAIL fc2_thresholds addr=%0d RTL=%h Expected=%h",
                         i, fc2_thresholds_data, fc2_thresholds_expected[i]);
            end
        end
        $display("Testing fc3_weights_rom");
        for (i = 0; i < 10; i = i + 1) begin
            @(negedge clka);
            fc3_weights_addr = i;
            @(posedge clka);
            #1;
            if (fc3_weights_data === fc3_weights_expected[i])
                passed = passed + 1;
            else begin
                failed = failed + 1;
                $display("FAIL fc3_weights addr=%0d RTL=%h Expected=%h",
                         i, fc3_weights_data, fc3_weights_expected[i]);
            end
        end
        $display("Testing fc3_bias_rom");
        for (i = 0; i < 10; i = i + 1) begin
            @(negedge clka);
            fc3_bias_addr = i;
            @(posedge clka);
            #1;
            if (fc3_bias_data === fc3_bias_expected[i])
                passed = passed + 1;
            else begin
                failed = failed + 1;
                $display("FAIL fc3_bias addr=%0d RTL=%h Expected=%h",
                         i, fc3_bias_data, fc3_bias_expected[i]);
            end
        end
        $display("Total words checked: %0d", passed + failed);
        $display("Tests Passed: %0d", passed);
        $display("Tests Failed: %0d", failed);
        if (failed == 0 && passed == 212)
            $display("ALL PARAMETER ROM TESTS PASSED");
        else
            $display("PARAMETER ROM VERIFICATION FAILED");
        $finish;
    end
endmodule
