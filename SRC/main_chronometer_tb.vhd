-----------------------------------------------------------------
-- main_chronometer_tb: system test of the whole chronometer.
-- The 4 displays are decoded back to a number of hundredths. A monitor
-- checks that, while counting, every change is exactly +1 (or -1),
-- including the BCD carries (0.09 -> 0.10, 0.99 -> 1.00, 00.00 -> 99.99).
-- H runs at 1 MHz (FCLK generic) so 1 s of chronometer = 1e6 cycles.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.tb_pkg.all;

entity main_chronometer_tb is
end;

architecture bench of main_chronometer_tb is
	constant FCLK : positive := 1_000_000;
	constant T    : time := 1 us;
	signal H, StopClock : std_logic := '0';
	signal RAZN, LOADN, UP_DOWN, ON_OFF, MEM : std_logic;
	signal D1, D2, D3, D4 : std_logic_vector(6 downto 0);
	signal value   : integer := 0;      -- display in hundredths of a second
	signal mon_dir : integer := 0;      -- +1 / -1 while counting, 0 = monitor off
	signal changes : natural := 0;
	signal mon_errs : natural := 0;
begin
	H <= not H after T / 2 when StopClock = '0' else '0';

	DUT : entity work.main_chronometer
		generic map (FCLK => FCLK, PRESET => x"0042", DEBOUNCE_MS => 20)
		port map (H => H, RAZN => RAZN, LOADN => LOADN, UP_DOWN => UP_DOWN,
		          ON_OFF => ON_OFF, MEM => MEM,
		          DISP_1 => D1, DISP_2 => D2, DISP_3 => D3, DISP_4 => D4);

	-- Sample the displays between clock edges.
	monitor : process (H)
		variable d : integer;
		variable v : integer;
	begin
		if falling_edge(H) then
			v := seg_to_digit(D4) * 1000 + seg_to_digit(D3) * 100 + seg_to_digit(D2) * 10 + seg_to_digit(D1);
			if v /= value then
				if mon_dir /= 0 then
					d := (v - value + 10000) mod 10000;
					if (mon_dir = 1 and d /= 1) or (mon_dir = -1 and d /= 9999) then
						report "display jumped from " & integer'image(value) & " to " & integer'image(v)
							severity error;
						mon_errs <= mon_errs + 1;
					end if;
					changes <= changes + 1;
				end if;
				value <= v;
			end if;
		end if;
	end process;

	stim : process
		variable errs : natural := 0;
		variable v1, v2, n0 : integer;

		procedure expect (cond : boolean; msg : string) is
		begin
			if not cond then
				report msg & " (display = " & integer'image(value) & ")" severity error;
				errs := errs + 1;
			end if;
		end procedure;

		-- Active-low lap button with 3 ms of contact bounce, held 40 ms.
		procedure press_mem is
		begin
			for i in 1 to 6 loop
				MEM <= '0'; wait for 300 us; MEM <= '1'; wait for 200 us;
			end loop;
			MEM <= '0'; wait for 40 ms;
			MEM <= '1'; wait for 30 ms;
		end procedure;
	begin
		RAZN <= '0'; LOADN <= '1'; UP_DOWN <= '0'; ON_OFF <= '0'; MEM <= '1';
		wait for 5 * T;
		RAZN <= '1';
		wait for 30 ms;
		expect(value = 0, "after reset the display reads 00.00");

		-- 1) Count up for 1.5 s and take two laps on the way.
		ON_OFF <= '1';
		mon_dir <= 1;
		n0 := changes;
		wait for 400 ms;
		v1 := value;
		press_mem;               -- lap 1
		wait for 300 ms;
		v2 := value;
		press_mem;               -- lap 2
		wait for 1530 ms - now;
		ON_OFF <= '0';
		wait for 10 ms;
		mon_dir <= 0;
		expect(value >= 149 and value <= 151, "about 1.50 s counted");
		expect(changes - n0 = value, "every hundredth was shown, one step at a time");

		-- 2) Stopped: the display holds.
		wait for 100 ms;
		expect(value >= 149 and value <= 151, "stopped: display holds");

		-- 3) Recall the laps (taken about 20 ms after each press: debounce).
		press_mem;
		expect(value >= v1 + 1 and value <= v1 + 4, "recall lap 1 (pressed at " & integer'image(v1) & ")");
		press_mem;
		expect(value >= v2 + 1 and value <= v2 + 4, "recall lap 2 (pressed at " & integer'image(v2) & ")");
		press_mem;
		expect(value = 0, "lap slot 3 is empty");

		-- 4) Load the preset 00.42 while running, then count DOWN through 00.00.
		ON_OFF <= '1';
		LOADN <= '0';
		wait for 30 ms;
		expect(value = 42, "LOADN loads the PRESET generic (00.42)");
		UP_DOWN <= '1';
		wait for 5 ms;
		mon_dir <= -1;
		LOADN <= '1';
		wait for 500 ms;
		mon_dir <= 0;
		expect(value >= 9990 and value <= 9993, "counted down 00.42 -> 00.00 -> 99.9x");

		-- 5) Reset clears everything.
		RAZN <= '0';
		wait for 5 * T;
		RAZN <= '1';
		wait for 5 ms;
		expect(value = 0, "reset");

		StopClock <= '1';
		wait for 2 * T;
		errs := errs + mon_errs;
		if errs = 0 then
			report "main_chronometer_tb: PASS (" & integer'image(changes) & " display steps checked)";
		else
			report "main_chronometer_tb: FAIL (" & integer'image(errs) & " errors)" severity failure;
		end if;
		wait;
	end process;
end bench;
