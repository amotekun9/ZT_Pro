`timescale 1ns / 1ps
//=============================================================================
// 模块名 : fsmc_slave
// 功  能 : STM32F407 FSMC(8位异步SRAM模式)从设备
// 寄存器 : 0 REG_CTRL  bit0 = LED
//          1 REG_DATA  读写数据(回环测试用)
//          2 REG_CNT   写计数器, 每发生一次写自动+1 (只读)
//          3 REG_ID    固定 0x005A (只读)
// 说  明 : 读 -> 组合逻辑三态输出
//          写 -> NWE 上升沿(写脉冲结束)锁存, 此时地址/数据均稳定
//=============================================================================
module fsmc_slave
(
    output reg	[15:0]debug_read,
    output reg	[15:0]debug_send, 
    output reg  [15:0] reg_ctrl,
    input  wire  [15:0] current_angle,  

	input  wire        sys_clk,         
    input  wire        sys_rst_n,
    
    input  wire       ne_n,     // FSMC_NE1  片选,  低有效
    input  wire       noe_n,    // FSMC_NOE  读选通, 低有效
    input  wire       nwe_n,    // FSMC_NWE  写选通, 低有效

    input  wire [7:0] addr,     // FSMC_A0~A7
    inout  wire [15:0] data,    // FSMC_D0 ~ D15, 双向
    output wire       led       // 开发板 LED
    
);

//------------------------------------------------------------------
// 内部寄存器
//------------------------------------------------------------------
//reg  [15:0] reg_ctrl;
reg  [15:0] reg_data;
reg  [15:0] reg_cnt;
reg  [15:0] rdata;               // 读数据多路选择结果

reg	noe_d;
reg	nwe_d;

initial begin
    reg_ctrl = 16'h00;
    reg_data = 16'h00;
    reg_cnt  = 16'h00;
end


//------------------------------------------------------------------
// 控制信号译码
//------------------------------------------------------------------
wire cs = ~ne_n;              // 片选有效
wire rd = cs & (~noe_n) & nwe_n;    // 读周期: CS=1, OE=0, WE=1

assign data = rd ? rdata : 16'hzz;

//------------------------------------------------------------------
// 读通道: 组合译码 + 三态驱动(仅读周期驱动总线!)
//------------------------------------------------------------------
always @(*) begin
    case (addr)
        8'd0:    rdata = reg_ctrl;
        8'd1:    rdata = reg_data;
        8'd2:    rdata = reg_cnt;
        8'd3:    rdata = 16'h0x005A;     // ID
        8'd4:    rdata = current_angle; 
        default: rdata = 8'h00;
    endcase
end


always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        debug_read <= 16'd0;
        debug_send <= 16'd0;
        noe_d  <= 1'b1;
        nwe_d <= 1'b1;
    end else begin
        noe_d <= noe_n;
        nwe_d <= nwe_n;
        if (!ne_n && noe_d && !noe_n)   // NOE 下降沿 = 一次读开始
            debug_read <= debug_read + 1'b1;
        if (!ne_n && nwe_d && !nwe_n)   // NOE 下降沿 = 一次读开始
            debug_send <= debug_send + 1'b1;
    end
end


assign led = reg_ctrl[0];
//------------------------------------------------------------------
// 写通道: NWE 上升沿锁存
//------------------------------------------------------------------
always @( posedge nwe_n) begin
    if (cs) begin
        reg_cnt <= reg_cnt + 1'b1;  // 任何写都计数
        case (addr)
        3'd0:    reg_ctrl <= data;
        3'd1:    reg_data <= data;
        default: ;          	// 其余地址忽略
    endcase
    end
end

endmodule
