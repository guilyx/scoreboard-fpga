-----------------------------------------------------------------
-- debounce: synchronise a mechanical button, accept a new level only
-- after it has been stable for STABLE_TICKS ticks of TICK (e.g. 20 x
-- 1 ms; TICK is free-running, so the real window is between
-- STABLE_TICKS-1 and STABLE_TICKS tick periods), and emit a one-cycle
-- PRESS pulse on each accepted 0 -> 1.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity debounce is
	generic (STABLE_TICKS : positive := 20);
	port (H, RAZN : in  std_logic;
	      TICK    : in  std_logic;  -- slow enable, e.g. TICK1MS
	      BTN     : in  std_logic;  -- raw input, '1' = pressed
	      LEVEL   : out std_logic;  -- debounced level
	      PRESS   : out std_logic); -- one H cycle per press
end debounce;

architecture arch of debounce is
	signal s, lvl, press_i : std_logic;
	signal cnt : integer range 0 to STABLE_TICKS - 1;
begin
	SYNC : entity work.sync2 port map (H => H, RAZN => RAZN, D => BTN, Q => s);

	process (H, RAZN)
	begin
		if RAZN = '0' then
			lvl     <= '0';
			press_i <= '0';
			cnt     <= 0;
		elsif rising_edge(H) then
			press_i <= '0';
			if s = lvl then
				cnt <= 0;                      -- input agrees: restart the timer
			elsif TICK = '1' then
				if cnt = STABLE_TICKS - 1 then
					lvl <= s;                  -- stable long enough: accept
					cnt <= 0;
					press_i <= s;              -- pulse only on 0 -> 1
				else
					cnt <= cnt + 1;
				end if;
			end if;
		end if;
	end process;

	LEVEL <= lvl;
	PRESS <= press_i;
end arch;
