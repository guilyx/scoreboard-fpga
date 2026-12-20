-----------------------------------------------------------------
-- FDIV_tb: self-checking. Every tick must repeat with its exact period.
--  * DUT A at 50 MHz (the board clock): 1 us .. 10 ms ticks, 25 ms run.
--  * DUT B at  1 MHz (edge case: TICK1US every cycle): 1 s tick, 2.05 s run.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tick_checker is
	generic (NAME : string; PERIOD : time; MIN_TICKS : natural);
	port (CLK, TICK, DONE : in std_logic; ERRORS : out natural := 1);  -- 1 until the check has run
end tick_checker;

architecture bench of tick_checker is
begin
	process
		variable n, errs : natural := 0;
		variable last    : time := 0 ns;
	begin
		loop
			wait until rising_edge(CLK) or DONE = '1';
			exit when DONE = '1';
			if TICK = '1' then
				if n > 0 and now - last /= PERIOD then
					report NAME & ": period " & time'image(now - last) & ", expected " & time'image(PERIOD)
						severity error;
					errs := errs + 1;
				end if;
				last := now;
				n := n + 1;
			end if;
		end loop;
		if n < MIN_TICKS then
			report NAME & ": only " & integer'image(n) & " ticks, expected at least " & integer'image(MIN_TICKS)
				severity error;
			errs := errs + 1;
		end if;
		report NAME & ": " & integer'image(n) & " ticks checked";
		ERRORS <= errs;
		wait;
	end process;
end bench;

-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity FDIV_tb is
end;

architecture bench of FDIV_tb is
	constant TA : time := 20 ns;    -- 50 MHz
	constant TB : time := 1000 ns;  -- 1 MHz
	signal clkA, clkB, rstA, rstB : std_logic := '1';
	signal doneA, doneB : std_logic := '0';
	signal a1us, a10us, a1ms, a10ms, a1s : std_logic;
	signal b1us, b10us, b1ms, b10ms, b1s : std_logic;
	type errs_t is array (0 to 5) of natural;
	signal errs : errs_t;
begin
	clkA <= not clkA after TA / 2 when doneA = '0' else '0';
	clkB <= not clkB after TB / 2 when doneB = '0' else '0';

	DUT_A : entity work.FDIV generic map (FCLK => 50_000_000)
		port map (CLK => clkA, RST => rstA, TICK1US => a1us, TICK10US => a10us,
		          TICK1MS => a1ms, TICK10MS => a10ms, TICK1S => a1s);
	DUT_B : entity work.FDIV generic map (FCLK => 1_000_000)
		port map (CLK => clkB, RST => rstB, TICK1US => b1us, TICK10US => b10us,
		          TICK1MS => b1ms, TICK10MS => b10ms, TICK1S => b1s);

	C0 : entity work.tick_checker generic map ("A TICK1US",  1 us,  20000) port map (clkA, a1us,  doneA, errs(0));
	C1 : entity work.tick_checker generic map ("A TICK10US", 10 us, 2000)  port map (clkA, a10us, doneA, errs(1));
	C2 : entity work.tick_checker generic map ("A TICK1MS",  1 ms,  20)    port map (clkA, a1ms,  doneA, errs(2));
	C3 : entity work.tick_checker generic map ("A TICK10MS", 10 ms, 2)     port map (clkA, a10ms, doneA, errs(3));
	C4 : entity work.tick_checker generic map ("B TICK1US",  1 us,  2000000) port map (clkB, b1us, doneB, errs(4));
	C5 : entity work.tick_checker generic map ("B TICK1S",   1 sec, 2)     port map (clkB, b1s,   doneB, errs(5));

	process
		variable total : natural := 0;
	begin
		wait for 3 * TB;
		rstA <= '0';
		rstB <= '0';
		wait for 25 ms;
		doneA <= '1';
		wait for 2050 ms - 25 ms;
		doneB <= '1';
		wait for 5 * TB;  -- let the checkers finish
		for i in errs'range loop
			total := total + errs(i);
		end loop;
		if total = 0 then
			report "FDIV_tb: PASS";
		else
			report "FDIV_tb: FAIL (" & integer'image(total) & " errors)" severity failure;
		end if;
		wait;
	end process;
end bench;
