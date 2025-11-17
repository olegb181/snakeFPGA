library ieee;
use ieee.std_logic_1164.all;

entity controller is
	port (
		CLK          	: in  std_logic;                                         -- тактовый сигнал
		
		RESET_switch 	: in  std_logic;                                         -- переключатель перезагрузки
		LCD_ON_SWITCH	: in  std_logic;										 -- Включить экран
		BUFF_READY		: in  std_logic;
		DATA_IN			: in  std_logic_vector(15 downto 0);

		RS           	: out std_logic					 	:= '1';              -- выбор команда или данные (команда 0 данные 1)
		WR_n         	: out std_logic						:= '0';              -- разрешение записи на дисплей -- ИЛИ ЭТО RD_n? Срабатывает на восходящем крае!!!
		CS_n         	: out std_logic                     := '1';              -- выбор микросхемы. Активирован когда равен 0
		DATA         	: out std_logic_vector(15 downto 0) := x"0000"; 		 -- 16-битная шина
		RESET_n      	: out std_logic  					:= '1';			 	 -- предположительно очищает память экрана GRAM. Активен когда 0
		RD_n			: out std_logic					 	:= '1';				 -- мы не считываем данные, но сигнал WR_n должен быть '1' чтобы записывались команды
		LCD_ON			: out std_logic					 	:= '1';
		PREC_READY		: out std_logic						:= '0'

	);
end controller;

architecture arch of controller is



	-- size 
	constant MAX_X      : integer                      		:= 50;               -- 239;
	constant MAX_Y      : integer                       	:= 50;               -- 319;
	
	constant WAIT_RESET : integer							:= 120;               -- 120 мс при периоде 1 мс будет 120 тактовый
	constant WAIT_USUAL : integer							:= 20;				  -- нельзя выставлять таким же как WAIT_RESET
	constant WAIT_DATA  : integer							:= 10;
	
	-- counter
	signal i 			: integer 			 				:= 0;
	signal reset_prev 	: std_logic 						:= '0';
	signal color_switches : std_logic_vector(2 downto 0) := (others => '0');
	
	-- state machine
	type state_type is (software_reset_st, sleep_out_st, display_on_st, mamory_access_st, mamory_access_Dst,
	pixel_format_st, pixel_format_Dst, set_colomn_st, set_colomn_DstSTARTH, set_colomn_DstSTARTL, set_colomn_DstENDH, set_colomn_DstENDL,
	set_page_st, set_page_DstSTARTH, set_page_DstSTARTL, set_page_DstENDH, set_page_DstENDL, cs_off, cs_on, write_data_st, write_data_take, write_data_send	);
	
	signal state 		: state_type					 	:= software_reset_st;
	-- signals
	signal x            	: integer							:= 0;
	signal y          	    : integer							:= 0;
	
	
		
		
	procedure wait_cycles(
        signal i 				: inout integer;
        constant cycles_to_wait : in integer;
		signal state            : out state_type;
        constant nextstate 		: in state_type;
		signal WR_n				: out std_logic


    ) is
    begin
        if i = cycles_to_wait then
			i <= 0;
		    state <= nextstate;
        else
			i <= i + 1;
        end if;
		if (i = cycles_to_wait / 2 ) then
			WR_n <= '1';
		else 
			WR_n <= '0';
		end if;
    end procedure;
	
		
	begin
	LCD_ON <= LCD_ON_SWITCH;

	
	process (CLK, RESET_switch)
	begin
		if (RESET_switch = '1' and reset_prev = '0') then	--реализация сброса в изначальное положение
			DATA <= x"0001";  
			RS <= '0';
			RESET_n <= '0';
			reset_prev <= '1';
			state <= software_reset_st;
	
		elsif rising_edge(CLK) then
			case state is
				--//ПЕРВОНАЧАЛЬНАЯ НАСТРОЙКА//--								 
				when software_reset_st 	=>
					RESET_n <= '1';
					CS_n <= '0';
					DATA <= x"0001";  
					RS <= '0';
					wait_cycles(i, WAIT_RESET, state, sleep_out_st, WR_n);
					
				when sleep_out_st		=>
					reset_prev <= '0';
					DATA <= x"0011";  
					RS <= '0';
					wait_cycles(i, WAIT_RESET, state, display_on_st, WR_n);
					
				when display_on_st 		=>
					DATA <= x"0029";  
					RS <= '0';
					wait_cycles(i, WAIT_RESET, state, mamory_access_st, WR_n);
				
				when mamory_access_st	=>
					DATA <= x"0036"; 
					RS <= '0';
					wait_cycles(i, WAIT_USUAL, state, mamory_access_Dst, WR_n);
					
				when mamory_access_Dst	=>
					DATA <= x"0000";  
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, pixel_format_st, WR_n);
				
				when pixel_format_st	=>
					DATA <= x"003A";  
					RS <= '0';
					wait_cycles(i, WAIT_USUAL, state, pixel_format_Dst, WR_n);
					
				when pixel_format_Dst	=> 
					DATA <= x"0055";  
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, set_colomn_st, WR_n);
				
				--//ВЫБОР ПЛАТЫ//--	
				when cs_on =>
					CS_n <= '0';
					wait_cycles(i, WAIT_USUAL, state, set_colomn_st, WR_n);
					
				--//ЗАПИСЬ ЦВЕТА//--
				--выбор столбца
				when set_colomn_st			=>
					--ON_frame <= '1';
					DATA <= x"002A";  
					RS <= '0';
					wait_cycles(i, WAIT_USUAL, state, set_colomn_DstSTARTH, WR_n);
					
				when set_colomn_DstSTARTH	=>
					DATA <= x"0000";  
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, set_colomn_DstSTARTL, WR_n);
					
				when set_colomn_DstSTARTL	=>
					DATA <= x"0000"; 
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, set_colomn_DstENDH, WR_n);
					
				when set_colomn_DstENDH		=>
					DATA <= x"0000"; 
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, set_colomn_DstENDL, WR_n);
					
				when set_colomn_DstENDL		=>
					DATA <= x"0031"; 
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, set_page_st, WR_n);
					
				--выбор строки
				when set_page_st		=>
					DATA <= x"002B";  
					RS <= '0';
					wait_cycles(i, WAIT_USUAL, state, set_page_DstSTARTH, WR_n);
					
				when set_page_DstSTARTH	=>
					DATA <= x"0000";  
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, set_page_DstSTARTL, WR_n);
					
				when set_page_DstSTARTL	=>
					DATA <= x"0000"; 
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, set_page_DstENDH, WR_n);
					
				when set_page_DstENDH		=>
					DATA <= x"0000"; 
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, set_page_DstENDL, WR_n);
					
				when set_page_DstENDL		=>
					DATA <= x"0031";  
					RS <= '1';
					wait_cycles(i, WAIT_USUAL, state, write_data_st, WR_n);
					--ON_frame <= '0';
				--отправка данных
				when write_data_st		=>
					DATA <= x"002C";  
					RS <= '0';
					x <= 0;
					y <= 0;
					wait_cycles(i, WAIT_USUAL, state, write_data_take, WR_n);
					
					
					----
				when write_data_take	=>
					DATA 	  <= DATA_IN;	
					RS 		  <= '1';
					PREC_READY<= '0';
					if BUFF_READY = '1' then
						wait_cycles(i, WAIT_DATA, state, write_data_send, WR_n);
					end if;
				
				when write_data_send 	=>
					PREC_READY<= '1';
					if x = (MAX_X-1) then
						y 	   <= y + 1;
						x 	   <= 0;
						if y = (MAX_Y-1) then
							y  <= 0;
							state <= cs_off;
						else
							y  <= y + 1;
							state <= write_data_take;
						end if;
					else 
						x	   <= x + 1;
						state <= write_data_take;
					end if;

				when cs_off =>
					PREC_READY<= '0';
					CS_n <= '1';
					wait_cycles(i, WAIT_USUAL, state, cs_on, WR_n);
					
			end case;
		end if;			
	end process;
end arch;