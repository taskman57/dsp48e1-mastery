library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.divider_pkg.all;

entity dsp_nr_step is
    generic(
        wn          : integer := 5;
        wd          : integer := 3;
        frc         : integer := 3
    );
    Port (
        clk_i       : in std_logic;
        rst_i       : in std_logic;
        ena_i       : in std_logic;
        num_i       : in std_logic_vector(wn-1 downto 0);
        den_i       : in std_logic_vector(wd-1 downto 0);
        busy_o      : out std_logic;
        rdy_o       : out std_logic;
        rem_o       : out std_logic_vector(wd-1 downto 0);
        quot_o      : out std_logic_vector(wn+frc-1 downto 0);
        err_o       : out std_logic
    );
end dsp_nr_step;

architecture Behavioral of dsp_nr_step is

    signal num_s        : std_logic_vector(wn-1 downto 0):=(others => '0');
    signal quot_s       : std_logic_vector(wn+frc-1 downto 0):=(others => '0');
    signal pos_den_s    : signed(DSP_CINP_LEN_C-1 downto 0):=(others => '0');
    signal neg_den_s    : signed(DSP_CINP_LEN_C-1 downto 0):=(others => '0');
    signal add_sub_s    : signed(DSP_CINP_LEN_C-1 downto 0):=(others => '0');

    signal rem_s        : signed(DSP_POUT_LEN_C-1 downto 0):=(others => '0');
    signal pout_s       : std_logic_vector(DSP_POUT_LEN_C-1 downto 0):=(others => '0');

    signal dsp_mod_s    : std_logic_vector(6 downto 0) := dsp_mode_c;
    signal alu_mod_s    : std_logic_vector(3 downto 0) := (others => '0');

    signal stat_s       : integer range 0 to 3 := 0;
    signal div_ctr_s    : integer range 0 to (wn+frc) := 0;

    signal num_msb_s    : std_logic:= '0';
    signal ena_s        : std_logic:= '0';
    signal clk_ena_s    : std_logic:= '0';
    signal res_rdy_s    : std_logic:= '0';
    signal neg_rem_s    : boolean := false;
    signal dsp_rst_s    : std_logic:= '0';
    signal start_rst_s  : std_logic:= '0';

begin

    DSP_wrapper_INST: entity work.DSP_wrapper
    port map(
        clk_i       => clk_i,
        clk_ena_i   => clk_ena_s,
        rst_i       => dsp_rst_s,
        dsp_mod_i   => dsp_mod_s,
        alu_mod_i   => alu_mod_s,
        num_msb_i   => num_msb_s,
        dnum_i      => std_logic_vector(add_sub_s),

        pout_o      => pout_s,
        rdy_o       => res_rdy_s
    );
    dsp_rst_s       <= rst_i or start_rst_s;
    start_rst_s     <= (ena_i and not ena_s)       -- clear everything in the begining of division
                        when (stat_s = 0) else
                        '0';
    -- num_msb_s       <= num_s((num_s'length - 1) - div_ctr_s) when (div_ctr_s < wn) else '0';
    num_msb_reg_p: process(clk_i)
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                num_msb_s <= '0';
            elsif stat_s = 0 then
                if ena_i = '1' and ena_s = '0' and unsigned(den_i) /= 0 then
                    -- First iteration (div_ctr_s will be 0 in state 1) uses MSB of incoming num_i
                    num_msb_s <= num_i(wn - 1);
                else
                    num_msb_s <= '0';
                end if;
            elsif stat_s = 1 then
                -- Next iteration's index will be div_ctr_s + 1
                if (div_ctr_s + 1) < wn then
                    num_msb_s <= num_s((wn - 1) - (div_ctr_s + 1));
                else
                    num_msb_s <= '0';
                end if;
            else
                num_msb_s <= '0';
            end if;
        end if;
    end process;
    rem_s           <= signed(pout_s);
    add_sub_s       <= pos_den_s when (rem_s<0) else neg_den_s;
    dsp_mod_s       <= (dsp_mode_c and "1111100")       -- P + C
                        when (rem_s < 0 and stat_s = 2) else
                        "0000000"                       -- clear Z, Y, X muxes
                        when (stat_s = 3) else    
                        dsp_mode_c;                     -- 2*P -D + CARRYIN
                        

    process(clk_i)
        variable rem_v      : signed(DSP_POUT_LEN_C-1 downto 0):=(others => '0');
        variable pos_den_v  : signed(DSP_CINP_LEN_C-1 downto 0):=(others => '0');
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
            
                ena_s       <= '0';
                busy_o      <= '0';
                quot_o      <= (others => '0');
                rem_o       <= (others => '0');
                rdy_o       <= '0';
                err_o       <= '0';
                num_s       <= (others => '0');
                pos_den_s   <= (others => '0');
                neg_den_s   <= (others => '0');
                rem_v       := (others => '0');
                quot_s      <= (others => '0');
                stat_s      <= 0;
                div_ctr_s   <= 0;
                clk_ena_s   <= '0';
                neg_rem_s   <= false;
            else
                rdy_o       <= '0';
                 case stat_s is
                    when 0 =>       -- load (num,denum) and start division
                        if ena_i = '1' and ena_s = '0' then     -- rising edge sensitive
                            quot_s      <= (others => '0');
                            rem_v       := (others => '0');
                            if unsigned(den_i) =0 then
                                stat_s      <= 3;
                                err_o       <= '1';
                            else
                                num_s       <= num_i;
                                pos_den_v   := resize(signed('0' & den_i), DSP_CINP_LEN_C);
                                pos_den_s   <= pos_den_v;
                                neg_den_s   <= -signed('0' & std_logic_vector(pos_den_v(pos_den_s'length-2 downto 0)));
                                div_ctr_s   <= 0;
                                stat_s      <= 1;
                                err_o       <= '0';
                                clk_ena_s   <= '1';
                            end if;
                            neg_rem_s       <= false;
                            busy_o          <= '1';
                        end if;
                    when 1 =>   -- subtract and shift iteration loop
                        if res_rdy_s = '1' then
                            if rem_s < 0 then     -- previous subtraction caused negative remainder
                                quot_s  <= quot_s(quot_s'left-1 downto 0) & '0';
                            else
                                quot_s  <= quot_s(quot_s'left-1 downto 0) & '1';
                            end if;
                        end if;
                        div_ctr_s       <= div_ctr_s + 1;
                        if div_ctr_s = wn+frc-1 then
                            stat_s      <= 2;
                        end if;
                    when 2 =>   -- correct negative remainder!
                        if rem_s < 0 then     -- previous subtraction caused negative remainder
                            quot_s      <= quot_s(quot_s'left-1 downto 0) & '0';
                            neg_rem_s   <= true;
                        else
                            quot_s      <= quot_s(quot_s'left-1 downto 0) & '1';
                            rem_v       := rem_s;
                            neg_rem_s   <= false;
                            clk_ena_s   <= '0';
                        end if;
                        stat_s          <= 3;
                    when 3 =>   -- load the outputs
                        clk_ena_s       <= '0';
                        quot_o          <= quot_s;
                        if neg_rem_s then
                            rem_o       <= std_logic_vector(rem_s(wd-1 downto 0));
                        else
                            rem_o       <= std_logic_vector(rem_v(wd-1 downto 0));
                        end if;
                        rdy_o           <= '1';
                        busy_o          <= '0';
                        stat_s          <= 0;
                    when others =>
                        null;
                end case;
                ena_s                   <= ena_i;
            end if;
        end if;
    end process;

end Behavioral;
