create_clock -period 20.000 [get_ports clk_i]
set_clock_groups -asynchronous -group [get_clocks sys_clk_s] -group [get_clocks dsp_clk_s]


set_property PACKAGE_PIN U18 [get_ports clk_i]
set_property IOSTANDARD LVCMOS18 [get_ports clk_i]
set_property PACKAGE_PIN U20 [get_ports rst_i]
set_property IOSTANDARD LVCMOS18 [get_ports rst_i]
set_property IOSTANDARD LVCMOS18 [get_ports dcm_lck_o]
set_property PACKAGE_PIN Y19 [get_ports dcm_lck_o]
set_property IOSTANDARD LVCMOS18 [get_ports bist_ena_i]
set_property IOSTANDARD LVCMOS18 [get_ports bist_done_o]
set_property PACKAGE_PIN Y17 [get_ports bist_done_o]
set_property PACKAGE_PIN Y18 [get_ports bist_ena_i]

set_property IOSTANDARD LVCMOS18 [get_ports bist_pass_o]
set_property PACKAGE_PIN V13 [get_ports bist_pass_o]
