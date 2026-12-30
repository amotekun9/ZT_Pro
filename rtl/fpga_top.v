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
    input   wire            biss_dat	,
	
    //fsmc接口
    input  wire       fsmc_ne_n,
    input  wire       fsmc_noe_n,
    input  wire       fsmc_nwe_n,
    input  wire 	[7:0] fsmc_addr,
    inout  wire 	[15:0] fsmc_data,
    output wire       fsmc_led
);

// 内部连线信号
//sys_ctrl
wire    [19:0]  data    ;   
wire    [5:0]   point   ;   
wire            seg_en  ;   
wire            sign    ;   

//sys_ctrl和biss_c_reader
wire 			cnt_clr	;
wire    [19:0]  read_angle_count;
wire    [19:0]  CRC_Right_count;
wire    [15:0]  current_angle;

//fsmc_slave
wire	[15:0]debug_read;
wire	[15:0]debug_send;
wire [15:0] reg_ctrl;

wire key1_pulse, key2_pulse, key3_pulse;

//uart_test
reg [7:0]  head;
reg [7:0]  send_data[8];
reg tx_flag;

parameter CLK_FRE=30'd25_000_000;	//500ms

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
//    .uart_rx			(uart_rx),
//    .uart_tx			(uart_tx),
    .read_angle_count   (read_angle_count),
    .CRC_Right_count    (CRC_Right_count),
    .current_angle      (current_angle)  // 连接新增信号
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

// 5.FMSC例化
fsmc_slave u_fsmc_slave (
//        .uart_rx	(uart_rx),
//    	.uart_tx	(uart_tx),   
    	.debug_read	(debug_read),
    	.debug_send	(debug_send),
    	.reg_ctrl (reg_ctrl),
    	.current_angle (current_angle),
        .ne_n  (fsmc_ne_n),
        .noe_n (fsmc_noe_n),
        .nwe_n (fsmc_nwe_n),
        .addr  (fsmc_addr),
        .data  (fsmc_data),
        .led   (fsmc_led),
        .sys_clk    (sys_clk ),   
    	.sys_rst_n  (sys_rst_n )
);

//6.LED测试
led_test led_test_inst(
.sys_clk    (sys_clk ),   
.sys_rst_n  (sys_rst_n ),   
.led		(led)
); 

//7.实例心跳
second	second_inst(sys_clk,sys_rst_n,CLK_FRE,sec);

//8.uart调试
uart_test uart_test_inst(
.sys_clk    (sys_clk ),
.sys_rst_n  (sys_rst_n ),
.head		(head),
.data0		(send_data[0]),
.data1		(send_data[1]),
.data2		(send_data[2]),
.data3		(send_data[3]),
.data4		(send_data[4]),
.data5		(send_data[5]),
.data6		(send_data[6]),
.data7		(send_data[7]),
.uart_rx	(uart_rx),
.uart_tx	(uart_tx),
.flag		(tx_flag)
);

always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        tx_flag      <= 1'b0;
        head         <= 8'h00;
        send_data[0] <= 0;
        send_data[1] <= 0;
        send_data[2] <= 0;
        send_data[3] <= 0;
        send_data[4] <= 0;
        send_data[5] <= 0;
        send_data[6] <= 0;
        send_data[7] <= 0;
    end else if (sec) begin
        tx_flag      <= 1'b1;
        head         <= 8'ha0;
        send_data[0] <= reg_ctrl/256;
        send_data[1] <= reg_ctrl%256;
        send_data[2] <= debug_read/256;
        send_data[3] <= debug_read%256;
        send_data[4] <= debug_send/256;
        send_data[5] <= debug_send%256;
        send_data[6] <= current_angle/256;
        send_data[7] <= current_angle%256;
    end else begin
        tx_flag <= 1'b0; // 单周期脉冲触发，无需依赖子模块握手信号清零
    end
end

endmodule
