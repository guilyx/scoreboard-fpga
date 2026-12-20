-----------------------------------------------------------------
-- main_chronometer: 00.00 .. 99.99 s chronometer with 8 lap memories.
--   DISP_1 = hundredths, DISP_2 = tenths, DISP_3 = seconds,
--   DISP_4 = tens of seconds.
-- One clock domain (H). FDIV makes 1-cycle ticks that are used as
-- clock ENABLES; every asynchronous input is synchronised first.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity main_chronometer is
	generic (
		FCLK        : positive := 50_000_000;  -- H frequency in Hz
		PRESET      : std_logic_vector(15 downto 0) := x"0000"; -- BCD value loaded by LOADN
		DEBOUNCE_MS : positive := 20
	);
	port(
		H,          -- CLOCK SIGNAL
		RAZN,       -- ASYNCHRONOUS RESET ON LOW LEVEL (button)
		LOADN,      -- LOAD PRESET ON LOW LEVEL (switch)
		UP_DOWN,    -- '1' COUNTS DOWN (switch)
		ON_OFF,     -- '1' RUNS, '0' STOPS (switch)
		MEM : in std_logic;  -- LAP BUTTON, ACTIVE LOW (pressed = '0')

		DISP_1 : out std_logic_vector (6 downto 0);
		DISP_2 : out std_logic_vector (6 downto 0);
		DISP_3 : out std_logic_vector (6 downto 0);
		DISP_4 : out std_logic_vector (6 downto 0)
		);
end main_chronometer;

architecture arch of main_chronometer is

	signal rst_meta, rstn, rst : std_logic;
	signal on_s, up_down_s, loadn_s, mem_pressed, mem_pulse : std_logic;
	signal TICK1US, TICK10US, TICK1MS, TICK10MS, TICK1S : std_logic;
	signal EN1, CARRY1, CARRY2, CARRY3, CARRY4 : std_logic;
	signal CPT1, CPT2, CPT3, CPT4 : std_logic_vector(3 downto 0);
	signal MEM1, MEM2, MEM3, MEM4 : std_logic_vector(3 downto 0);

begin

	-- Reset: asserted asynchronously, released synchronously.
	process (H, RAZN)
	begin
		if RAZN = '0' then
			rst_meta <= '0';
			rstn     <= '0';
		elsif rising_edge(H) then
			rst_meta <= '1';
			rstn     <= rst_meta;
		end if;
	end process;
	rst <= not rstn;

	-- Asynchronous inputs -> H domain.
	SYNC_ON   : entity work.sync2 port map (H => H, RAZN => rstn, D => ON_OFF,  Q => on_s);
	SYNC_UD   : entity work.sync2 port map (H => H, RAZN => rstn, D => UP_DOWN, Q => up_down_s);
	SYNC_LOAD : entity work.sync2 generic map (RESET_VALUE => '1') port map (H => H, RAZN => rstn, D => LOADN,   Q => loadn_s);

	mem_pressed <= not MEM;
	DEB_MEM : entity work.debounce
		generic map (STABLE_TICKS => DEBOUNCE_MS)
		port map (H => H, RAZN => rstn, TICK => TICK1MS, BTN => mem_pressed,
		          LEVEL => open, PRESS => mem_pulse);

	FDIV1 : entity work.FDIV
		generic map (FCLK => FCLK)
		port map (CLK => H, RST => rst, TICK1US => TICK1US, TICK10US => TICK10US,
		          TICK1MS => TICK1MS, TICK10MS => TICK10MS, TICK1S => TICK1S);

	EN1 <= on_s and TICK10MS;

	-- Four BCD decades chained through their carries.
	COUNT1 : entity work.counter port map (H => H, RAZN => rstn, DATA => PRESET(3 downto 0),
		CET => EN1,    LOADN => loadn_s, UP_DOWN => up_down_s, CARRY => CARRY1, S => CPT1);
	COUNT2 : entity work.counter port map (H => H, RAZN => rstn, DATA => PRESET(7 downto 4),
		CET => CARRY1, LOADN => loadn_s, UP_DOWN => up_down_s, CARRY => CARRY2, S => CPT2);
	COUNT3 : entity work.counter port map (H => H, RAZN => rstn, DATA => PRESET(11 downto 8),
		CET => CARRY2, LOADN => loadn_s, UP_DOWN => up_down_s, CARRY => CARRY3, S => CPT3);
	COUNT4 : entity work.counter port map (H => H, RAZN => rstn, DATA => PRESET(15 downto 12),
		CET => CARRY3, LOADN => loadn_s, UP_DOWN => up_down_s, CARRY => CARRY4, S => CPT4);

	MEMOIRE1 : entity work.memory port map (H => H, RAZN => rstn, ON_OFF => on_s, MEM => mem_pulse, COUNT => CPT1, OUTPUT => MEM1);
	MEMOIRE2 : entity work.memory port map (H => H, RAZN => rstn, ON_OFF => on_s, MEM => mem_pulse, COUNT => CPT2, OUTPUT => MEM2);
	MEMOIRE3 : entity work.memory port map (H => H, RAZN => rstn, ON_OFF => on_s, MEM => mem_pulse, COUNT => CPT3, OUTPUT => MEM3);
	MEMOIRE4 : entity work.memory port map (H => H, RAZN => rstn, ON_OFF => on_s, MEM => mem_pulse, COUNT => CPT4, OUTPUT => MEM4);

	DISP1 : entity work.afficheur_7 port map (Ecompt => MEM1, S => DISP_1);
	DISP2 : entity work.afficheur_7 port map (Ecompt => MEM2, S => DISP_2);
	DISP3 : entity work.afficheur_7 port map (Ecompt => MEM3, S => DISP_3);
	DISP4 : entity work.afficheur_7 port map (Ecompt => MEM4, S => DISP_4);

end arch;
