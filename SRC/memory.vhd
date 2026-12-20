-----------------------------------------------------------------
-- memory: lap memory for ONE digit (8 slots).
--  * running (ON_OFF = '1'): OUTPUT follows COUNT; a MEM pulse stores
--    COUNT in the next slot.
--  * stopped (ON_OFF = '0'): OUTPUT holds the last value; each MEM
--    pulse shows the next stored slot.
-- MEM must be a clean ONE-CYCLE pulse in the H domain (see debounce.vhd).
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity memory is
	port (
		H,         -- CLOCK SIGNAL
		RAZN,      -- ASYNCHRONOUS RESET ON LOW LEVEL
		ON_OFF,    -- '1' while the chronometer runs
		MEM : in std_logic;  -- one-cycle "button pressed" pulse

		COUNT  : in  std_logic_vector (3 downto 0);
		OUTPUT : out std_logic_vector (3 downto 0)
		);
end memory;

architecture arch of memory is
	type slots_t is array (0 to 7) of std_logic_vector(3 downto 0);
	signal SLOTS  : slots_t;
	signal K, I   : unsigned (2 downto 0);  -- write / read pointers (wrap at 8)
	signal SHOWN  : std_logic_vector (3 downto 0);
begin
	process (H, RAZN)
	begin
		if RAZN = '0' then
			SLOTS <= (others => (others => '0'));
			K     <= (others => '0');
			I     <= (others => '0');
			SHOWN <= (others => '0');
		elsif rising_edge(H) then
			if ON_OFF = '1' then
				SHOWN <= COUNT;
				if MEM = '1' then
					SLOTS(to_integer(K)) <= COUNT;
					K <= K + 1;
				end if;
			elsif MEM = '1' then
				SHOWN <= SLOTS(to_integer(I));
				I <= I + 1;
			end if;
		end if;
	end process;

	OUTPUT <= SHOWN;
end arch;
