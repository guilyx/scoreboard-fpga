-----------------------------------------------------------------
-- afficheur_7_tb: exhaustive, self-checking. The expected patterns are
-- written as lists of LIT segments ("abcdef" for 0), independently of
-- the bit table in afficheur_7.vhd.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.tb_pkg.all;

entity afficheur_7_tb is
end;

architecture bench of afficheur_7_tb is
	signal Ecompt : std_logic_vector(3 downto 0);
	signal S      : std_logic_vector(6 downto 0);

	type lit_t is array (0 to 15) of string(1 to 7);
	--      segment layout:   aaa
	--                       f   b
	--                        ggg
	--                       e   c
	--                        ddd
	constant LIT : lit_t := (
		"abcdef ", "bc     ", "abdeg  ", "abcdg  ", "bcfg   ",  -- 0..4
		"acdfg  ", "acdefg ", "abc    ", "abcdefg", "abcdfg ",  -- 5..9
		others => "       ");                                     -- not BCD: blank

	-- Active-low "gfedcba" built from the list of lit segments.
	function pattern (lits : string) return std_logic_vector is
		constant ORDER : string(1 to 7) := "gfedcba";
		variable r : std_logic_vector(6 downto 0) := (others => '1');
	begin
		for i in lits'range loop
			for b in ORDER'range loop
				if lits(i) = ORDER(b) then
					r(7 - b) := '0';
				end if;
			end loop;
		end loop;
		return r;
	end function;
begin
	DUT : entity work.afficheur_7 port map (Ecompt => Ecompt, S => S);

	process
		variable errs : natural := 0;
	begin
		for d in 0 to 15 loop
			Ecompt <= std_logic_vector(to_unsigned(d, 4));
			wait for 10 ns;
			if S /= pattern(LIT(d)) then
				report "digit " & integer'image(d) & ": got " & to_str(S) &
				       ", expected " & to_str(pattern(LIT(d))) severity error;
				errs := errs + 1;
			end if;
		end loop;
		if errs = 0 then
			report "afficheur_7_tb: PASS (16/16 codes)";
		else
			report "afficheur_7_tb: FAIL (" & integer'image(errs) & " errors)" severity failure;
		end if;
		wait;
	end process;
end bench;
