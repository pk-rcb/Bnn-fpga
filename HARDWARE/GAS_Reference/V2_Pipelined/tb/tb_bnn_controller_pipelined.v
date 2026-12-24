`timescale 1ns / 1ps

// Verify the four-stage controller, capture ordering, busy request
// rejection, abort and reset at every compute stage, and recovery.
module tb_bnn_controller_pipelined;
    reg r_clk, r_rst, r_start, r_params_ready;
    wire w_ready, w_busy, w_done;
    wire w_capture_input, w_capture_fc1, w_capture_fc2;
    wire w_capture_fc3, w_capture_result;

    integer passed, failed;
    integer accepted_inputs, captured_fc1, captured_fc2;
    integer captured_fc3, captured_results;
    integer abort_stage;

    bnn_controller_pipelined uut (
        .i_clk(r_clk),
        .i_rst(r_rst),
        .i_start(r_start),
        .i_params_ready(r_params_ready),
        .o_ready(w_ready),
        .o_busy(w_busy),
        .o_done(w_done),
        .o_capture_input(w_capture_input),
        .o_capture_fc1(w_capture_fc1),
        .o_capture_fc2(w_capture_fc2),
        .o_capture_fc3(w_capture_fc3),
        .o_capture_result(w_capture_result)
    );

    initial r_clk = 1'b0;
    always #5 r_clk = ~r_clk;

    // Count actual rising edges on which the registers capture.
    always @(posedge r_clk) begin
        if (w_capture_input === 1'b1) accepted_inputs = accepted_inputs + 1;
        if (w_capture_fc1 === 1'b1) captured_fc1 = captured_fc1 + 1;
        if (w_capture_fc2 === 1'b1) captured_fc2 = captured_fc2 + 1;
        if (w_capture_fc3 === 1'b1) captured_fc3 = captured_fc3 + 1;
        if (w_capture_result === 1'b1) captured_results = captured_results + 1;
    end

    task drive;
        input rst, params_ready, start;
        begin
            @(negedge r_clk);
            r_rst = rst;
            r_params_ready = params_ready;
            r_start = start;
            #1;
        end
    endtask

    task tick;
        begin
            @(posedge r_clk);
            #1;
        end
    endtask

    // Order: ready, busy, done, input, FC1, FC2, FC3, result.
    task check_signals;
        input [8*80-1:0] description;
        input [7:0] expected;
        reg [7:0] actual;
        begin
            actual = {w_ready,w_busy,w_done,w_capture_input,
                      w_capture_fc1,w_capture_fc2,w_capture_fc3,w_capture_result};
            if (actual === expected) begin
                passed = passed + 1;
                $display("PASS: %0s", description);
            end else begin
                failed = failed + 1;
                $display("FAIL: %0s actual=%b expected=%b at %0t",
                         description, actual, expected, $time);
            end
        end
    endtask

    task check_stage;
        input integer stage;
        begin
            case (stage)
                1: check_signals("FC1 enable only",    8'b01001000);
                2: check_signals("FC2 enable only",    8'b01000100);
                3: check_signals("FC3 enable only",    8'b01000010);
                4: check_signals("Argmax result enable only", 8'b01000001);
                default: begin
                    failed = failed + 1;
                    $display("FAIL: Invalid test stage");
                end
            endcase
        end
    endtask

    task start_transaction;
        begin
            drive(0,1,1);
            check_signals("Accept input while ready", 8'b10010000);
            tick;
            check_stage(1);
        end
    endtask

    task complete_transaction;
        integer stage;
        begin
            start_transaction;
            // Keep start asserted during busy to test request rejection.
            for (stage = 2; stage <= 4; stage = stage + 1) begin
                tick;
                check_stage(stage);
            end
            tick;
            check_signals("Done pulse after fourth compute edge", 8'b00100000);
            drive(0,1,0);
            tick;
            check_signals("Ready again after done", 8'b10000000);
        end
    endtask

    task abort_transaction;
        input integer target_stage;
        input reset_abort;
        integer stage;
        begin
            start_transaction;
            for (stage = 2; stage <= target_stage; stage = stage + 1) begin
                tick;
                check_stage(stage);
            end
            // Abort before the edge that would capture this stage.
            if (reset_abort) begin
                drive(1,1,0);
                check_signals("Reset blocks all capture enables", 8'b00000000);
            end else begin
                drive(0,0,0);
                check_signals("Parameter loss blocks all captures", 8'b01000000);
            end
            tick;
            check_signals("Aborted transaction returns to wait", 8'b00000000);
            drive(0,1,0);
            tick;
            check_signals("Ready after recovery", 8'b10000000);
        end
    endtask

    initial begin
        r_rst = 1;
        r_start = 0;
        r_params_ready = 0;
        passed = 0;
        failed = 0;
        accepted_inputs = 0;
        captured_fc1 = 0;
        captured_fc2 = 0;
        captured_fc3 = 0;
        captured_results = 0;

        $display("TEST 1: Reset and premature start");
        tick;
        check_signals("Reset clears handshake", 8'b00000000);
        drive(0,0,1);
        check_signals("Start blocked without parameters", 8'b00000000);
        tick;
        check_signals("Premature input not accepted", 8'b00000000);
        drive(0,1,0);
        tick;
        check_signals("Ready after parameters loaded", 8'b10000000);

        $display("TEST 2: Two normal transactions");
        complete_transaction;
        complete_transaction;

        $display("TEST 3: Parameter loss at every compute stage");
        for (abort_stage = 1; abort_stage <= 4; abort_stage = abort_stage + 1) begin
            $display("Abort at stage %0d", abort_stage);
            abort_transaction(abort_stage, 1'b0);
        end

        $display("TEST 4: Reset at every compute stage");
        for (abort_stage = 1; abort_stage <= 4; abort_stage = abort_stage + 1) begin
            $display("Reset at stage %0d", abort_stage);
            abort_transaction(abort_stage, 1'b1);
        end

        $display("TEST 5: Normal inference after recovery");
        complete_transaction;

        // Three completed transactions plus eight deliberately aborted ones.
        if (accepted_inputs == 11 && captured_fc1 == 9 &&
            captured_fc2 == 7 && captured_fc3 == 5 &&
            captured_results == 3) begin
            passed = passed + 1;
            $display("PASS: Capture edge counts");
        end else begin
            failed = failed + 1;
            $display("FAIL: Capture edge counts");
        end

        $display("--------------------------------");
        $display("Input captures : %0d", accepted_inputs);
        $display("FC1 captures   : %0d", captured_fc1);
        $display("FC2 captures   : %0d", captured_fc2);
        $display("FC3 captures   : %0d", captured_fc3);
        $display("Result captures: %0d", captured_results);
        $display("Checks passed  : %0d", passed);
        $display("Checks failed  : %0d", failed);
        if (failed == 0 && passed == 78)
            $display("ALL PIPELINED CONTROLLER TESTS PASSED");
        else
            $display("PIPELINED CONTROLLER TEST FAILED");
        $finish;
    end

    // Guard against a simulation stuck in a wait.
    initial begin
        #10000;
        $display("FAIL: Testbench timeout");
        $finish;
    end
endmodule
