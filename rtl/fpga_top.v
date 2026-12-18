`timescale  1ns/1ns

module  fpga_top
(
    input   wire            sys_clk     ,   // 50MHz 时钟
    input   wire            sys_rst_n   ,   
    
    input   wire            key1        ,
    input   wire            key2        ,
    input   wire            key3        ,
    
	input   wire            uart_rx     ,
	output  wire            uart_tx     ,   
	
    output  wire            stcp        ,   
    output  wire            shcp        ,   
    output  wire            ds          ,   
    output  wire            oe          ,
    output  wire            led         ,
    
    // BiSS-C 接口
    output  wire            biss_clk    ,
    input   wire            biss_dat
);

// 内部连线信号
wire    [19:0]  data    ;   
wire    [5:0]   point   ;   
wire            seg_en  ;   
wire            sign    ;   

wire    [19:0]  read_angle_count;
wire    [19:0]  CRC_Right_count;
wire    [15:0]  current_angle;  // 新增连线

wire key1_pulse, key2_pulse, key3_pulse;
wire cnt_clr;

// 1. 三个按键消抖实例化
key_filter key1_filter (.sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .key_in(key1), .key_pulse(key1_pulse));
key_filter key2_filter (.sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .key_in(key2), .key_pulse(key2_pulse));
key_filter key3_filter (.sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .key_in(key3), .key_pulse(key3_pulse));

// 2. 核心控制与除法模块
sys_ctrl sys_ctrl_inst (
    .sys_clk            (sys_clk),
    .sys_rst_n          (sys_rst_n),
    .key1_pulse         (key1_pulse),
    .key2_pulse         (key2_pulse),
    .key3_pulse         (key3_pulse),
    .read_angle_count   (read_angle_count),
    .CRC_Right_count    (CRC_Right_count),
    .cnt_clr            (cnt_clr),
    .current_angle      (current_angle), // 连接新增信号
    .data               (data),
    .point              (point),
    .seg_en             (seg_en),
    .sign               (sign)
);

// 3. 始终采样 BiSS-C 模块 (后台死循环提取)
biss_c_reader biss_c_reader_inst (
    .sys_clk            (sys_clk),
    .sys_rst_n          (sys_rst_n),
    .cnt_clr            (cnt_clr),
    .biss_clk           (biss_clk),
    .biss_dat           (biss_dat),
    .read_angle_count   (read_angle_count),
    .CRC_Right_count    (CRC_Right_count),
    .current_angle      (current_angle),  // 连接新增信号
    .uart_rx			(uart_rx),
    .uart_tx			(uart_tx)
);

// 4. 野火的 595 动态扫描驱动模块 (维持原样直接例化)
seg_595_dynamic    seg_595_dynamic_inst (
    .sys_clk    (sys_clk   ),   
    .sys_rst_n  (sys_rst_n ),   
    .data       (data      ),   
    .point      (point     ),   // 控制百分比时的小数点显示
    .seg_en     (seg_en    ),   
    .sign       (sign      ),   
    .stcp       (stcp      ),   
    .shcp       (shcp      ),   
    .ds         (ds        ),   
    .oe         (oe        )    
);

//LED测试
led_test led_test_inst(
.sys_clk    (sys_clk ),   
.sys_rst_n  (sys_rst_n ),   
.led		(led)
); 



endmodule