`timescale 1ns / 1ps
// Full-width, self-checking testbench: dataset vectors are never synthesized.
module tb_bnn_benchmark #(
    parameter integer FEATURES=19, INPUT_BITS=16, HIDDEN1=64, HIDDEN2=32,
    parameter integer CLASSES=10, LOGIT_BITS=32, LABEL_BITS=4,
    parameter integer TEST_SAMPLES=1107, SAMPLE_LIMIT=8, EXPECTED_LATENCY=100,
    parameter integer H2_PORT=(HIDDEN2>0 ? HIDDEN2 : 1),
    parameter X_FILE="",Y_FILE="",H1_FILE="",H2_FILE="",LOGIT_FILE="",PRED_FILE="",RESULT_FILE=""
)();
    reg i_clk=0, i_rst=1, i_start=0;
    reg [FEATURES*INPUT_BITS-1:0] i_x_flat=0;
    wire w_ready,w_busy,w_done;
    wire [HIDDEN1-1:0] w_h1;
    wire [H2_PORT-1:0] w_h2;
    wire [CLASSES*LOGIT_BITS-1:0] w_logits;
    wire [LABEL_BITS-1:0] w_pred;
    reg [FEATURES*INPUT_BITS-1:0] r_x_mem [0:TEST_SAMPLES-1];
    reg [LABEL_BITS-1:0] r_y_mem [0:TEST_SAMPLES-1];
    reg [HIDDEN1-1:0] r_h1_mem [0:TEST_SAMPLES-1];
    reg [H2_PORT-1:0] r_h2_mem [0:TEST_SAMPLES-1];
    reg [CLASSES*LOGIT_BITS-1:0] r_logits_mem [0:TEST_SAMPLES-1];
    reg [LABEL_BITS-1:0] r_pred_mem [0:TEST_SAMPLES-1];
    integer sample_idx, elapsed, correct, fd;

    always #5 i_clk=~i_clk;

    bnn_configured_top u_dut (
        .i_clk(i_clk),.i_rst(i_rst),.i_start(i_start),.i_x_flat(i_x_flat),
        .o_ready(w_ready),.o_busy(w_busy),.o_done(w_done),
        .o_hidden1(w_h1),.o_hidden2(w_h2),.o_logits(w_logits),.o_prediction(w_pred));

    initial begin
        $readmemh(X_FILE,r_x_mem);
        $readmemh(Y_FILE,r_y_mem);
        $readmemh(H1_FILE,r_h1_mem);
        if(HIDDEN2>0) $readmemh(H2_FILE,r_h2_mem);
        $readmemh(LOGIT_FILE,r_logits_mem);
        $readmemh(PRED_FILE,r_pred_mem);
        correct=0;
        repeat(3) @(negedge i_clk);
        i_rst=0;
        #1;
        if(w_ready!==1'b1 || w_busy!==1'b0 || w_done!==1'b0)
            $fatal(1,"Reset/idle handshake failed");

        // Abort one transaction with synchronous reset before real testing.
        @(negedge i_clk); i_x_flat=r_x_mem[0]; i_start=1;
        @(negedge i_clk); i_start=0; i_rst=1;
        repeat(2) @(negedge i_clk);
        i_rst=0;
        #1;
        if(w_ready!==1'b1 || w_done!==1'b0) $fatal(1,"Reset abort failed");

        for(sample_idx=0;sample_idx<SAMPLE_LIMIT;sample_idx=sample_idx+1) begin
            @(negedge i_clk);
            if(w_ready!==1'b1) $fatal(1,"Not ready at sample %0d",sample_idx);
            i_x_flat=r_x_mem[sample_idx]; i_start=1;
            @(posedge i_clk); #1;
            if(w_busy!==1'b1) $fatal(1,"Start was not accepted at sample %0d",sample_idx);
            @(negedge i_clk);
            i_start=0;
            // Input is deliberately changed after acceptance; core must use its capture.
            i_x_flat=~i_x_flat;
            elapsed=0;
            while(w_done!==1'b1 && elapsed<=EXPECTED_LATENCY+2) begin
                @(posedge i_clk); #1;
                elapsed=elapsed+1;
            end
            if(w_done!==1'b1) $fatal(1,"Timeout sample %0d",sample_idx);
            if(elapsed!=EXPECTED_LATENCY) $fatal(1,"Latency sample %0d got %0d expected %0d",sample_idx,elapsed,EXPECTED_LATENCY);
            if(w_h1!==r_h1_mem[sample_idx]) $fatal(1,"FC1 mismatch sample %0d",sample_idx);
            if(HIDDEN2>0 && w_h2!==r_h2_mem[sample_idx]) $fatal(1,"FC2 mismatch sample %0d",sample_idx);
            if(HIDDEN2==0 && w_h2!==0) $fatal(1,"Single-hidden bypass nonzero");
            if(w_logits!==r_logits_mem[sample_idx]) $fatal(1,"Logit mismatch sample %0d got %h expected %h",sample_idx,w_logits,r_logits_mem[sample_idx]);
            if(w_pred!==r_pred_mem[sample_idx]) $fatal(1,"Prediction mismatch sample %0d",sample_idx);
            if(w_pred===r_y_mem[sample_idx]) correct=correct+1;
            @(posedge i_clk); #1;
            if(w_done!==1'b0 || w_ready!==1'b1) $fatal(1,"Done pulse/ready mismatch");
            if((sample_idx+1)%1000==0 || sample_idx==SAMPLE_LIMIT-1)
                $display("Samples checked=%0d/%0d correct=%0d latency=%0d",sample_idx+1,SAMPLE_LIMIT,correct,elapsed);
        end
        fd=$fopen(RESULT_FILE,"w");
        if(fd==0) $fatal(1,"Unable to open result file %s",RESULT_FILE);
        $fdisplay(fd,"PASS samples=%0d total=%0d correct=%0d latency_cycles=%0d errors=0",SAMPLE_LIMIT,TEST_SAMPLES,correct,EXPECTED_LATENCY);
        $fclose(fd);
        $display("ALL RTL CHECKS PASSED: %0d samples, %0d correct, %0d cycles/inference",SAMPLE_LIMIT,correct,EXPECTED_LATENCY);
        $finish;
    end
endmodule
