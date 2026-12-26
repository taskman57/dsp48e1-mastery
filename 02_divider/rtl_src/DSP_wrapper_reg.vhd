----------------------------------------------------------------------
-- DSP_wrapper_l2.vhd
-- DSP48E1 wrapper for the two-clock-per-iteration non-restoring divider.
-- Differences from DSP_wrapper:
--   * CREG = 1 and CARRYINREG = 1: C and CARRYIN are registered inside
--     the slice, so the path from P through the sign multiplexer ends at
--     a register pin of the slice, not at the ALU
--   * two clock enables: cec_i for the C and CARRYIN registers (select
--     clock) and cep_i for the P register (compute clock)
--   * the only reset is rst_i, there is no start-of-division reset
--   * no rdy_o: the state machine knows when P is valid
----------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
library UNISIM;
use UNISIM.VComponents.all;
use work.divider_pkg.all;

entity DSP_wrapper_l2 is
    Port (
        clk_i       : in std_logic;
        rst_i       : in std_logic;
        cec_i       : in std_logic;                         -- enable of the C and CARRYIN registers
        cep_i       : in std_logic;                         -- enable of the P register
        dsp_mod_i   : in std_logic_vector(6 downto 0);      -- OPMODE
        alu_mod_i   : in std_logic_vector(3 downto 0);      -- ALUMODE
        cin_i       : in std_logic;                         -- CARRYIN (the next dividend bit)
        c_i         : in std_logic_vector(DSP_CINP_LEN_C-1 downto 0);
        pout_o      : out std_logic_vector(DSP_POUT_LEN_C-1 downto 0)
    );
end DSP_wrapper_l2;

architecture RTL of DSP_wrapper_l2 is
begin

    DSP48E1_inst : DSP48E1
        generic map (
            A_INPUT => "DIRECT", B_INPUT => "DIRECT", USE_DPORT => FALSE,
            USE_MULT => "NONE", USE_SIMD => "ONE48",
            AUTORESET_PATDET => "NO_RESET", MASK => X"3fffffffffff", PATTERN => X"000000000000",
            SEL_MASK => "MASK", SEL_PATTERN => "PATTERN", USE_PATTERN_DETECT => "NO_PATDET",
            ACASCREG => 0, ADREG => 0, ALUMODEREG => 0, AREG => 0, BCASCREG => 0, BREG => 0,
            CARRYINREG => 1,                     -- registered carry-in
            CARRYINSELREG => 0,
            CREG => 1,                           -- registered C
            DREG => 0, INMODEREG => 0, MREG => 0,
            OPMODEREG => 0,                      -- OPMODE comes straight from a flip-flop of the state machine
            PREG => 1
        )
        port map (
            ACOUT => open, BCOUT => open, CARRYCASCOUT => open, MULTSIGNOUT => open, PCOUT => open,
            OVERFLOW => open, PATTERNBDETECT => open, PATTERNDETECT => open, UNDERFLOW => open,
            CARRYOUT => open, P => pout_o,
            ACIN => (others => '0'), BCIN => (others => '0'), CARRYCASCIN => '0',
            MULTSIGNIN => '0', PCIN => (others => '0'),
            ALUMODE => alu_mod_i, CARRYINSEL => "000", CLK => clk_i, INMODE => "00000",
            OPMODE => dsp_mod_i,
            A => (others => '0'), B => (others => '0'), C => c_i, CARRYIN => cin_i, D => (others => '0'),
            CEA1 => '0', CEA2 => '0', CEAD => '0', CEALUMODE => '0', CEB1 => '0', CEB2 => '0',
            CEC => cec_i, CECARRYIN => cec_i, CECTRL => '0', CED => '0', CEINMODE => '0', CEM => '0',
            CEP => cep_i,
            RSTA => rst_i, RSTALLCARRYIN => rst_i, RSTALUMODE => rst_i, RSTB => rst_i, RSTC => rst_i,
            RSTCTRL => rst_i, RSTD => rst_i, RSTINMODE => rst_i, RSTM => rst_i, RSTP => rst_i
        );

end RTL;
