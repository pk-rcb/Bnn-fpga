# Run on a fresh out-of-context routed design. Keep original reports intact.
source [file join [file dirname [info script]] common.tcl]
if {[llength $argv]!=3} {error "Usage: DATASET ARCHITECTURE INFERENCE_LATENCY"}
lassign $argv ds ar latency
set cases [select_cases $ds $ar]
if {[llength $cases]!=1} {error "Expected exactly one case"}
lassign [lindex $cases 0] dataset architecture case_dir
set_param general.maxThreads 2
set dest [file join $PROJECT_ROOT power_reports $ds $ar]
file mkdir $dest
save_status [file join $dest power_status.txt] "RUNNING"
if {[catch {
    read_verilog [list [file join $PROJECT_ROOT rtl bnn_tiled_layer.v] [file join $PROJECT_ROOT rtl bnn_benchmark_core.v] [file join $case_dir bnn_configured_top.v]]
    read_xdc [file join $PROJECT_ROOT constraints bnn_clk.xdc]
    synth_design -top bnn_configured_top -part $PART -mode out_of_context
    opt_design
    place_design
    route_design
    report_utilization -file [file join $dest impl_utilization.txt]
    report_timing_summary -file [file join $dest impl_timing.txt]
    report_route_status -file [file join $dest route_status.txt]
    # Standard vectorless assumptions; inputs assumed stable between transactions.
    # One accepted input/transaction (L+2 cycles), one-cycle START pulse, inactive reset.
    set interval [expr {double($latency)+2.0}]
    set_switching_activity -default_static_probability 0.5 -default_toggle_rate 12.5
    set_switching_activity -static_probability 0.0 -toggle_rate 0.0 [get_ports i_rst]
    # Five original runs required a small numerical margin for Vivado's
    # probability/toggle inequality (error 12-4370). Replay the archived
    # successful assumptions; this does not change RTL or placement constraints.
    set margin_cases {digits/128 digits/256 statlog_heart/64-32 titanic/64-32 ucihar/256}
    set start_numerator [expr {"$ds/$ar" in $margin_cases ? 1.01 : 1.0}]
    set_switching_activity -static_probability [expr {$start_numerator/$interval}] -toggle_rate [expr {200.0/$interval}] [get_ports i_start]
    set_switching_activity -static_probability 0.5 -toggle_rate [expr {50.0/$interval}] [get_ports i_x_flat*]
    report_power -file [file join $dest impl_power.txt]
    save_status [file join $dest assumptions.txt] "Vectorless OOC power; clock 100 MHz; interval $interval cycles; reset inactive; start 1 pulse/transaction; start probability numerator $start_numerator; data independent random bits stable between transactions; remaining activity propagated/default SP=0.5 toggle=12.5%; operating conditions are in impl_power.txt. No SAIF, no board measurements."
    save_status [file join $dest power_status.txt] "ESTIMATED"
    close_design
} message]} {
    save_status [file join $dest power_status.txt] "FAILED: $message"
    puts "FAILED: $message"
    catch {close_design}
    exit 1
}
puts "POWER ESTIMATED $ds/$ar"
