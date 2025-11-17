library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity frameb is
	port (
		CLK          	: in  std_logic;                                         -- тактовый сигнал
		
		PREC_READY 		: in  std_logic;										 -- сигнал готовности precontroller к приему цвета пикселя DATA_IN
		BUTTON_right	: in  std_logic;										 -- сигнал поворота направо
		BUTTON_left		: in  std_logic;										 -- сигнал поворота налево

		RESET_switch 	: in  std_logic;                                         -- переключатель перезагрузки		
		RED_switch  	: in  std_logic;                                         -- переключатель на красный
		GREEN_switch 	: in  std_logic;                                         -- переключатель на зеленый
		BLUE_switch  	: in  std_logic;                                         -- переключатель на синий

		BUFF_READY      : out std_logic;										 -- сигнал готовности precontroller передать новый цвет пикселя DATA_IN
		DATA_IN	        : out std_logic_vector(15 downto 0) := x"0000" 		 	 -- 16-битная шина, передающая цвет пикселя из framebuffer в precontroller 
	);
end frameb;

architecture arch of frameb is
	-- colors
	constant RED       : std_logic_vector(15 downto 0) := "1111100000000000";
	constant GREEN     : std_logic_vector(15 downto 0) := "0000011111100000";
	constant BLUE      : std_logic_vector(15 downto 0) := "0000000000011111";
	constant BROWN     : std_logic_vector(15 downto 0) := "1111111111100000";
	constant PURPLE    : std_logic_vector(15 downto 0) := "1111100000011111";
	constant TURQUOISE : std_logic_vector(15 downto 0) := "0000011111111111";
	constant WHITE     : std_logic_vector(15 downto 0) := "1111111111111111";
	constant BLACK	   : std_logic_vector(15 downto 0) := "0000000000000000";

	-- size
	constant MAX_X      	: integer                      		:= 50;          		  -- 239;
	constant MAX_Y      	: integer                       	:= 50;            		  -- 319;
	constant LONG			: integer     						:= 7;					  -- длина змейки	
	
	-- start position
	constant XS0			: integer							:= 25;
	constant YS0			: integer							:= 25;
	
	--time
	constant WAIT_CYCLES	: integer							:= 20000000;
	constant WAIT_BUTTON	: integer							:= 30000000;
	
	-- colors of pixel array
	type array_2d is array (0 to MAX_X-1, 0 to MAX_Y-1) of std_logic; -- объявление двумерного массива - фрейм буффера, в котором 1 - пиксель окрашен цветом color, 0 - BLACK
	signal pixels : array_2d; 
	signal color_switches : std_logic_vector(2 downto 0) := (others => '0');			  -- вектор, определяющий цвет, нажатый на свичах
	
	type array_coordinate is array (0 to LONG) of natural;
	signal x_memory : array_coordinate;
	signal y_memory : array_coordinate;

	-- coordinates (для вывода)
	signal x            	: integer							:= 0;
	signal y          	    : integer							:= 0;
	-- начало змейки
	signal xs				: integer							:= XS0; 
	signal ys				: integer							:= YS0;
	-- конец змейки
	signal xs_end			: integer							:= XS0;		-- конец змейки определяется пробеганием по всем ненулевым пикселям от головы к концу
	signal ys_end			: integer							:= YS0;		-- для этого нужно 2 пары координат ху
	signal xs_end_memory	: integer							:= XS0;
	signal ys_end_memory	: integer							:= YS0;
	signal long_snake_real	: integer							:= 0;		-- память, дающая понять что пока что реальная длина змейки меньше ожидаемой и ее чистить не надо
	
	-- counter of cycles
	signal i 				: integer							:= 0;
	signal waiter_button    : integer							:= 0;
	signal long_curent		: integer							:= 0;
	
	signal restart			: std_logic							:= '0';

	
	type state_transfer_type is (data_trancfer, coordinate_offset, putting_data);		--состояния отправки данных
	signal state_transfer 	: state_transfer_type				:= putting_data;
	
	type state_snake_type is (right, down, left, up);
	signal state_snake      : state_snake_type					:= right;

	begin
	
	process (CLK, RESET_switch)
	begin

		if (restart = '1') then
			pixels <= (others => (others => '0'));
			state_snake <= right;
			xs     <= XS0;
			ys	   <=YS0;
			i      <= 0;
			waiter_button <= 0;
			restart <= RESET_switch;
			
		elsif rising_edge(CLK) then
			restart <= RESET_switch;  -- это здесь чтобы хорошо отработал сброс при столкновении с самим сабой, отставание на период при сбросе через switch не важно
			
			----нахождение хвоста   -- изменить логику на запись в память конкретных координат
			if (long_curent < LONG) then
				long_curent <= long_curent + 1;
				if (pixels(xs_end-1, ys_end) = '1' and (xs_end-1) /= xs_end_memory)  then
					xs_end_memory <= xs_end;
					xs_end 		  <= xs_end-1;
				elsif (pixels(xs_end+1, ys_end) = '1' and (xs_end+1) /= xs_end_memory) then
					xs_end_memory <= xs_end;
					xs_end 		  <= xs_end+1;
				elsif (pixels(xs_end, ys_end-1) = '1' and (ys_end-1) /= ys_end_memory) then
					ys_end_memory <= ys_end;
					ys_end 		  <= ys_end-1;
				elsif (pixels(xs_end, ys_end+1) = '1' and (ys_end+1) /= ys_end_memory) then
					ys_end_memory <= ys_end;
					ys_end 		  <= ys_end+1;
				end if;
			end if;
			----поворот змейки
			if (waiter_button = WAIT_BUTTON) then
				
				if (BUTTON_left = '0') then
					case state_snake is
						when right => 
							state_snake <= up;
						when up =>
							state_snake <= left;
						when left =>
							state_snake <= down;
						when down =>
							state_snake <= right;
					end case;
					waiter_button <= 0;
					
				elsif (BUTTON_right = '0') then
					case state_snake is
						when right => 
							state_snake <= down;
						when down =>
							state_snake <= left;
						when left =>
							state_snake <= up;
						when up =>
							state_snake <= right;
					end case;
					waiter_button <= 0;
				end if;
			else
				waiter_button <= waiter_button + 1;
			end if;
			
			----ход змейки
			if (i = WAIT_CYCLES) then
				i <= 0;
				pixels(xs_end, ys_end) <= '0';	--удаление хвоста
				
				if (pixels(xs,ys) = '1') then	-- проверка на столкновение
					restart 	  <= '1';
				else
					pixels(xs,ys) <= '1';		-- покраска
				end if;
				
				case state_snake is				--движение по прямой с проверкой на столкновение со стенкой и выход с другой стороны экрана в случае столкновенияы
					when right =>
						if (xs = MAX_X-1) then
							xs <= 0;
						else 
							xs <= xs + 1;
						end if;
					when left =>
						if (xs = 0) then
							xs <= MAX_X-1;
						else 
							xs <= xs - 1;
							end if;
					when down =>
						if (ys = MAX_Y-1) then
							ys <= 0;
						else 
							ys <= ys + 1;
							end if;
					when up =>
						if (ys = 0) then
							ys <= MAX_Y-1;
						else 
							ys <= ys - 1;
						end if;
				end case;
			else
				i <= i+1;
			end if;
		
		end if;
	end process;
	
	process (CLK, RESET_switch)
	begin
		if RESET_switch = '1' then
			
			x 			   <= 0;
			y 			   <= 0;
			DATA_IN 	   <= x"0000";
			BUFF_READY 	   <= '0';
			state_transfer <= putting_data;

			
		elsif(rising_edge(CLK)) then
			-- закрашивание рамки (квадрата) со стороной 40 пикс размещал тут, и все работало

			case state_transfer is
			
				when data_trancfer =>									-- когда преконтроллер забирает данные мы переходим в следующее состояние, до тех пор ожидаем
					BUFF_READY <= '1';
					if PREC_READY = '1' then							
						state_transfer   <= coordinate_offset;
					end if;
				
				when coordinate_offset =>								-- перевести счетчики на следующую ячейку (пиксель)
					BUFF_READY <= '0';
					if x = (MAX_X-1) then
						y 	   <= y + 1;
						x 	   <= 0;
						if y = (MAX_Y-1) then
							y  <= 0;
						else
							y  <= y + 1;
						end if;
					else 
						x	   <= x + 1;
					end if;
					state_transfer <= putting_data;
					color_switches <= (RED_switch & GREEN_switch & BLUE_switch);
				
				when putting_data =>									-- выставить на шину DATA_IN данные из ячейки pixels(x)(y)
					if pixels(x, y) = '1' then
						case (color_switches) is
							when "111" =>
								DATA_IN <= WHITE;
							when "110" =>
								DATA_IN <= BROWN;
							when "101" =>
								DATA_IN <= PURPLE;
							when "011" =>
								DATA_IN <= TURQUOISE;
							when "100" =>
								DATA_IN <= RED;
							when "010" =>
								DATA_IN <= GREEN;
							when "001" =>
								DATA_IN <= BLUE;
							when others =>
								DATA_IN <= BLACK;
						end case;
					else 
						DATA_IN <= BLACK;
					end if;
					state_transfer <= data_trancfer;
			end case;
		end if;
	end process;
end arch;
			
		
	