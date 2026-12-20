-----------------------------------------------------------------
-- counter_tb: self-checking test of one BCD decade.
-- After every clock edge the DUT is compared with a reference model.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.tb_pkg.all;

entity counter_tb is
end;

architecture bench of counter_tb is
	constant T : time := 50 ns;
	signal H, StopClock : std_logic := '0';
	signal CET, LOADN, UP_DOWN : std_logic := '0';
	signal RAZN  : std_logic := '0';
	signal DATA, S : std_logic_vector(3 downto 0);
	signal CARRY : std_logic;
begin
	H <= not H after T / 2 when StopClock = '0' else '0';

	DUT : entity work.counter port map (
		H => H, CET => CET, RAZN => RAZN, LOADN => LOADN, UP_DOWN => UP_DOWN,
		DATA => DATA, CARRY => CARRY, S => S);

	process
		variable errs     : natural := 0;
		variable expected : natural := 0;

		procedure check (msg : string) is
			variable exp_carry : std_logic := '0';
		begin
			if CET = '1' and LOADN = '1' and
			   ((UP_DOWN = '0' and expected = 9) or (UP_DOWN = '1' and expected = 0)) then
				exp_carry := '1';
			end if;
			if to_integer(unsigned(S)) /= expected or CARRY /= exp_carry then
				report msg & ": S=" & to_str(S) & " CARRY=" & std_logic'image(CARRY) &
				       ", expected " & integer'image(expected) & " / " & std_logic'image(exp_carry)
				       severity error;
				errs := errs + 1;
			end if;
		end procedure;

		-- Drive inputs, take one clock edge, update the model, check.
		procedure step (cet_v, load_v, ud_v : std_logic; data_v : natural; msg : string) is
		begin
			CET <= cet_v; LOADN <= load_v; UP_DOWN <= ud_v;
			DATA <= std_logic_vector(to_unsigned(data_v, 4));
			wait for 1 ns;
			check(msg & " (before edge, carry)");
			wait until rising_edge(H);
			if load_v = '0' then
				expected := data_v;
				if data_v > 9 then expected := 9; end if;
			elsif cet_v = '1' then
				if ud_v = '0' then expected := (expected + 1) mod 10;
				else               expected := (expected + 9) mod 10; end if;
			end if;
			wait for 1 ns;
			check(msg);
		end procedure;
	begin
		DATA <= "0000";
		wait for 2 * T;
		check("in reset");
		RAZN <= '1';

		for i in 1 to 12 loop step('1', '1', '0', 0, "count up " & integer'image(i)); end loop;  -- wraps 9 -> 0
		for i in 1 to 3  loop step('0', '1', '0', 0, "hold"); end loop;
		for i in 1 to 12 loop step('1', '1', '1', 0, "count down " & integer'image(i)); end loop; -- wraps 0 -> 9
		step('0', '0', '0', 7,  "load 7 while disabled");
		step('1', '0', '0', 12, "load 12 clamps to 9");
		step('1', '1', '0', 0,  "9 -> 0 after load");

		-- Asynchronous reset in the middle of a clock period.
		step('1', '1', '0', 0, "count to 1");
		wait for T / 4;
		RAZN <= '0';
		wait for 1 ns;
		expected := 0;
		check("async reset");
		wait for T;
		RAZN <= '1';

		StopClock <= '1';
		if errs = 0 then
			report "counter_tb: PASS";
		else
			report "counter_tb: FAIL (" & integer'image(errs) & " errors)" severity failure;
		end if;
		wait;
	end process;
end bench;
