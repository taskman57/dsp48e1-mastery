library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_prng64 is
end tb_prng64;

architecture sim of tb_prng64 is

    ----    input
    signal clk_i        : std_logic := '0';
    signal rst_i        : std_logic := '1';
    signal seed_ena_i   : std_logic := '0';
    signal seed_i       : std_logic_vector(63 downto 0):=x"E9001155882233A7";
    signal ena_i        : std_logic := '0';

    ----    output
    signal valid_o      :  std_logic;
    signal prng_o       :  std_logic_vector(63 downto 0);

    ----    constants and simulation signals
    constant clk_per_c  : time := 20 ns;

    signal ctr_s  : integer range 0 to 8-1 := 0;
    signal stat_s : integer range 0 to 4-1 := 0;
    signal new_seed_s   : boolean := false;
    type prng_chk_t  is array(0 to 4) of std_logic_vector(63 downto 0);
    signal def_prng_s   : prng_chk_t:= (
        x"76F8F951D215DD7D",
        x"BCBEAB9E3832A44F",
        x"1423E64FF51775A7",
        x"20BA83AF190A965D",
        x"904C5C878C1D922C"
    );
    signal new_prng_s   : prng_chk_t:= (
        x"1CFE53F5A4AB0C5F",
        x"F2EAAB167DEA4C1F",
        x"513FEB1148378AD1",
        x"96BE2B52E5639B18",
        x"9A2E6DB1AD7E3B9B"
    );

begin

    dut: entity work.prng64
        port map(
            clk_i      => clk_i,
            rst_i      => rst_i,
            seed_ena_i => seed_ena_i,
            seed_i     => seed_i,
            ena_i      => ena_i,
            valid_o    => valid_o,
            prng_o     => prng_o
        );


    clk_process : process
    begin
        while true loop
            clk_i <= '0';
            wait for clk_per_c / 2;
            clk_i <= '1';
            wait for clk_per_c / 2;
        end loop;
        wait;
    end process;

    rst_i   <= '0' after 4*clk_per_c;

    process(clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                ena_i       <= '0';
                seed_ena_i  <= '0';
                ctr_s       <= 0;
                stat_s      <= 0;
                new_seed_s  <= false;
            else
                case stat_s is
                    when 0 =>
                        if ctr_s = 5 then
                            ctr_s       <= 0;
                            seed_ena_i  <= '1';
                            new_seed_s  <= true;
                        end if;
                        stat_s          <= 1;
                    when 1 =>
                        seed_ena_i      <= '0';
                        ena_i           <= '1';
                        if valid_o = '0' then
                            stat_s          <= 2;
                        end if;
                    when 2 =>
                        ena_i           <= '0';
                        if valid_o = '1' then
                            if new_seed_s then
                                assert prng_o = new_prng_s(ctr_s)
                                report " FAILED " & integer'image(ctr_s) & ": module and reference unequal, new seed!" 
                                severity error;
                                if ctr_s < 4 then
                                    ctr_s       <= ctr_s + 1;
                                    stat_s      <= 0;
                                else
                                    stat_s      <= 3;
                                    report " Finished simulation."
                                    severity warning;
                                end if;
                            else
                                assert prng_o = def_prng_s(ctr_s)
                                report " FAILED " & integer'image(ctr_s) & ": module and reference unequal, default seed!" 
                                severity error;
                                ctr_s       <= ctr_s + 1;
                                stat_s      <= 0;
                            end if;
                        end if;
                    when others =>
                        null;
                end case;
            end if;
        end if;
    end process;

end sim;
