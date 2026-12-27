library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_bist is
end tb_bist;

architecture sim of tb_bist is

    ----    input
    signal clk_i        : std_logic := '0';
    signal rst_i        : std_logic := '1';
    signal bist_ena_i   : std_logic := '0';

    ----    output
    signal bist_done_o  :  std_logic := '0';
    signal dcm_lck_o    :  std_logic;
    signal bist_pass_o  :  std_logic;

    ----    constants
    constant clk_per_c  : time := 20 ns;
    signal clk_stp_s    : boolean := true;

begin

    dut: entity work.bist
        port map(
            clk_i      => clk_i,
            rst_i      => rst_i,
            bist_ena_i => bist_ena_i,
            dcm_lck_o  => dcm_lck_o,
            bist_pass_o=> bist_pass_o,
            bist_done_o=> bist_done_o
        );

    clk_process : process
    begin
        while clk_stp_s loop
            clk_i <= '0';
            wait for clk_per_c / 2;
            clk_i <= '1';
            wait for clk_per_c / 2;
        end loop;
        clk_i <= '0';
        report " End of simulation time."
        severity warning;
        wait;
    end process;
    clk_stp_s   <= false when (bist_done_o /= '0')
                    else true;

    rst_i   <= '0' after 4*clk_per_c;

    process(clk_i)
        variable ctr_v  : integer range 0 to 8-1 := 0;
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' or dcm_lck_o = '0' then
                bist_ena_i  <= '0';
                ctr_v       := 0;
            else
                bist_ena_i  <= '0' after 1 ns;          -- compensate MMCM and clock path delay for PAR timing simulation
                if ctr_v < 6 then
                    ctr_v       := ctr_v + 1;
                elsif ctr_v = 6 then
                    ctr_v       := ctr_v + 1;
                    bist_ena_i  <= '1' after 1 ns;      -- compensate MMCM and clock path delay for PAR timing simulation
                end if;
            end if;
        end if;
    end process;

end sim;
