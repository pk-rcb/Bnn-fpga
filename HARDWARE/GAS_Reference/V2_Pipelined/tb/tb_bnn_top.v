`timescale 1ns / 1ps
// Integrated simulation: real ROM IPs, clocked control and registered prediction.
module tb_bnn_top;
    reg r_clk, r_rst, r_start;
    reg [303:0] r_x_flat;
    wire w_params_ready, w_ready, w_busy, w_done;
    wire [3:0] w_predicted_class;
    integer passed, failed, transactions;

    bnn_top uut (
        .i_clk(r_clk),
        .i_rst(r_rst),
        .i_start(r_start),
        .i_x_flat(r_x_flat),
        .o_params_ready(w_params_ready),
        .o_ready(w_ready),
        .o_busy(w_busy),
        .o_done(w_done),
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
            end else begin
                failed = failed + 1;
                $display("FAIL: %0s at %0t", description, $time);
            end
        end
    endtask

    task reset_and_load;
        integer cycle;
        reg load_ok;
        begin
            @(negedge r_clk);
            r_rst = 1'b1;
            r_start = 1'b0;
            repeat (2) @(posedge r_clk);
            #1;
            check_condition("Reset clears output and readiness",
                {w_params_ready,w_ready,w_busy,w_done,w_predicted_class}
                    === 8'b00000000);

            @(negedge r_clk);
            r_rst = 1'b0;
            // Attempt to start before loading; request must be ignored.
            r_start = 1'b1;
            load_ok = 1'b1;
            for (cycle = 1; cycle <= 65; cycle = cycle + 1) begin
                tick;
                if ({w_ready,w_busy,w_done} !== 3'b000 ||
                    w_params_ready !== (cycle == 65) ||
                    uut.w_capture_input !== 1'b0)
                    load_ok = 1'b0;
                if (cycle == 1) begin
                    check_condition("Premature start ignored",
                        uut.r_x_flat === 304'd0);
                    @(negedge r_clk);
                    r_start = 1'b0;
                end
            end
            check_condition("ROM loading takes exactly 65 cycles", load_ok);
            tick;
            check_condition("Controller ready on cycle 66",
                {w_params_ready,w_ready,w_busy,w_done} === 4'b1100);
            $display("ROM load complete; engine ready after 66 clock cycles");
        end
    endtask

    task run_sample;
        input integer idx;
        input [303:0] sample;
        input [63:0] expected_fc1;
        input [31:0] expected_fc2;
        input [319:0] expected_logits;
        input [3:0] expected_class;
        reg [3:0] previous_class;
        begin
            $display("TEST SAMPLE %0d",idx);
            check_condition("Ready before request",
                {w_params_ready,w_ready,w_busy,w_done} === 4'b1100);
            previous_class = w_predicted_class;
            @(negedge r_clk);
            r_x_flat = sample;
            r_start = 1'b1;
            tick;
            check_condition("Input captured and engine busy",
                {w_ready,w_busy,w_done} === 3'b010 &&
                uut.r_x_flat === sample);
            check_condition("Output remains unchanged during execute",
                w_predicted_class === previous_class);

            // Change external input while busy; registered sample must hold.
            @(negedge r_clk);
            r_start = 1'b0;
            r_x_flat = ~sample;
            tick;
            check_condition("Input isolated from external changes",
                uut.r_x_flat === sample);
            check_condition("FC1 binary activations match Python",
                uut.w_fc1_activation_bits === expected_fc1);
            check_condition("FC2 binary activations match Python",
                uut.w_fc2_activation_bits === expected_fc2);
            check_condition("All 10 logits match Python",
                uut.w_logits_flat === expected_logits);
            check_condition("Done pulse and registered class match",
                {w_ready,w_busy,w_done} === 3'b001 &&
                w_predicted_class === expected_class);
            $display("Prediction RTL=%0d Python=%0d",
                w_predicted_class,expected_class);
            if (w_predicted_class === expected_class && w_done === 1'b1)
                transactions = transactions + 1;

            tick;
            check_condition("Ready again; previous result retained",
                {w_params_ready,w_ready,w_busy,w_done} === 4'b1100 &&
                w_predicted_class === expected_class);
        end
    endtask

    initial begin
        r_rst = 1'b1;
        r_start = 1'b0;
        r_x_flat = {304{1'b1}};
        passed = 0;
        failed = 0;
        transactions = 0;
        $display("TEST 1: Load ROMs and infer three real GAS samples");
        reset_and_load;
        run_sample(0, 304'hEE8E0D9811AAEC250BE515EC1FE1068EEC551B890DC3EC2519940C58FC56FCB803CBFB56037F,
            64'hC01995B4131A5FE5, 32'h7B4A6887,
            320'hFBE5C2DAF9F18FDBFFED653AFA1B8398EE48475B07DBE47FFA0545E817F6A330FFF2F8E801EACCD6, 4'd2);
        run_sample(1, 304'hFC66075A025900670AB0FE9800BC0490FD4C121FF921F03FFE1A0196FEE1FCB80B7108CD0B0E,
            64'h70CDBD80B3182FDE, 32'hF3DCA899,
            320'hFFE5C2DA09F18FDB07ED653AFA1B8398FE48475BFFDBE47FEE0545E803F6A330EFF2F8E815EACCD6, 4'd0);
        run_sample(2, 304'h04E5F68FFB600261F75BFD17014BF837FCBA012BFDA9FD5500D2F906FE2C0EC1F188FB56F249,
            64'h8F364F744CA1F1A0, 32'h05236766,
            320'hFBE5C2DAF5F18FDBFFED653A061B8398FE48475B03DBE47F0E0545E8FFF6A3300FF2F8E8F1EACCD6, 4'd1);
        $display("TEST 2: Reset, reload ROMs, and infer again");
        reset_and_load;
        run_sample(0, 304'hEE8E0D9811AAEC250BE515EC1FE1068EEC551B890DC3EC2519940C58FC56FCB803CBFB56037F,
            64'hC01995B4131A5FE5, 32'h7B4A6887,
            320'hFBE5C2DAF9F18FDBFFED653AFA1B8398EE48475B07DBE47FFA0545E817F6A330FFF2F8E801EACCD6, 4'd2);
        $display("--------------------------------");
        $display("Predictions matched: %0d / 4", transactions);
        $display("Checks passed      : %0d", passed);
        $display("Checks failed      : %0d", failed);
        if (failed == 0 && passed == 44 && transactions == 4)
            $display("ALL BNN TOP-LEVEL TESTS PASSED");
        else
            $display("BNN TOP-LEVEL TEST FAILED");
        $finish;
    end
endmodule
