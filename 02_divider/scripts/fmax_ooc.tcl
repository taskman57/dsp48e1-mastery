# Usage: vivado -mode batch -source fmax_ooc.tcl
set top      dsp_nr_step
#set top      dsp_nr_step_l2
set part     xc7z010clg400-1
set period   4.0;                       # ns (250 MHz target)
set clk_port clk_i
set outdir   ./ooc_out
file mkdir $outdir

# Read dependencies in compilation order
read_vhdl [glob ../rtl_src/divider_pkg.vhd]
read_vhdl [glob ../rtl_src/DSP_wrapper.vhd]
read_vhdl [glob ../rtl_src/dsp_nr_step.vhd]

# read_vhdl ../rtl_src/divider_pkg.vhd
# read_vhdl ../rtl_src/DSP_wrapper_reg.vhd
# read_vhdl ../rtl_src/dsp_nr_step_reg.vhd

# 2) OOC synthesis (set generics here if needed: -generic {DATA_W=16})
synth_design -top $top -part $part -mode out_of_context

# 3) Clock constraint & global buffer hint
create_clock -name clk -period $period [get_ports $clk_port]
set_property HD.CLK_SRC BUFGCTRL_X0Y1 [get_ports $clk_port]

# 4) Implementation
opt_design
place_design    -directive Explore
phys_opt_design -directive AggressiveExplore
route_design    -directive Explore
phys_opt_design

# 5) Safe WNS retrieval (handles empty path lists and positive slack)
set paths [get_timing_paths -max_paths 1 -nworst 1 -setup]
set wns ""
if {[llength $paths] > 0} {
    set wns [get_property SLACK [lindex $paths 0]]
}
if {$wns eq "" || $wns eq "NA"} {
    set rpt_str [report_timing_summary -no_header -no_detailed_paths -return_string]
    if {[regexp {WNS\(ns\)\s*:\s*([+-]?[0-9]+(?:\.[0-9]+)?)} $rpt_str -> parsed_wns]} {
        set wns $parsed_wns
    }
}

if {$wns eq "" || $wns eq "NA"} {
    set fmax [expr {1000.0 / $period}]
    puts [format "Target %.3f ns | WNS N/A | Fallback Fmax ~ %.1f MHz" $period $fmax]
} else {
    set eff_period [expr {$period - $wns}]
    if {$eff_period <= 0.0} { set eff_period 0.001 }
    set fmax [expr {1000.0 / $eff_period}]
    set mode_note [expr {$wns >= 0.0 ? "lower-bound, WNS >= 0" : "slack-implied, WNS < 0"}]
    puts [format "Target %.3f ns | WNS %+.3f ns | Fmax ~ %.1f MHz (%s)" $period $wns $fmax $mode_note]
}

report_timing_summary -max_paths 20 -file $outdir/timing_summary.rpt
report_timing -from [all_registers] -to [all_registers] -max_paths 20 -file $outdir/reg2reg.rpt
report_design_analysis -logic_level_distribution -file $outdir/logic_levels.rpt
report_pulse_width -file $outdir/pulse_width.rpt
report_utilization -file $outdir/util.rpt
write_checkpoint -force $outdir/${top}_routed.dcp