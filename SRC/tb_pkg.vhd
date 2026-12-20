-----------------------------------------------------------------
-- tb_pkg: helpers shared by the testbenches (simulation only).
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

package tb_pkg is
	function to_str (v : std_logic_vector) return string;
	-- Reverse of afficheur_7: active-low "gfedcba" -> 0..9, 15 for blank, -1 if invalid.
	function seg_to_digit (seg : std_logic_vector(6 downto 0)) return integer;
end package;

package body tb_pkg is
	function to_str (v : std_logic_vector) return string is
		variable r : string(1 to v'length);
		variable k : positive := 1;
	begin
		for i in v'range loop
			r(k) := std_logic'image(v(i))(2);
			k := k + 1;
		end loop;
		return r;
	end function;

	function seg_to_digit (seg : std_logic_vector(6 downto 0)) return integer is
	begin
		case seg is
			when "1000000" => return 0;
			when "1111001" => return 1;
			when "0100100" => return 2;
			when "0110000" => return 3;
			when "0011001" => return 4;
			when "0010010" => return 5;
			when "0000010" => return 6;
			when "1111000" => return 7;
			when "0000000" => return 8;
			when "0010000" => return 9;
			when "1111111" => return 15;
			when others    => return -1;
		end case;
	end function;
end package body;
