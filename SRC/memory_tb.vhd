-----------------------------------------------------------------
-- memory_tb: self-checking test of the lap memory of one digit.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.tb_pkg.all;

entity memory_tb is
end;

architecture bench of memory_tb is
	constant T : time := 20 ns;
	signal H, StopClock : std_logic := '0';
	signal RAZN, ON_OFF, MEM : std_logic := '0';
	signal COUNT, OUTPUT : std_logic_vector(3 downto 0) := "0000";
begin
	H <= not H after T / 2 when StopClock = '0' else '0';

	DUT : entity work.memory port map (H => H, RAZN => RAZN, ON_OFF => ON_OFF, MEM => MEM,
	                                   COUNT => COUNT, OUTPUT => OUTPUT);

	process
		variable errs : natural := 0;
		procedure expect (v : natural; msg : string) is
		begin
			if to_integer(unsigned(OUTPUT)) /= v then
				report msg & ": OUTPUT=" & to_str(OUTPUT) & ", expected " & integer'image(v) severity error;
				errs := errs + 1;
			end if;
		end procedure;
		procedure clk (n : positive := 1) is
		begin
			for i in 1 to n loop wait until rising_edge(H); end loop;
			wait for 1 ns;
		end procedure;
		procedure pulse is
		begin
			MEM <= '1'; clk; MEM <= '0';
		end procedure;
	begin
		wait for 2 * T;
		RAZN <= '1';
		ON_OFF <= '1';
		-- Running: output follows the count; store laps 3, 5 and 8.
		for v in 0 to 9 loop
			COUNT <= std_logic_vector(to_unsigned(v, 4));
			if v = 3 or v = 5 or v = 8 then pulse; else clk; end if;
			expect(v, "running, follows COUNT");
		end loop;
		-- Stopped: output holds, then recalls the laps in order.
		ON_OFF <= '0';
		COUNT <= "0001";
		clk(3);
		expect(9, "stopped, holds last value");
		pulse; expect(3, "recall lap 1");
		clk(5); expect(3, "lap 1 is held");
		pulse; expect(5, "recall lap 2");
		pulse; expect(8, "recall lap 3");
		pulse; expect(0, "slot 4 is empty");
		-- A MEM pulse held for several cycles is several presses: that is why
		-- the top level feeds a ONE-cycle pulse from debounce.vhd.
		RAZN <= '0'; clk; RAZN <= '1';
		expect(0, "after reset");

		StopClock <= '1';
		if errs = 0 then
			report "memory_tb: PASS";
		else
			report "memory_tb: FAIL (" & integer'image(errs) & " errors)" severity failure;
		end if;
		wait;
	end process;
end bench;
