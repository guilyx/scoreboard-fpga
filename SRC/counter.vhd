-----------------------------------------------------------------
-- counter: one BCD decade (0..9), up or down, with synchronous load.
-- CARRY is the "ripple carry out" of a 74160-style counter: it is
-- combinational and high while this decade is enabled AND about to
-- wrap, so the next decade (CET <= CARRY) steps on the SAME clock edge.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity counter is
	port (
		H,        -- CLOCK SIGNAL
		CET,      -- COUNT ENABLE (one-cycle tick)
		RAZN,     -- ASYNCHRONOUS RESET ON LOW LEVEL
		LOADN,    -- SYNCHRONOUS LOAD OF DATA ON LOW LEVEL (independent of CET)
		UP_DOWN : in std_logic; -- '0' counts up, '1' counts down

		DATA  : in  std_logic_vector (3 downto 0);
		CARRY : out std_logic;
		S     : out std_logic_vector (3 downto 0)
		);
end counter;

architecture arch of counter is
	signal CPT : unsigned (3 downto 0);
begin
	process (H, RAZN)
	begin
		if RAZN = '0' then
			CPT <= (others => '0');
		elsif rising_edge(H) then
			if LOADN = '0' then
				if unsigned(DATA) <= 9 then
					CPT <= unsigned(DATA);
				else
					CPT <= to_unsigned(9, 4);  -- clamp non-BCD values
				end if;
			elsif CET = '1' then
				if UP_DOWN = '0' then
					if CPT = 9 then
						CPT <= (others => '0');
					else
						CPT <= CPT + 1;
					end if;
				else
					if CPT = 0 then
						CPT <= to_unsigned(9, 4);
					else
						CPT <= CPT - 1;
					end if;
				end if;
			end if;
		end if;
	end process;

	CARRY <= '1' when CET = '1' and LOADN = '1' and
	                  ((UP_DOWN = '0' and CPT = 9) or (UP_DOWN = '1' and CPT = 0))
	         else '0';

	S <= std_logic_vector(CPT);
end arch;
