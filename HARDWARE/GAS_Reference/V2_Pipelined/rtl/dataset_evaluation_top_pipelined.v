`timescale 1ns / 1ps

// Complete autonomous GAS test-set evaluation core (layer-wise pipelined).
// A one-clock i_start pulse begins a full 1107-sample dataset run.
// The dataset and trained parameters are supplied by eight ROM IPs.
// Counts and done remain valid until reset or the next start request.
module dataset_evaluation_top_pipelined (
    input  wire        i_clk,
    input  wire        i_rst,
    input  wire        i_start,

    output wire        o_params_ready,
    output wire        o_busy,
    output wire        o_done,
    output wire [10:0] o_processed_count,
    output wire [10:0] o_correct_count,
    output wire [10:0] o_incorrect_count,

    // One-cycle result record for simulation or on-chip debug.
    output wire        o_result_valid,
    output wire [10:0] o_result_index,
    output wire [3:0]  o_result_prediction,
    output wire [3:0]  o_result_label
);

    // Shared dataset address and synchronous ROM read data.
    wire [10:0]  w_rom_addr;
    wire [303:0] w_x_data;
    wire [3:0]   w_y_data;

    // Handshake and data between dataset controller and BNN core.
    wire [303:0] w_bnn_x_flat;
    wire         w_bnn_start;
    wire         w_bnn_ready;
    wire         w_bnn_busy;
    wire         w_bnn_done;
    wire [3:0]   w_predicted_class;

    x_test_rom u_x_test_rom (
        .clka(i_clk),
        .addra(w_rom_addr),
        .douta(w_x_data)
    );

    y_test_rom u_y_test_rom (
        .clka(i_clk),
        .addra(w_rom_addr),
        .douta(w_y_data)
    );

    dataset_controller u_dataset_controller (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_start(i_start),
        .o_rom_addr(w_rom_addr),
        .i_x_data(w_x_data),
        .i_y_data(w_y_data),
        .i_bnn_ready(w_bnn_ready),
        .i_bnn_done(w_bnn_done),
        .i_predicted_class(w_predicted_class),
        .o_bnn_start(w_bnn_start),
        .o_bnn_x_flat(w_bnn_x_flat),
        .o_busy(o_busy),
        .o_done(o_done),
        .o_processed_count(o_processed_count),
        .o_correct_count(o_correct_count),
        .o_incorrect_count(o_incorrect_count),
        .o_result_valid(o_result_valid),
        .o_result_index(o_result_index),
        .o_result_prediction(o_result_prediction),
        .o_result_label(o_result_label)
    );

    bnn_top_pipelined u_bnn_top (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_start(w_bnn_start),
        .i_x_flat(w_bnn_x_flat),
        .o_params_ready(o_params_ready),
        .o_ready(w_bnn_ready),
        .o_busy(w_bnn_busy),
        .o_done(w_bnn_done),
        .o_predicted_class(w_predicted_class)
    );

endmodule
