# Shared Tcl utilities for the generated BNN configuration directories.
set PROJECT_ROOT [file normalize [file join [file dirname [info script]] ..]]
set PART xczu7ev-ffvc1156-2-e

proc select_cases {dataset_selector architecture_selector} {
    global PROJECT_ROOT
    set cases {}
    foreach dataset_dir [lsort [glob -nocomplain -types d [file join $PROJECT_ROOT generated *]]] {
        set dataset [file tail $dataset_dir]
        if {$dataset_selector ne "all" && $dataset ne $dataset_selector} {continue}
        foreach case_dir [lsort [glob -nocomplain -types d [file join $dataset_dir *]]] {
            set architecture [file tail $case_dir]
            if {$architecture_selector ne "all" && $architecture ne $architecture_selector} {continue}
            if {[file exists [file join $case_dir bnn_configured_top.v]]} {
                lappend cases [list $dataset $architecture $case_dir]
            }
        }
    }
    if {[llength $cases]==0} {
        error "No generated cases matched. Run scripts/generate_cases.py first."
    }
    return $cases
}

proc save_status {status_file message} {
    set stream [open $status_file w]
    puts $stream $message
    close $stream
}
