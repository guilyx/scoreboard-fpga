-----------------------------------------------------------------
-- sync2: two-flip-flop synchronizer for an asynchronous input
-- (switch, button). The first flop may go metastable; the second
-- gives it a full clock period to settle.
-- RESET_VALUE is what Q reads during reset: use '1' for active-low
-- inputs, or reset itself would look like a press.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity sync2 is
	generic (RESET_VALUE : std_logic := '0');
	port (H, RAZN, D : in std_logic;
	      Q          : out std_logic);
end sync2;

architecture arch of sync2 is
	signal meta, stable : std_logic;
begin
	process (H, RAZN)
	begin
		if RAZN = '0' then
			meta   <= RESET_VALUE;
			stable <= RESET_VALUE;
		elsif rising_edge(H) then
			meta   <= D;
			stable <= meta;
		end if;
	end process;
	Q <= stable;
end arch;
