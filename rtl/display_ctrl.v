`timescale 1ns/1ns

module display_ctrl
#(
    parameter CNT_5S_MAX = 28'd249_999_999 // 50MHz 时钟下 5 秒的计数值
)
(
    input  wire        sys_clk,
    input  wire        sys_rst_n,
    
    input  wire [19:0] read_angle_count,
    input  wire [19:0] CRC_Right_count,

    output reg  [19:0] data,
    output wire [5:0]  point,
    output reg         seg_en,
    output wire        sign
);

    reg [27:0] cnt_5s;
    reg display_sel; // 0: 显示 read_angle_count, 1: 显示 CRC_Right_count

    assign point = 6'b000_000; // 不显示小数点
    assign sign  = 1'b0;       // 不显示负号

    // 5秒定时器
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (sys_rst_n == 1'b0) begin
            cnt_5s <= 28'd0;
            display_sel <= 1'b0;
        end else if (cnt_5s == CNT_5S_MAX) begin
            cnt_5s <= 28'd0;
            display_sel <= ~display_sel; // 5秒切换一次显示内容
        end else begin
            cnt_5s <= cnt_5s + 1'b1;
        end
    end

    // 数据选择多路复用器
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (sys_rst_n == 1'b0) begin
            data <= 20'd0;
            seg_en <= 1'b0;
        end else begin
            seg_en <= 1'b1; // 数码管常使能
            if (display_sel == 1'b0) begin
                data <= read_angle_count;
            end else begin
                data <= CRC_Right_count;
            end
        end
    end

endmodule