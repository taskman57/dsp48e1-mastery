library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

    ----------------------------------------------
    --                                          --
    --      For LFSR 64, polynomials are:       --
    --      60, 61, 63, 64                      --
    --                                          --
    ----------------------------------------------

entity prng64 is
    generic(
        FIRST_SEED  : std_logic_vector(63 downto 0):= x"7F0055116EBCA912"   -- typical example
    );
    Port (
        clk_i       : in std_logic;
        rst_i       : in std_logic;
        ena_i       : in std_logic;
        seed_ena_i  : in std_logic;
        seed_i      : in std_logic_vector(63 downto 0);
        valid_o     : out std_logic;
        prng_o      : out std_logic_vector(63 downto 0)
    );
end prng64;

architecture rtl of prng64 is

    type prng_stat  is (idle, load, prog, ready);
    signal prn_gen_s    : prng_stat := load;

    signal got_new_s    : std_logic := '0';
    signal ena_s        : std_logic := '0';
    signal seed_ena_s   : std_logic := '0';
    signal poly_xnor_s  : std_logic := '0';
    signal poly_s       : std_logic_vector(63 downto 0) := FIRST_SEED;
    signal new_seed_s   : std_logic_vector(63 downto 0) := FIRST_SEED;
    signal sfr_ctr_s    : integer range 0 to 64-1 := 0;

begin

    poly_xnor_s         <= poly_s(59) xnor poly_s(60) xnor poly_s(62) xnor poly_s(63);

    luck_up_check:
    assert unsigned(not FIRST_SEED) /= 0
    report " The Seed is lock-up itself." & LF & 
        " PRNG generates all one sequence."
    severity error;
    

    process(clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
            
                valid_o     <= '0';
                poly_s      <= FIRST_SEED;
                new_seed_s  <= FIRST_SEED;
                prn_gen_s   <= idle;
                sfr_ctr_s   <= 0;
                seed_ena_s  <= '0';
                ena_s       <= '0';
                got_new_s   <= '0';
                prng_o      <= (others => '0');

            else
                case prn_gen_s is
                    when idle       =>
                        if ena_i = '1' and ena_s = '0' then
                            prn_gen_s       <= load;
                            valid_o         <= '0';
                        end if;
                    when load       =>
                        if got_new_s = '1'  then
                            if unsigned(not new_seed_s) = 0 then    -- luck-up state for prng64 with XNOR feedback
                                poly_s          <= FIRST_SEED;
                                report " New seed was luck-up case, default seed was replaced instead."
                                severity warning;
                            else
                                poly_s          <= new_seed_s;
                            end if;
                            got_new_s       <= '0';
                        end if;
                        prn_gen_s           <= prog;
                    when prog       =>
                        poly_s              <= poly_s(poly_s'left-1 downto 0) & poly_xnor_s;
                        if sfr_ctr_s    < 63 then
                            sfr_ctr_s       <= sfr_ctr_s + 1;
                        else
                            sfr_ctr_s       <= 0;
                            prn_gen_s       <= ready;
                        end if;
                    when ready      =>
                        prng_o              <= poly_s;
                        valid_o             <= '1';
                        prn_gen_s           <= idle;
                    when others =>
                        null;
                end case;

                if seed_ena_i = '1' and seed_ena_s = '0' then
                    new_seed_s              <= seed_i;
                    got_new_s               <= '1';
                end if;

                ena_s                       <= ena_i;
                seed_ena_s                  <= seed_ena_i;
            end if;
        end if;
    end process;

end rtl;
