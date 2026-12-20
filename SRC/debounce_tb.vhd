-----------------------------------------------------------------
-- debounce_tb: a bouncing press and a short glitch. Exactly one PRESS
-- pulse must come out, and only after the input has been stable.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity debounce_tb is
end;

architecture bench of debounce_tb is
	constant T : time := 100 ns;          -- 10 MHz is enough here
	constant TICK_EVERY : positive := 10;  -- one TICK per 1 us
	signal H, StopClock : std_logic := '0';
	signal RAZN, TICK, BTN, LEVEL, PRESS : std_logic := '0';
	signal presses : natural := 0;
	signal last_press : time := 0 ns;
begin
	H <= not H after T / 2 when StopClock = '0' else '0';

	process (H)
		variable n : natural := 0;
	begin
		if rising_edge(H) then
			TICK <= '0';
			n := n + 1;
			if n = TICK_EVERY then TICK <= '1'; n := 0; end if;
		end if;
	end process;

	DUT : entity work.debounce generic map (STABLE_TICKS => 5)  -- 5 us
		port map (H => H, RAZN => RAZN, TICK => TICK, BTN => BTN, LEVEL => LEVEL, PRESS => PRESS);

	-- Count PRESS pulses.
	process (H)
	begin
		if rising_edge(H) and PRESS = '1' then
			presses <= presses + 1;
			last_press <= now;
		end if;
	end process;

	process
		variable errs : natural := 0;
		variable t_stable : time;
	begin
		wait for 3 * T;
		RAZN <= '1';
		wait for 2 us;
		-- 1) Glitch shorter than the filter: ignored.
		BTN <= '1'; wait for 2 us; BTN <= '0';
		wait for 10 us;
		if presses /= 0 then report "glitch was accepted" severity error; errs := errs + 1; end if;
		-- 2) Bouncing press: 1 0 1 0 1 ... then stable high.
		for i in 1 to 4 loop
			BTN <= '1'; wait for 700 ns; BTN <= '0'; wait for 400 ns;
		end loop;
		BTN <= '1';
		t_stable := now;
		wait for 20 us;
		if presses /= 1 then
			report "bouncing press gave " & integer'image(presses) & " pulses, expected 1" severity error;
			errs := errs + 1;
		-- TICK is not aligned with the input, so "5 ticks" means between
		-- 4 and 5 tick periods of stable input.
		elsif last_press - t_stable < 4 us or last_press - t_stable > 6 us then
			report "press accepted after " & time'image(last_press - t_stable) &
			       ", expected 4..6 us of stable input" severity error;
			errs := errs + 1;
		end if;
		if LEVEL /= '1' then report "LEVEL should be 1" severity error; errs := errs + 1; end if;
		-- 3) Bouncing release: no extra pulse.
		for i in 1 to 3 loop
			BTN <= '0'; wait for 500 ns; BTN <= '1'; wait for 300 ns;
		end loop;
		BTN <= '0';
		wait for 20 us;
		if presses /= 1 or LEVEL /= '0' then
			report "release produced a pulse or LEVEL stuck" severity error;
			errs := errs + 1;
		end if;

		StopClock <= '1';
		if errs = 0 then
			report "debounce_tb: PASS";
		else
			report "debounce_tb: FAIL (" & integer'image(errs) & " errors)" severity failure;
		end if;
		wait;
	end process;
end bench;
