`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 18.12.2026 15:58:26
// Design Name: 
// Module Name: tb_bnn_controller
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


`timescale 1ns / 1ps

// Verify ready/start handshaking, capture enables, done pulse, and recovery.
module tb_bnn_controller;

    reg r_clk, r_rst, r_start, r_params_ready;
    wire w_ready, w_busy, w_done;
    wire w_capture_input, w_capture_result;
    integer passed, failed;
    integer accepted_inputs, captured_results;

    bnn_controller uut (
        .i_clk(r_clk),
        .i_rst(r_rst),
        .i_start(r_start),
        .i_params_ready(r_params_ready),
        .o_ready(w_ready),
        .o_busy(w_busy),
        .o_done(w_done),
        .o_capture_input(w_capture_input),
        .o_capture_result(w_capture_result)
    );

    initial r_clk = 1'b0;
    always #5 r_clk = ~r_clk;

    // Count capture enables at the actual register sampling edges.
    always @(posedge r_clk) begin
        if (w_capture_input === 1'b1)
            accepted_inputs = accepted_inputs + 1;
        if (w_capture_result === 1'b1)
            captured_results = captured_results + 1;
    end

    // Apply stimulus away from the positive clock edge.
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

    // Sample after the FSM's nonblocking state update.
    task tick;
        begin
            @(posedge r_clk);
            #1;
        end
    endtask

    // Signal order: ready, busy, done, capture_input, capture_result.
    task check_signals;
        input [8*72-1:0] description;
        input [4:0] expected;
        reg [4:0] actual;
        begin
            actual = {w_ready, w_busy, w_done,
                      w_capture_input, w_capture_result};
            if (actual === expected) begin
                passed = passed + 1;
                $display("PASS: %0s", description);
            end else begin
                failed = failed + 1;
                $display("FAIL: %0s: actual=%b expected=%b",
                         description, actual, expected);
            end
        end
    endtask

    initial begin
        r_rst = 1'b1;
        r_start = 1'b0;
        r_params_ready = 1'b0;
        passed = 0;
        failed = 0;
        accepted_inputs = 0;
        captured_results = 0;

        $display("TEST 1: Reset and premature start");
        tick;
        check_signals("Reset: no inference", 5'b00000);
        drive(0, 0, 1);
        check_signals("Start blocked while parameters unavailable", 5'b00000);
        tick;
        check_signals("Premature request not accepted", 5'b00000);
        drive(0, 1, 0);
        tick;
        check_signals("Ready once parameters loaded", 5'b10000);

        $display("TEST 2: Normal inference and busy request");
        drive(0, 1, 1);
        check_signals("Start enables input capture", 5'b10010);
        tick;
        check_signals("Execute: busy and result capture enabled", 5'b01001);
        // Keep start asserted during EXECUTE; no second input accepted.
        tick;
        check_signals("Done: result captured, no input capture", 5'b00100);
        drive(0, 1, 0);
        tick;
        check_signals("Done pulse ended; ready again", 5'b10000);

        $display("TEST 3: Second inference");
        drive(0, 1, 1);
        check_signals("Second input accepted", 5'b10010);
        tick;
        check_signals("Second inference executing", 5'b01001);
        drive(0, 1, 0);
        tick;
        check_signals("Second result valid", 5'b00100);
        tick;
        check_signals("Ready after second transaction", 5'b10000);

        $display("TEST 4: Parameter-ready loss during inference");
        drive(0, 1, 1);
        check_signals("Third input accepted", 5'b10010);
        tick;
        check_signals("Third inference executing", 5'b01001);
        drive(0, 0, 0);
        check_signals("Parameter loss blocks result capture", 5'b01000);
        tick;
        check_signals("Aborted transaction; waiting for parameters", 5'b00000);
        drive(0, 1, 0);
        tick;
        check_signals("Ready after parameter recovery", 5'b10000);

        $display("TEST 5: Reset during inference");
        drive(0, 1, 1);
        check_signals("Fourth input accepted", 5'b10010);
        tick;
        check_signals("Fourth inference executing", 5'b01001);
        drive(1, 0, 0);
        check_signals("Reset disables all outputs and capture enables", 5'b00000);
        tick;
        check_signals("Reset returns FSM to wait state", 5'b00000);
        drive(0, 0, 0);
        tick;
        check_signals("No inference before parameter reload", 5'b00000);
        drive(0, 1, 0);
        tick;
        check_signals("Ready after reset and reload", 5'b10000);

        $display("TEST 6: Inference after recovery");
        drive(0, 1, 1);
        check_signals("Fifth input accepted", 5'b10010);
        tick;
        check_signals("Fifth inference executing", 5'b01001);
        drive(0, 1, 0);
        tick;
        check_signals("Recovered inference done", 5'b00100);
        tick;
        check_signals("Final ready state", 5'b10000);

        // Exactly two accepted transactions were intentionally aborted.
        if (accepted_inputs == 5 && captured_results == 3) begin
            passed = passed + 1;
            $display("PASS: Capture edge counts");
        end else begin
            failed = failed + 1;
            $display("FAIL: Capture edge counts");
        end

        $display("--------------------------------");
        $display("Input captures : %0d", accepted_inputs);
        $display("Result captures: %0d", captured_results);
        $display("Checks passed  : %0d", passed);
        $display("Checks failed  : %0d", failed);
        if (failed == 0 && passed == 28)
            $display("ALL BNN CONTROLLER TESTS PASSED");
        else
            $display("BNN CONTROLLER TEST FAILED");
        $finish;
    end
endmodule

