`timescale 1ns / 1ps

// Isolated test of dataset_controller with synthetic one-cycle ROMs
// and a variable-latency mock BNN. No real model parameters are used.
module tb_dataset_controller;
    reg r_clk, r_rst, r_start, r_enable_ready;
    reg [303:0] r_x_data;
    reg [3:0] r_y_data;
    reg r_mock_busy, r_bnn_done;
    reg [3:0] r_predicted_class, r_pending_prediction;
    integer r_latency;

    wire [10:0] w_addr, w_processed, w_correct, w_incorrect;
    wire [303:0] w_bnn_x_flat;
    wire w_bnn_ready, w_bnn_start, w_busy, w_done, w_result_valid;
    wire [10:0] w_result_index;
    wire [3:0] w_result_prediction, w_result_label;

    integer accepted, received, expected_correct, expected_incorrect;
    integer failures, full_runs, total_results;

    dataset_controller uut (
        .i_clk(r_clk),
        .i_rst(r_rst),
        .i_start(r_start),
        .o_rom_addr(w_addr),
        .i_x_data(r_x_data),
        .i_y_data(r_y_data),
        .i_bnn_ready(w_bnn_ready),
        .i_bnn_done(r_bnn_done),
        .i_predicted_class(r_predicted_class),
        .o_bnn_start(w_bnn_start),
        .o_bnn_x_flat(w_bnn_x_flat),
        .o_busy(w_busy),
        .o_done(w_done),
        .o_processed_count(w_processed),
        .o_correct_count(w_correct),
        .o_incorrect_count(w_incorrect),
        .o_result_valid(w_result_valid),
        .o_result_index(w_result_index),
        .o_result_prediction(w_result_prediction),
        .o_result_label(w_result_label)
    );

    initial r_clk = 1'b0;
    always #5 r_clk = ~r_clk;

    function [3:0] label_for;
        input integer idx;
        begin
            label_for = idx % 10;
        end
    endfunction

    function [3:0] prediction_for;
        input integer idx;
        begin
            // Deliberately misclassify addresses divisible by seven.
            if ((idx % 7) == 0)
                prediction_for = (idx + 1) % 10;
            else
                prediction_for = label_for(idx);
        end
    endfunction

    // Simulated synchronous ROMs: unique sample content encodes address.
    always @(posedge r_clk) begin
        r_x_data <= {293'd0, w_addr};
        r_y_data <= label_for(w_addr);
    end

    assign w_bnn_ready = !r_rst && r_enable_ready &&
                         !r_mock_busy && !r_bnn_done;

    // Mock BNN with variable 1-to-3-clock inference latency.
    always @(posedge r_clk) begin
        if (r_rst) begin
            r_mock_busy          <= 1'b0;
            r_bnn_done           <= 1'b0;
            r_predicted_class    <= 4'd0;
            r_pending_prediction <= 4'd0;
            r_latency            <= 0;
        end else begin
            r_bnn_done <= 1'b0;
            if (w_bnn_start && w_bnn_ready) begin
                r_mock_busy <= 1'b1;
                r_latency <= 1 + (w_bnn_x_flat[10:0] % 3);
                r_pending_prediction <= prediction_for(w_bnn_x_flat[10:0]);
            end else if (r_mock_busy) begin
                if (r_latency == 1) begin
                    r_mock_busy <= 1'b0;
                    r_predicted_class <= r_pending_prediction;
                    r_bnn_done <= 1'b1;
                    r_latency <= 0;
                end else begin
                    r_latency <= r_latency - 1;
                end
            end
        end
    end

    // Scoreboard: acceptance checks before the clock update,
    // result and counter checks after nonblocking assignments settle.
    always @(posedge r_clk) begin
        if (r_rst || (r_start && !w_busy)) begin
            accepted = 0;
            received = 0;
            expected_correct = 0;
            expected_incorrect = 0;
        end
        if (!r_rst && w_bnn_start) begin
            if (w_bnn_ready !== 1'b1 ||
                accepted >= 1107 ||
                w_bnn_x_flat !== {293'd0, accepted[10:0]} ||
                w_addr !== accepted[10:0]) begin
                failures = failures + 1;
                $display("FAIL: BNN start/sample order at index %0d", accepted);
            end
            accepted = accepted + 1;
        end

        #1;
        if (!r_rst) begin
            if (w_addr > 11'd1106) begin
                failures = failures + 1;
                $display("FAIL: Invalid ROM address %0d", w_addr);
            end
            if (w_result_valid === 1'b1) begin
                if (received >= 1107 || accepted != received + 1 ||
                    w_result_index !== received[10:0] ||
                    w_result_label !== label_for(received) ||
                    w_result_prediction !== prediction_for(received)) begin
                    failures = failures + 1;
                    $display("FAIL: Result alignment at index %0d", received);
                end
                if (prediction_for(received) == label_for(received))
                    expected_correct = expected_correct + 1;
                else
                    expected_incorrect = expected_incorrect + 1;
                received = received + 1;
                total_results = total_results + 1;
                if (w_processed !== received[10:0] ||
                    w_correct !== expected_correct[10:0] ||
                    w_incorrect !== expected_incorrect[10:0]) begin
                    failures = failures + 1;
                    $display("FAIL: Counter update at result %0d", received);
                end
            end
        end
    end

    task begin_run;
        begin
            @(negedge r_clk);
            r_enable_ready = 1'b0;
            r_start = 1'b1;
            @(negedge r_clk);
            r_start = 1'b0;

            // Hold the mock BNN unavailable; the dataset must wait.
            repeat (10) @(negedge r_clk);
            if (accepted != 0 || received != 0 ||
                w_addr !== 11'd0 || w_processed !== 11'd0 ||
                w_correct !== 11'd0 || w_incorrect !== 11'd0 ||
                w_busy !== 1'b1 || w_done !== 1'b0) begin
                failures = failures + 1;
                $display("FAIL: Start/restart or wait-for-ready behavior");
            end else
                $display("PASS: Wait for BNN ready, counters cleared");
            r_enable_ready = 1'b1;
        end
    endtask

    task finish_run;
        integer waited;
        begin
            waited = 0;
            while (w_done !== 1'b1 && waited < 20000) begin
                @(negedge r_clk);
                waited = waited + 1;
            end
            $display("Processed=%0d Correct=%0d Incorrect=%0d",
                w_processed, w_correct, w_incorrect);
            if (w_done !== 1'b1 || w_busy !== 1'b0 ||
                accepted != 1107 || received != 1107 ||
                w_processed !== 11'd1107 ||
                w_correct !== 11'd948 || w_incorrect !== 11'd159 ||
                w_addr !== 11'd1106) begin
                failures = failures + 1;
                $display("FAIL: Final run result or timeout");
            end else begin
                full_runs = full_runs + 1;
                $display("PASS: Completed all 1107 mock inferences");
            end

            repeat (5) @(negedge r_clk);
            if (w_done !== 1'b1 || accepted != 1107 ||
                w_processed !== 11'd1107 || w_correct !== 11'd948 ||
                w_incorrect !== 11'd159 || w_result_valid !== 1'b0) begin
                failures = failures + 1;
                $display("FAIL: Completion/counter retention");
            end else
                $display("PASS: Done and counters retained");
        end
    endtask

    initial begin
        r_rst = 1'b1;
        r_start = 1'b0;
        r_enable_ready = 1'b0;
        failures = 0;
        full_runs = 0;
        total_results = 0;
        repeat (2) @(negedge r_clk);
        r_rst = 1'b0;

        $display("TEST 1: Full dataset with mock BNN");
        begin_run;
        finish_run;

        $display("TEST 2: Restart without reset");
        begin_run;
        finish_run;

        $display("TEST 3: Reset while inference outstanding");
        begin_run;
        wait (r_mock_busy === 1'b1);
        @(negedge r_clk);
        r_rst = 1'b1;
        repeat (2) @(negedge r_clk);
        if ({w_busy,w_done,w_result_valid,w_bnn_start} !== 4'b0000 ||
            w_processed !== 11'd0 || w_correct !== 11'd0 ||
            w_incorrect !== 11'd0 || w_addr !== 11'd0)
            begin
                failures = failures + 1;
                $display("FAIL: Reset during inference");
            end
        else
            $display("PASS: Reset cancels outstanding inference");

        $display("--------------------------------");
        $display("Full runs completed : %0d / 2", full_runs);
        $display("Result records checked: %0d", total_results);
        $display("Errors              : %0d", failures);
        if (failures == 0 && full_runs == 2 && total_results == 2214)
            $display("ALL DATASET CONTROLLER TESTS PASSED");
        else
            $display("DATASET CONTROLLER TEST FAILED");
        $finish;
    end

    // Prevent hanging simulations if a request is never issued.
    initial begin
        #1000000;
        $display("FAIL: TESTBENCH TIMEOUT");
        $finish;
    end
endmodule
