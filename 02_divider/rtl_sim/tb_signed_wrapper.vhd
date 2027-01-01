library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_signed_wrapper is
    generic(
        wn      : integer := 5;
        wd      : integer := 4;
        frc     : integer := 0;
        blk_g   : integer := 1
    );
end tb_signed_wrapper;

architecture Behavioral of tb_signed_wrapper is

    ---- inputs
    signal clk_i   : STD_LOGIC:='0';
    signal rst_i   : STD_LOGIC:='1';
    signal ena_i   : std_logic:='0';
    signal num_i   : signed(wn-1 downto 0):= (others => '0');
    signal den_i   : signed(wd-1 downto 0):= (others => '0');

    ---- outputs
    signal busy_o  : std_logic;
    signal rdy_o   : std_logic;
    signal rem_o   : signed(wd-1 downto 0);
    signal quot_o  : signed(wn+frc downto 0);
    signal err_o   : std_logic;

    ---- constants
    constant CLK_PERIOD_C    : time := 20 ns;

    type signed_test_vector_t is record
        dividend : signed(wn-1 downto 0);
        divisor  : signed(wd-1 downto 0);
    end record;
    type test_vector_array_t is array(0 to 9) of signed_test_vector_t;
    signal refmodel_sgn_vectors : test_vector_array_t :=
    (
        (to_signed(-7,wn), to_signed(2,wd)),      -- (-7,2)
        (to_signed(7,wn), to_signed(-2,wd)),      -- (7,-2)
        (to_signed(-7,wn), to_signed(-2,wd)),     -- (-7,-2)
        (to_signed(7,wn), to_signed(2,wd)),       -- (7,2)
        (to_signed(0,wn), to_signed(-2,wd)),      -- (0,-2)
        (to_signed(-13,wn), to_signed(-5,wd)),    -- (-13,-5)
        (to_signed(-15,wn), to_signed(-4,wd)),    -- (-15,-4)
        (to_signed(15,wn), to_signed(7,wd)),      -- (15,7)
        (to_signed(-16,wn), to_signed(-1,wd)),    -- (-16,-1)
        (to_signed(-16,wn), to_signed(1,wd))      -- (-16,1)
    );

begin

        dut : entity work.signed_wrapper
            generic map (
                wn      => wn,
                wd      => wd,
                frc     => frc,
                blk_g   => blk_g
            )
            port map (
                clk_i   => clk_i,
                rst_i   => rst_i,
                ena_i   => ena_i,
                num_i   => num_i,
                den_i   => den_i,
                busy_o  => busy_o,
                rdy_o   => rdy_o,
                rem_o   => rem_o,
                quot_o  => quot_o,
                err_o   => err_o
            );
    ----------------------------------------------------------------
    -- Clock generator (stops when the test is done)
    ----------------------------------------------------------------
    clk_process : process
    begin
        clk_i <= '0';
        wait for CLK_PERIOD_C / 2;
        clk_i <= '1';
        wait for CLK_PERIOD_C / 2;
        -- wait;
    end process;

    stim_proc: process
        ----------------------------------------------------------------
        -- Reset phase
        ----------------------------------------------------------------
        procedure do_reset is
        begin
            rst_i <= '1';
            wait for 30 ns;
            wait until rising_edge(clk_i);  -- to prevent any edge simulation conflict between reset and clk_i
            rst_i <= '0';

            wait for 10 ns;
        end procedure;

        ----------------------------------------------------------------
        -- Apply the operands and give a one-clock start pulse
        ----------------------------------------------------------------
        procedure start_division(
            signal n : in signed;
            signal d : in signed)
        is
        begin
            num_i <= n;
            den_i <= d;

            wait until rising_edge(clk_i);
            ena_i <= '1';

            wait until rising_edge(clk_i);
            ena_i <= '0';
            wait until rdy_o = '1';
        end procedure;
    begin
        do_reset;
        for i in 0 to refmodel_sgn_vectors'length-1 loop
            start_division(refmodel_sgn_vectors(i).dividend, refmodel_sgn_vectors(i).divisor);
            report " Test DSP division: " & integer'image(i)
            severity note;
        end loop;
        wait;
    end process;

end Behavioral;
