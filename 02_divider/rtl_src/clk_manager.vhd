library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
Library UNISIM;
use UNISIM.vcomponents.all;

entity clk_manager is
    Port (
        clk_i       : in std_logic;
        rst_i       : in std_logic;

        dcm_lck_o   : out std_logic;
        sys_clk_o   : out std_logic;
        dsp_clk_o   : out std_logic
    );
end clk_manager;

architecture rtl of clk_manager is

    signal fdb_inp_s    : std_logic;
    signal fdb_out_s    : std_logic;

begin
    MMCME2_BASE_inst : MMCME2_BASE
    generic map (
        BANDWIDTH           => "OPTIMIZED",     -- Jitter programming (OPTIMIZED, HIGH, LOW)
        CLKFBOUT_MULT_F     => 20.0,            -- Multiply value for all CLKOUT (2.000-64.000).
        CLKIN1_PERIOD       => 20.0,            -- Input clock period in ns to ps resolution (i.e. 33.333 is 30 MHz).
        -- CLKOUT0_DIVIDE - CLKOUT6_DIVIDE: Divide amount for each CLKOUT (1-128)
        CLKOUT0_DIVIDE_F    => 2.5,             -- Divide amount for CLKOUT0 (1.000-128.000).
        CLKOUT1_DIVIDE      => 20
    )
    port map (
        -- Clock Outputs: 1-bit (each) output: User configurable clock outputs
        CLKOUT0             => dsp_clk_o,       -- 1-bit output: CLKOUT0
        CLKOUT0B            => open,
        CLKOUT1             => sys_clk_o,       -- 1-bit output: CLKOUT1
        CLKOUT1B            => open,
        -- Feedback Clocks: 1-bit (each) output: Clock feedback ports
        CLKFBOUT            => fdb_out_s,       -- 1-bit output: Feedback clock
        CLKFBOUTB           => open,
        -- Status Ports: 1-bit (each) output: MMCM status ports
        LOCKED              => dcm_lck_o,       -- 1-bit output: LOCK
        -- Clock Inputs: 1-bit (each) input: Clock input
        CLKIN1              => clk_i,           -- 1-bit input: Clock
        -- Control Ports: 1-bit (each) input: MMCM control ports
        PWRDWN              => '0',             -- 1-bit input: Power-down
        RST                 => rst_i,           -- 1-bit input: Reset
        -- Feedback Clocks: 1-bit (each) input: Clock feedback ports
        CLKFBIN             => fdb_inp_s        -- 1-bit input: Feedback clock
    );

    BUFG_inst : BUFG
    port map (
        O => fdb_inp_s,
        I => fdb_out_s
    );

end architecture;