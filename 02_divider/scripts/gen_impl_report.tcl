# ==============================================================================
# gen_impl_reports.tcl
# Generates utilization, timing, design analysis, fanout, and clock reports
# prefixed with an implementation label.
#
# Usage (Batch mode):
#   vivado -mode batch -source scripts/gen_impl_reports.tcl -tclargs dsp_1cyc
#
# Usage (Tcl Console after opening routed/implemented design):
#   set argv [list "dsp_1cyc"]; set argc 1; source scripts/gen_impl_reports.tcl
# ==============================================================================

set impl_prefix "impl"
set out_dir     "."
set dut_pattern "*dut/*"

# Parse optional positional/flag arguments from $argv
set i 0
while {$i < $argc} {
    set arg [lindex $argv $i]
    if {$arg eq "-out_dir" && ($i + 1) < $argc} {
        incr i
        set out_dir [lindex $argv $i]
    } elseif {$arg eq "-dut" && ($i + 1) < $argc} {
        incr i
        set dut_pattern [lindex $argv $i]
    } elseif {![string match "-*" $arg]} {
        set impl_prefix $arg
    }
    incr i
}

file mkdir $out_dir
set base [file join $out_dir "${impl_prefix}"]

puts "\[INFO\] Generating reports with prefix '${impl_prefix}' in '${out_dir}'..."

report_utilization -hierarchical \
    -file "${base}_util_h.rpt"

report_timing -max_paths 10 -nworst 1 -sort_by slack \
    -file "${base}_worst.rpt"

report_design_analysis -timing -max_paths 10 \
    -file "${base}_design_analysis.rpt"

report_high_fanout_nets -timing \
    -file "${base}_fanout.rpt"

report_clock_utilization \
    -file "${base}_clocks.rpt"

set dut_cells [get_cells -quiet -hierarchical -filter "NAME =~ ${dut_pattern}"]
if {[llength $dut_cells] > 0} {
    report_timing -max_paths 20 -through $dut_cells \
        -file "${base}_dut_paths.rpt"
} else {
    puts "\[WARN\] No cells matched pattern '${dut_pattern}'; skipping ${base}_dut_paths.rpt."
}

puts "\[OK\] Completed reports for '${impl_prefix}'."