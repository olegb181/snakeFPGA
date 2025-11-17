library ieee;
use ieee.std_logic_1164.all;

entity controller_tb is --тестбенч не имеет входных и выходных пинов
end entity;

architecture tb of controller_tb is

	signal clk				 : std_logic; -- тактовый сигнал
	signal RESET_switch		 : std_logic; --переключатель перезагрузки
	signal RED_switch 		 : std_logic; -- переключатель на красный
	signal GREEN_switch		 : std_logic; -- переключатель на зеленый
	signal BLUE_switch 		 : std_logic; -- переключатель на синий
	signal LCD_ON_SWITCH 	 : std_logic;
	signal LCD_ON         	 : std_logic;

	constant CLK_PERIOD 	 : time := 1 ms;  -- Период 1 мс
		
	signal RS 				 : std_logic; -- выбор команда или данные
	signal WR_n				 : std_logic; -- разрешение записи на дисплей -- ИЛИ ЭТО RD_n? Срабатывает на восходящем крае!!!
	signal CS_n 			 : std_logic; -- выбор микросхемы. Активирован когда равен 0
	signal DATA  			 : std_logic_vector(15 downto 0);  -- 16-битная шина
	signal RESET_n 			 : std_logic;


	
begin
	i_DUT : entity work.controller(arch)
		port map(
			RESET_switch=>RESET_switch,
			RED_switch=>RED_switch,
			GREEN_switch=>GREEN_switch,
			BLUE_switch=>BLUE_switch,
			RS=>RS,
			WR_n=>WR_n,
			CS_n=>CS_n,
			DATA=>DATA,
			RESET_n=>RESET_n,
			clk=>clk,
			LCD_ON_SWITCH=>LCD_ON_SWITCH,
			LCD_ON => LCD_ON
	);


 -- Процесс генерации тактового сигнала
    clk_process : process
    begin
        clk <= '0';
        wait for CLK_PERIOD/2;
        clk <= '1';
        wait for CLK_PERIOD/2;
    end process;



	process
	begin
		RESET_switch<='0';
		RED_switch<='0';
		GREEN_switch<='0';
		BLUE_switch<='0';
		LCD_ON_SWITCH<='0';
		wait for 100 ms;

		LCD_ON_SWITCH <= '1';
		
		wait for 1000 ms;
		
		RESET_switch<='1';
		
		wait for 200 ms;
		
		RESET_switch<='0';
		
		wait;
end process;
end tb;
