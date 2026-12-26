----------------------------------------------------------------------
-- dsp_nr_step_l2.vhd
-- Serial non-restoring divider on one DSP48E1, two clocks per iteration,
-- for CREG = 1 and CARRYINREG = 1 (see DSP_wrapper_l2.vhd).
--
-- One iteration = two clocks:
--   SEL : C register <- +D if P is negative, otherwise -D
--         CARRYIN register <- next dividend bit.  P holds (cep = 0)
--   CMP : P <- 2P + C + CIN                         (cep = 1)
--
-- The first iteration uses OPMODE C + CIN (Z = 0, X = 0), because P still
-- holds the previous result: no reset of P is needed.
-- After the last iteration:
--   FSEL: C register <- +D if P is negative, otherwise 0
--   FCMP: P <- P + C                                  (OPMODE P + C)
-- Then OUT loads quot_o and rem_o.
--
-- Every control input of the slice comes from a flip-flop. The longest
-- path is P(47) -> one LUT (sign, first, fix) -> C input of the slice.
--
-- Latency: from the clock edge that accepts the start, rdy_o is visible
-- after 2*(wn+frc) + 4 clock edges.
----------------------------------------------------------------------
library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.divider_pkg.all;

entity dsp_nr_step_l2 is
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
end dsp_nr_step_l2;

architecture Behavioral of dsp_nr_step_l2 is

    constant OP_ITER_C  : std_logic_vector(6 downto 0) := "0101110";   -- Z = P, Y = C, X = P : 2P + C + CIN
    constant OP_FIRST_C : std_logic_vector(6 downto 0) := "0001100";   -- Z = 0, Y = C, X = 0 : C + CIN
    constant OP_FIX_C   : std_logic_vector(6 downto 0) := "0101100";   -- Z = P, Y = C, X = 0 : P + C

    type state_t is (S_IDLE, S_PREP, S_SEL, S_CMP, S_FSEL, S_FCMP, S_OUT);
    signal st_s         : state_t := S_IDLE;

    signal num_s        : std_logic_vector(wn-1 downto 0) := (others => '0');   -- shift register, MSB first
    signal quot_s       : std_logic_vector(wn+frc-1 downto 0) := (others => '0');
    signal pos_den_s    : signed(DSP_CINP_LEN_C-1 downto 0) := (others => '0');
    signal neg_den_s    : signed(DSP_CINP_LEN_C-1 downto 0) := (others => '0');
    signal iter_s       : integer range 0 to (wn+frc) := 0;

    signal cec_s        : std_logic := '0';     -- enable of the C and CARRYIN registers
    signal cep_s        : std_logic := '0';     -- enable of the P register
    signal first_s      : std_logic := '0';     -- first iteration
    signal fix_s        : std_logic := '0';     -- final correction
    signal zero_s       : std_logic := '0';     -- divide by zero
    signal ena_s        : std_logic := '0';

    signal pout_s       : std_logic_vector(DSP_POUT_LEN_C-1 downto 0) := (others => '0');
    signal psign_s      : std_logic;
    signal c_s          : std_logic_vector(DSP_CINP_LEN_C-1 downto 0);
    signal cin_s        : std_logic;
    signal dsp_mod_s    : std_logic_vector(6 downto 0);
    signal alu_mod_s    : std_logic_vector(3 downto 0) := (others => '0');

begin

    DSP_wrapper_INST: entity work.DSP_wrapper_l2
    port map(
        clk_i       => clk_i,
        rst_i       => rst_i,
        cec_i       => cec_s,
        cep_i       => cep_s,
        dsp_mod_i   => dsp_mod_s,
        alu_mod_i   => alu_mod_s,
        cin_i       => cin_s,
        c_i         => c_s,
        pout_o      => pout_s
    );

    psign_s     <= pout_s(pout_s'left);
    cin_s       <= num_s(num_s'left);

    -- iteration: P negative -> +D, otherwise -D  (the first iteration always -D)
    -- correction: P negative -> +D, otherwise 0
    c_s         <= std_logic_vector(pos_den_s) when (psign_s = '1' and first_s = '0') else
                   (others => '0')             when (fix_s = '1') else
                   std_logic_vector(neg_den_s);

    dsp_mod_s   <= OP_FIRST_C when (first_s = '1') else
                   OP_FIX_C   when (fix_s = '1') else
                   OP_ITER_C;

    process(clk_i)
        variable neg_v  : signed(wd downto 0);
    begin
        if rising_edge(clk_i) then
            if rst_i = '1' then
                st_s        <= S_IDLE;
                ena_s       <= '0';
                busy_o      <= '0';
                rdy_o       <= '0';
                err_o       <= '0';
                quot_o      <= (others => '0');
                rem_o       <= (others => '0');
                num_s       <= (others => '0');
                quot_s      <= (others => '0');
                pos_den_s   <= (others => '0');
                neg_den_s   <= (others => '0');
                iter_s      <= 0;
                cec_s       <= '0';
                cep_s       <= '0';
                first_s     <= '0';
                fix_s       <= '0';
                zero_s      <= '0';
            else
                rdy_o       <= '0';
                ena_s       <= ena_i;
                case st_s is

                    when S_IDLE =>      -- rising edge sensitive start
                        if ena_i = '1' and ena_s = '0' then
                            busy_o      <= '1';
                            quot_s      <= (others => '0');
                            if unsigned(den_i) = 0 then
                                zero_s      <= '1';
                                err_o       <= '1';
                                st_s        <= S_OUT;
                            else
                                zero_s      <= '0';
                                err_o       <= '0';
                                num_s       <= num_i;
                                pos_den_s   <= resize(signed('0' & den_i), DSP_CINP_LEN_C);
                                iter_s      <= 0;
                                st_s        <= S_PREP;
                            end if;
                        end if;

                    when S_PREP =>      -- -D, computed once from the registered divisor
                        neg_v       := -signed('0' & std_logic_vector(pos_den_s(wd-1 downto 0)));
                        neg_den_s   <= resize(neg_v, DSP_CINP_LEN_C);
                        first_s     <= '1';
                        cec_s       <= '1';
                        st_s        <= S_SEL;

                    when S_SEL =>       -- C and CARRYIN registers load, P holds
                        if iter_s /= 0 then
                            quot_s  <= quot_s(quot_s'left-1 downto 0) & (not psign_s);
                        end if;
                        num_s       <= num_s(num_s'left-1 downto 0) & '0';
                        cec_s       <= '0';
                        cep_s       <= '1';
                        st_s        <= S_CMP;

                    when S_CMP =>       -- P <- 2P + C + CIN
                        iter_s      <= iter_s + 1;
                        first_s     <= '0';
                        cep_s       <= '0';
                        cec_s       <= '1';
                        if iter_s = wn+frc-1 then
                            fix_s   <= '1';
                            st_s    <= S_FSEL;
                        else
                            st_s    <= S_SEL;
                        end if;

                    when S_FSEL =>      -- correction: C <- +D if P is negative, else 0
                        quot_s      <= quot_s(quot_s'left-1 downto 0) & (not psign_s);
                        cec_s       <= '0';
                        cep_s       <= '1';
                        st_s        <= S_FCMP;

                    when S_FCMP =>      -- P <- P + C
                        cep_s       <= '0';
                        st_s        <= S_OUT;

                    when S_OUT =>
                        quot_o      <= quot_s;
                        if zero_s = '1' then
                            rem_o   <= (others => '0');
                        else
                            rem_o   <= pout_s(wd-1 downto 0);
                        end if;
                        rdy_o       <= '1';
                        busy_o      <= '0';
                        fix_s       <= '0';
                        st_s        <= S_IDLE;

                end case;
            end if;
        end if;
    end process;

end Behavioral;
