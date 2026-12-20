-----------------------------------------------------------------
-- afficheur_7: BCD digit -> 7-segment pattern.
-- Purely combinational. Output bits are "gfedcba", ACTIVE LOW
-- (0 = segment lit), as on the common-anode displays of Altera
-- dev boards. Codes 10..15 are not BCD: the display is blanked.
-----------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity afficheur_7 is
	port (Ecompt : in  std_logic_vector (3 downto 0);
	      S      : out std_logic_vector (6 downto 0)
	      );
end afficheur_7;

architecture arch of afficheur_7 is
begin
	with Ecompt select S <=
		"1000000" when "0000",  -- 0
		"1111001" when "0001",  -- 1
		"0100100" when "0010",  -- 2
		"0110000" when "0011",  -- 3
		"0011001" when "0100",  -- 4
		"0010010" when "0101",  -- 5
		"0000010" when "0110",  -- 6
		"1111000" when "0111",  -- 7
		"0000000" when "1000",  -- 8
		"0010000" when "1001",  -- 9
		"1111111" when others;  -- blank
end arch;
