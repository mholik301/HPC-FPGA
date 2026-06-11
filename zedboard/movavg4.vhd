library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use IEEE.STD_LOGIC_ARITH.conv_std_logic_vector;

entity movavg4 is
  port (
	clk : in std_logic;
	rst : in std_logic;

	-- Adresna sabirnica
	port_id : in std_logic_vector(7 downto 0);

	-- Podatkovna sabirnica za pisanje u registar, spaja se na out_port od KCPSM6
	in_port : in std_logic_vector(7 downto 0);
	write_strobe : in std_logic;

	-- Podatkovna sabirnica za čitnaje iz registra, spaja se na in_port od KCPSM6
	out_port : out std_logic_vector(7 downto 0);
	read_strobe : in std_logic

  ) ;
end entity ; -- movavg4

architecture arch of movavg4 is -- Nadopunite opis arhitekture sklopa

	signal RES : std_logic_vector(9 downto 0) := "0000000000";
	
begin

	process (clk, rst, in_port, write_strobe)

		variable RDY : natural := 0;
		
		variable REG1, REG2, REG3, REG4 : natural :=0;
		
	begin
		if (clk'event and clk='1') then       -- CLK rising edge
			
			if (port_id="10") then
				RDY := 0;
				REG1 := 0;
				REG2 := 0;
				REG3 := 0;
				REG4 := 0;
				RES <= (others => '0');
				
			else
				if (write_strobe='1') then
					REG4 := REG3;
					REG3 := REG2;
					REG2 := REG1;
					REG1 := conv_integer(in_port);
					
					RDY := RDY + 1;
				end if;
				
				if (RDY < 4) then
					RES <= (others => '0');
				else
					RES <= conv_std_logic_vector(REG1+REG2+REG3+REG4, 10);
				end if;
				
			end if;
			
			out_port <= RES(9 downto 2);
			
		end if;
	end process;
	

end architecture arch;
