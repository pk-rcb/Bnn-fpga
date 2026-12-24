`timescale 1ns / 1ps

module tb_argmax;

    reg [319:0] i_logits_flat;
    wire [3:0] o_predicted_class;

    integer i;
    integer passed;
    integer failed;

    argmax uut (
        .i_logits_flat(i_logits_flat),
        .o_predicted_class(o_predicted_class)
    );

    task check_result;
        input [3:0] expected;
        begin
            #10;

            if (o_predicted_class === expected) begin
                $display("PASSED: RTL=%0d, Expected=%0d",
                         o_predicted_class, expected);
                passed = passed + 1;
            end
            else begin
                $display("FAILED: RTL=%0d, Expected=%0d",
                         o_predicted_class, expected);
                failed = failed + 1;
            end
        end
    endtask

    initial begin

        passed = 0;
        failed = 0;

        // TEST 1: Increasing logits
        $display("TEST 1: Increasing logits");

        for (i = 0; i < 10; i = i + 1)
            i_logits_flat[i*32 +: 32] = i * 100;

        check_result(4'd9);


        // TEST 2: All negative logits
        $display("TEST 2: All negative logits");

        for (i = 0; i < 10; i = i + 1)
            i_logits_flat[i*32 +: 32] = -1000;

        i_logits_flat[3*32 +: 32] = -100;

        check_result(4'd3);


        // TEST 3: Equal maximum logits
        $display("TEST 3: Equal maximum logits");

        i_logits_flat = 320'b0;

        i_logits_flat[2*32 +: 32] = 500;
        i_logits_flat[7*32 +: 32] = 500;

        check_result(4'd2);


        // TEST 4: All logits equal
        $display("TEST 4: All logits equal");

        for (i = 0; i < 10; i = i + 1)
            i_logits_flat[i*32 +: 32] = 100;

        check_result(4'd0);


        // TEST 5: Actual GAS BNN FC3 outputs
        $display("TEST 5: Actual GAS BNN model");

        i_logits_flat[0*32 +: 32] =  32'sd32165078;
        i_logits_flat[1*32 +: 32] = -32'sd853784;
        i_logits_flat[2*32 +: 32] =  32'sd402039600;
        i_logits_flat[3*32 +: 32] = -32'sd100317720;
        i_logits_flat[4*32 +: 32] =  32'sd131851391;
        i_logits_flat[5*32 +: 32] = -32'sd297253029;
        i_logits_flat[6*32 +: 32] = -32'sd98860136;
        i_logits_flat[7*32 +: 32] = -32'sd1219270;
        i_logits_flat[8*32 +: 32] = -32'sd101609509;
        i_logits_flat[9*32 +: 32] = -32'sd68828454;

        check_result(4'd2);


        // FINAL SUMMARY
        $display("--------------------------------");
        $display("Total Tests  : %0d", passed + failed);
        $display("Tests Passed : %0d", passed);
        $display("Tests Failed : %0d", failed);

        if (failed == 0)
            $display("ALL ARGMAX TESTS PASSED");
        else
            $display("ARGMAX VERIFICATION FAILED");

        $finish;

    end

endmodule