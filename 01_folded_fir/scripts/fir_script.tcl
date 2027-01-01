# ==============================================================================
# Vivado Build Script (Project Mode): project, synthesis, implementation, bitstream
# Script Location: 01_folded_fir/scripts/fir_script.tcl
#
# Usage:
#   vivado -mode batch -source fir_script.tcl                      (full build)
#   vivado -mode batch -source fir_script.tcl -tclargs proj_only   (project only)
# ==============================================================================

# Determine paths relative to the scripts/ folder
set script_dir [file dirname [file normalize [info script]]]
set module_dir [file normalize "$script_dir/.."]

# Project Configuration
set proj_name        "folded_fir_proj"
set target_part      "xc7z010clg400-1"
set top_design_name  "range_detector"
set top_tb_name      "tb_range_detector"
set proj_dir         "$module_dir/project"
set report_dir       "$proj_dir/reports"

# Build mode: "full" (default) runs synthesis and implementation, "proj_only" stops after project creation
set build_mode "full"
if {[info exists argv] && [lsearch -exact $argv "proj_only"] >= 0} {
    set build_mode "proj_only"
}

# Parallel jobs for launch_runs
set num_jobs 4
if {[info exists ::env(NUMBER_OF_PROCESSORS)]} {
    set num_jobs $::env(NUMBER_OF_PROCESSORS)
}

# 1. Create Vivado Project
create_project $proj_name $proj_dir -part $target_part -force

# 2. Configure Language Properties
set_property target_language VHDL [current_project]
set_property simulator_language VHDL [current_project]

# 3. Import IP Cores (.xci)
if {[file exists "$module_dir/ipcores"]} {
    set ip_files [glob -nocomplain -directory "$module_dir/ipcores" -type f "*/*.xci"]
    if {[llength $ip_files] > 0} {
        puts "--> Adding IP cores: $ip_files"
        read_ip $ip_files
        generate_target all [get_files $ip_files]
    }
}

# 4. Import Design Sources (HDL)
if {[file exists "$module_dir/hdl"]} {
    puts "--> Adding HDL sources from $module_dir/hdl..."
    add_files -fileset sources_1 "$module_dir/hdl"
    set hdl_files [get_files -of_objects [get_filesets sources_1] -filter {FILE_TYPE == VHDL}]
    if {[llength $hdl_files] > 0} {
        set_property file_type {VHDL} $hdl_files
    }
}

# 5. Import Simulation Sources
if {[file exists "$module_dir/sim"]} {
    puts "--> Adding simulation sources and golden reference packages from $module_dir/sim..."
    add_files -fileset sim_1 "$module_dir/sim"
    set sim_files [get_files -of_objects [get_filesets sim_1] -filter {FILE_TYPE == VHDL}]
    if {[llength $sim_files] > 0} {
        set_property file_type {VHDL} $sim_files
    }
}

# 6. Import Constraint Files (.xdc)
if {[file exists "$module_dir/constraints"]} {
    puts "--> Adding constraints from $module_dir/constraints..."
    add_files -fileset constrs_1 "$module_dir/constraints"
}

# 7. Update Compile Order and Set Top Modules
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

if {[get_filesets sources_1] ne ""} {
    set_property top $top_design_name [get_filesets sources_1]
    update_compile_order -fileset sources_1
}

if {[get_filesets sim_1] ne ""} {
    set_property top $top_tb_name [get_filesets sim_1]
    update_compile_order -fileset sim_1
}

puts "=========================================================================="
puts " Project '$proj_name' created successfully at:"
puts " $proj_dir"
puts " Top Level Entity: $top_design_name"
puts " Simulation Top:   $top_tb_name"
puts "=========================================================================="

if {$build_mode eq "proj_only"} {
    puts "--> Build mode 'proj_only': skipping synthesis and implementation."
    return
}

# 8. Synthesis (Vivado Synthesis Defaults)
puts "--> Running synthesis (jobs: $num_jobs)..."
reset_run synth_1
launch_runs synth_1 -jobs $num_jobs
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {
    error "Synthesis failed. See $proj_dir/$proj_name.runs/synth_1/runme.log"
}

# 9. Implementation and Bitstream (Vivado Implementation Defaults)
puts "--> Running implementation and bitstream generation (jobs: $num_jobs)..."
launch_runs impl_1 -to_step write_bitstream -jobs $num_jobs
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
    error "Implementation failed. See $proj_dir/$proj_name.runs/impl_1/runme.log"
}

# 10. Reports and Timing Check
file mkdir $report_dir
open_run impl_1
report_timing_summary -max_paths 10 -file "$report_dir/${top_design_name}_timing_summary.rpt"
report_utilization -file "$report_dir/${top_design_name}_utilization.rpt"

set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
set whs [get_property SLACK [get_timing_paths -delay_type min -max_paths 1]]
set bit_file [glob -nocomplain "$proj_dir/$proj_name.runs/impl_1/*.bit"]

puts "=========================================================================="
puts " Build finished for $target_part"
puts " WNS: $wns ns   WHS: $whs ns"
puts " Bitstream: $bit_file"
puts " Reports:   $report_dir"
puts "=========================================================================="

if {$wns < 0 || $whs < 0} {
    error "Timing constraints are not met (WNS = $wns ns, WHS = $whs ns)."
}