# Common 100 MHz internal clock target for out-of-context core benchmarking.
# No external pin assignments: the benchmark is not a board bitstream.
create_clock -name bnn_clk -period 10.000 [get_ports i_clk]
