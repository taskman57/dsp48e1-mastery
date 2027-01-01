library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.divider_pkg.all;

    ----    Built-in self test used to test dividers in the FPGA for Fmax calculations
entity bist is
    generic(
        wn              : integer := 58;
        wd              : integer := 46;
        frc             : integer := 5;
        total_div_g     : integer := 1000;
        div_test_g      : integer := 1;
        div_by_0_g      : boolean := true   -- injects 0 value divisor
    );
    Port (
        clk_i           : in std_logic;
        rst_i           : in std_logic;
        bist_ena_i      : in std_logic;
        dcm_lck_o       : out std_logic;
        bist_pass_o     : out std_logic;
        bist_done_o     : out std_logic
    );
end bist;

architecture rtl of bist is

    signal dcm_lck_s        : std_logic;
    signal sys_rst_s        : std_logic;
    signal dsp_rst_s        : std_logic;
    signal sys_clk_s        : std_logic;
    signal dsp_clk_s        : std_logic;
    signal bist_trg_s       : boolean := false;

    type stat_t is (load_seed, ena_gen, wait4prng, ena_div, wait4divend, assert_out);
    signal bist_stat_s      : stat_t:= load_seed;

    signal bist_ena_s       : std_logic;
    signal div_no_s         : integer range 0 to total_div_g-1 := 0;

    ---- numerator pseudo random generator
    signal seed_ena_s       : std_logic;
    signal num_seed_s       : std_logic_vector(63 downto 0);
    signal load_ena_s       : std_logic;
    signal num_vld_s        : std_logic;
    signal num_s            : std_logic_vector(63 downto 0);
    signal num_reg_s        : signed(wn-1 downto 0);      -- PRNG bits read as two's complement: about half of the operands are negative

    ---- denumerator pseudo random generator
    signal den_seed_s       : std_logic_vector(63 downto 0);
    signal den_vld_s        : std_logic;
    signal den_s            : std_logic_vector(63 downto 0);
    signal den_reg_s        : signed(wd-1 downto 0);

    ---- divider signals
    signal div_ena_s        : std_logic;
    signal div_busy_s       : std_logic;
    signal cont_div_s       : std_logic;
    signal rem_s            : signed(wd-1 downto 0);
    signal quot_s           : signed(wn+frc downto 0);    -- one extra bit for the sign
    signal err_s            : std_logic;

    signal chk_sum_s        : std_logic_vector(wn+frc downto 0) := (others => '0');

    signal div_rdy_s       : std_logic;
    signal div_res_s        : std_logic;
    signal err_res_s        : std_logic;
    signal err_dly_s        : std_logic;
    signal div_done_s       : std_logic;
    signal dsp_rst_dly_s    : std_logic_vector(1 downto 0);
    signal sys_rst_dly_s    : std_logic_vector(1 downto 0);


    function load_chk_comp(div0 : in boolean) return std_logic_vector is
        variable chk_run_0100_v : std_logic_vector(wn+frc downto 0);
        variable chk_run_1000_v : std_logic_vector(wn+frc downto 0);
        variable dv0_run_0100_v : std_logic_vector(wn+frc downto 0);
        variable dv0_run_1000_v : std_logic_vector(wn+frc downto 0);
        variable ret : std_logic_vector(wn+frc downto 0);
    begin

        -- All values obtained from behavioral simulation (signed operands through signed_wrapper)
        if wn = 58 and wd = 46 and frc = 5 then
            chk_run_0100_v := x"48E2E19F90DFFA58";
            chk_run_1000_v := x"61B138B57C331832";
            dv0_run_0100_v := x"C631EDDD5DD7B5B1";
            dv0_run_1000_v := x"8C81FC99ACB7E6AA";
        elsif wn = 32 and wd = 26 and frc = 3 then
            chk_run_0100_v := x"06C8CC57F";
            chk_run_1000_v := x"7FD12B0B6";
            dv0_run_0100_v := x"A092EB387";
            dv0_run_1000_v := x"D98B0C64E";
        else                                        -- unspecified divider, must run behavioral simulation to obtain right values here!
            chk_run_0100_v := std_logic_vector(to_unsigned(0, wn+frc+1));
            chk_run_1000_v := std_logic_vector(to_unsigned(0, wn+frc+1));
            dv0_run_0100_v := std_logic_vector(to_unsigned(0, wn+frc+1));
            dv0_run_1000_v := std_logic_vector(to_unsigned(0, wn+frc+1));
        end if;

        if div_by_0_g then
            
            if total_div_g = 100 then
                ret := dv0_run_0100_v;
            elsif total_div_g = 1000 then
                ret := dv0_run_1000_v;
            end if;
        else
            if total_div_g = 100 then
                ret := chk_run_0100_v;
            elsif total_div_g = 1000 then
                ret := chk_run_1000_v;
            end if;
        end if;
        return ret;
    end load_chk_comp;

begin

    clk_mng_i: entity work.clk_manager
        Port map(
            clk_i       => clk_i,
            rst_i       => '0',

            dcm_lck_o   => dcm_lck_s,
            sys_clk_o   => sys_clk_s,
            dsp_clk_o   => dsp_clk_s
        );
        dcm_lck_o       <= dcm_lck_s;

    dsp_rst_p : process(dsp_clk_s, rst_i)
    begin
        if rst_i = '1' then
            dsp_rst_dly_s       <= (others => '1');
        elsif rising_edge(dsp_clk_s) then
            if dcm_lck_s = '1' then
                dsp_rst_dly_s(0)    <= '0';
                dsp_rst_dly_s(1)    <= dsp_rst_dly_s(0);
            end if;
        end if;
    end process;
    dsp_rst_s           <= dsp_rst_dly_s(1);

    sys_rst_p : process(sys_clk_s, rst_i)
    begin
        if rst_i = '1' then
            sys_rst_dly_s       <= (others => '1');
        elsif rising_edge(sys_clk_s) then
            if dcm_lck_s = '1' then
                sys_rst_dly_s(0)    <= '0';
                sys_rst_dly_s(1)    <= sys_rst_dly_s(0);
            end if;
        end if;
    end process;
    sys_rst_s           <= sys_rst_dly_s(1);

    num_prng_inst: entity work.prng64
        port map(
            clk_i      => sys_clk_s,
            rst_i      => sys_rst_s,
            seed_ena_i => seed_ena_s,
            seed_i     => num_seed_s,
            ena_i      => load_ena_s,
            valid_o    => num_vld_s,
            prng_o     => num_s
        );

    dnum_prng_inst: entity work.prng64
        port map(
            clk_i      => sys_clk_s,
            rst_i      => sys_rst_s,
            seed_ena_i => seed_ena_s,
            seed_i     => den_seed_s,
            ena_i      => load_ena_s,
            valid_o    => den_vld_s,
            prng_o     => den_s
        );


    low_to_fast_reg_p: process(dsp_clk_s)
    begin
        if rising_edge(dsp_clk_s) then
            num_reg_s   <= signed(num_s(wn-1 downto 0));
            if (div_no_s = 10 or div_no_s = 30) and div_by_0_g then     -- Calculate new checksum if changing these numbers!
                den_reg_s   <= (others => '0');
            else
                den_reg_s   <= signed(den_s(wd-1 downto 0));
            end if;
        end if;
    end process;

    dut : entity work.signed_wrapper
        generic map (
            wn      => wn,
            wd      => wd,
            frc     => frc,
            blk_g   => div_test_g
        )
        port map (
            clk_i   => dsp_clk_s,
            rst_i   => dsp_rst_s,
            ena_i   => div_ena_s,
            num_i   => num_reg_s,
            den_i   => den_reg_s,
            busy_o  => div_busy_s,
            rdy_o   => div_rdy_s,
            rem_o   => rem_s,
            quot_o  => quot_s,
            err_o   => err_s
        );

    div_res_extend_inst: entity work.xpm_pulse_wrapper
    port map(
        src_clk_i => dsp_clk_s,
        src_rst_i => dsp_rst_s,
        dst_clk_i => sys_clk_s,
        dst_rst_i => sys_rst_s,
        src_pls_i => div_rdy_s,
        dst_pls_o => div_res_s
    );

    div_ctrl_p: process(sys_clk_s)
    begin
        if rising_edge(sys_clk_s) then
            if sys_rst_s = '1' then
                bist_stat_s     <= load_seed;
                seed_ena_s      <= '0';
                load_ena_s      <= '0';
                bist_ena_s      <= '0';
                div_ena_s       <= '0';
                div_no_s        <= 0;
                cont_div_s      <= '0';
                div_done_s      <= '0';
                num_seed_s      <= (others => '0');
                den_seed_s      <= (others => '0');
            else
                seed_ena_s      <= '0';
                load_ena_s      <= '0';
                div_ena_s       <= '0';
                case bist_stat_s is
                    when load_seed      =>
                        if bist_trg_s then
                            div_done_s  <= '0';
                            seed_ena_s  <= '1';
                            num_seed_s  <= x"0011223344556677";
                            den_seed_s  <= x"0515253545657585";
                            bist_stat_s <= ena_gen;
                            div_no_s    <= 0;
                        elsif cont_div_s = '1' then
                            bist_stat_s <= ena_gen;
                        end if;
                    when ena_gen        =>
                        load_ena_s      <= '1';
                        bist_stat_s     <= wait4prng;
                    when wait4prng      =>
                        if num_vld_s = '1' and den_vld_s = '1' then
                            bist_stat_s <= wait4divend;
                            div_ena_s   <= '1';
                            load_ena_s  <= '1';     -- start new PRNG64 in parallel with division
                        end if;
                    when wait4divend    =>
                        if div_res_s = '1' then
                            if div_no_s < total_div_g-1 then
                                div_no_s    <= div_no_s + 1;
                                cont_div_s  <= '1';
                            else
                                cont_div_s  <= '0';
                                div_done_s  <= '1';
                            end if;
                            bist_stat_s <= load_seed;
                        end if;
                    when others         =>
                        null;
                end case;
                bist_ena_s              <= bist_ena_i;
            end if;
        end if;
    end process;

    bist_trg_s  <= true when (bist_ena_i = '1' and bist_ena_s = '0')
                    else false;


    div_consumer_p: process(sys_clk_s)
    begin
        if rising_edge(sys_clk_s) then
            if sys_rst_s = '1' or bist_trg_s then
                chk_sum_s   <= (others => '0');
                bist_pass_o <= '0';
                bist_done_o <= '0';
                err_dly_s   <= '0';
                err_res_s   <= '0';
            else
                err_dly_s   <= err_s;
                err_res_s   <= err_dly_s;
                if bist_trg_s then
                    bist_done_o <= '0';
                elsif div_res_s = '1' then
                    -- Rotate left by 1 bit and XOR all divider outputs into the signature
                    chk_sum_s   <= (chk_sum_s(chk_sum_s'left-1 downto 0) & chk_sum_s(chk_sum_s'left)) 
                                  xor std_logic_vector(quot_s)
                                  xor std_logic_vector(resize(rem_s, chk_sum_s'length))
                                  xor (chk_sum_s'left downto 1 => '0') & err_res_s;                              
                elsif div_done_s = '1' then
                    bist_done_o <= '1';
                    if chk_sum_s = load_chk_comp(div_by_0_g) then
                        bist_pass_o <= '1';
                    else
                        bist_pass_o <= '0';
                    end if;
                end if;
            end if;
        end if;
    end process;

end rtl;
