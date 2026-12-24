# Usage: vivado -mode batch -source scripts/run_simulation.tcl -tclargs gas 64-32
source [file join [file dirname [info script]] common.tcl]
if {[llength $argv] != 2} {error "Usage: -tclargs DATASET ARCHITECTURE (or all)"}
lassign $argv dataset_selector architecture_selector
set cases [select_cases $dataset_selector $architecture_selector]

proc run_simulation {dataset architecture case_dir} {
    global PROJECT_ROOT PART
    source [file join $case_dir case_config.tcl]
    set report_dir [file join $PROJECT_ROOT reports $dataset $architecture]
    file mkdir $report_dir
    file delete -force $SIM_RESULT_FILE
    set build_dir [file join $PROJECT_ROOT build sim $dataset $architecture]
    file mkdir $build_dir
    puts "===== SIMULATION $dataset / $architecture ====="
    create_project -force bnn_sim $build_dir -part $PART
    add_files -norecurse [list [file join $PROJECT_ROOT rtl bnn_tiled_layer.v] \
        [file join $PROJECT_ROOT rtl bnn_benchmark_core.v] [file join $case_dir bnn_configured_top.v]]
    set_property top bnn_configured_top [current_fileset]
    add_files -fileset sim_1 -norecurse [list [file join $PROJECT_ROOT tb tb_bnn_benchmark.sv] \
        [file join $case_dir tb_bnn_configured_top.sv]]
    set_property top tb_bnn_configured_top [get_filesets sim_1]
    set_property xsim.simulate.runtime 0ns [get_filesets sim_1]
    update_compile_order -fileset sources_1
    update_compile_order -fileset sim_1
    launch_simulation -simset sim_1 -mode behavioral
    # A completed testbench creates the marker only after all checks pass.
    set run_failed [catch {run all} run_message]
    catch {close_sim}
    catch {close_project}
    if {![file exists $SIM_RESULT_FILE]} {
        error "Simulation did not produce PASS result. XSim message: $run_message"
    }
    set f [open $SIM_RESULT_FILE r]
    set result [string trim [read $f]]
    close $f
    if {![string match "PASS *errors=0" $result]} {
        error "Unexpected simulation result: $result"
    }
    puts "$dataset/$architecture: $result"
}

set failures 0
foreach case_info $cases {
    lassign $case_info dataset architecture case_dir
    set status_file [file join $PROJECT_ROOT reports $dataset $architecture sim_status.txt]
    file mkdir [file dirname $status_file]
    if {[catch {run_simulation $dataset $architecture $case_dir} message]} {
        incr failures
        puts "FAILED $dataset/$architecture: $message"
        save_status $status_file "FAILED: $message"
        catch {close_sim}
        catch {close_project}
    } else {
        save_status $status_file "PASS (see rtl_full or rtl_smoke marker for sample count)"
    }
}
puts "Simulation cases: [llength $cases], failures: $failures"
if {$failures>0} {exit 1}
