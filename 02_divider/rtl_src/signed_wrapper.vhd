library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.divider_pkg.all;

entity signed_wrapper is
    generic(
        wn      : integer := 5;
        wd      : integer := 3;
        frc     : integer := 0;
        blk_g   : integer := 1
    );
    Port (
        clk_i   : in STD_LOGIC;
        rst_i   : in STD_LOGIC;
        ena_i   : in std_logic;
        num_i   : in signed(wn-1 downto 0);
        den_i   : in signed(wd-1 downto 0);
        busy_o  : out std_logic;
        rdy_o   : out std_logic;
        rem_o   : out signed(wd-1 downto 0);
        quot_o  : out signed(wn+frc downto 0);
        err_o   : out std_logic
    );
end signed_wrapper;

architecture Behavioral of signed_wrapper is

    signal num_reg_s        : std_logic_vector(wn-1 downto 0);
    signal den_reg_s        : std_logic_vector(wd-1 downto 0);
    signal rem_s            : std_logic_vector(wd-1 downto 0);
    signal quot_s           : std_logic_vector(wn+frc-1 downto 0);

    signal ena_s            : std_logic;
    signal err_s            : std_logic;
    signal rdy_s            : std_logic;
    signal div_ena_s        : std_logic;
    signal rem_sign_s       : std_logic;
    signal div_sign_s       : std_logic;

    type sgn_div_stat_t is (got_start, wait4_rdy);
    signal sgn_stat_s   : sgn_div_stat_t := got_start;

begin

    fabric_bist:
    if blk_g = 0 generate
    dut : entity work.div_seq_nonrestoring
        generic map (
            wn      => wn,
            wd      => wd,
            frc     => frc
        )
        port map (
        
            clk_i   => clk_i,
            rst_i   => rst_i,
            ena_i   => div_ena_s,
            num_i   => num_reg_s,
            den_i   => den_reg_s,
            busy_o  => busy_o,
            rdy_o   => rdy_s,
            rem_o   => rem_s,
            quot_o  => quot_s,
            err_o   => err_s
        );
    end generate;

    DSP_half_reg_bist:
    if blk_g = 1 generate
    dut : entity work.dsp_nr_step
        generic map (
            wn      => wn,
            wd      => wd,
            frc     => frc
        )
        port map (
        
            clk_i   => clk_i,
            rst_i   => rst_i,
            ena_i   => div_ena_s,
            num_i   => num_reg_s,
            den_i   => den_reg_s,
            busy_o  => busy_o,
            rdy_o   => rdy_s,
            rem_o   => rem_s,
            quot_o  => quot_s,
            err_o   => err_s
        );
    end generate;

    DSP_full_reg_bist:
    if blk_g = 2 generate
    dut : entity work.dsp_nr_step_l2
        generic map (
            wn      => wn,
            wd      => wd,
            frc     => frc
        )
        port map (
        
            clk_i   => clk_i,
            rst_i   => rst_i,
            ena_i   => div_ena_s,
            num_i   => num_reg_s,
            den_i   => den_reg_s,
            busy_o  => busy_o,
            rdy_o   => rdy_s,
            rem_o   => rem_s,
            quot_o  => quot_s,
            err_o   => err_s
        );
    end generate;

    sign_store_p: process(clk_i)
        variable q_v : signed(wn+frc downto 0);
        variable r_v : signed(wd-1 downto 0);
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                div_ena_s   <= '0';
                num_reg_s   <= (others => '0');
                den_reg_s   <= (others => '0');
                rem_sign_s  <= '0';
                div_sign_s  <= '0';
                ena_s       <= '0';
                sgn_stat_s  <= got_start;
                rem_o       <= (others => '0');
                quot_o      <= (others => '0');
                rdy_o       <= '0';
                err_o       <= '0';
            else
                div_ena_s   <= '0';
                rdy_o       <= '0';
                case sgn_stat_s is
                    when got_start  =>
                        if ena_i = '1' and ena_s = '0' then
                            num_reg_s   <= magnitude(num_i);
                            den_reg_s   <= magnitude(den_i);
                            div_sign_s  <= num_i(num_i'length-1) xor den_i(den_i'length-1);
                            rem_sign_s  <= num_i(num_i'length-1);
                            div_ena_s   <= '1';
                            sgn_stat_s  <= wait4_rdy;
                        end if;
                    when wait4_rdy  =>
                        if rdy_s = '1' then
                            q_v := signed('0' & unsigned(quot_s));
                            r_v := signed(rem_s);
                            if div_sign_s = '1' then
                                q_v := -q_v;
                            end if;
                            if rem_sign_s = '1' then
                                r_v := -r_v;
                            end if;
                            quot_o      <= q_v;
                            rem_o       <= r_v;
                            err_o       <= err_s;
                            sgn_stat_s  <= got_start;
                            rdy_o       <= '1';
                        end if;
                    when others     =>
                        null;
                end case;
                ena_s   <= ena_i;
            end if;
        end if;
    end process;

end Behavioral;
