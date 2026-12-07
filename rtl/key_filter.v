`timescale 1ns/1ns

module key_filter
#(
    parameter CNT_MAX = 20'd999_999 // 50MHz时钟下对应20ms
)
(
    input  wire sys_clk,
    input  wire sys_rst_n,
    input  wire key_in,
    output reg  key_pulse
);
    reg [19:0] cnt;
    reg key_reg;

    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            cnt <= 20'd0;
            key_reg <= 1'b1;
            key_pulse <= 1'b0;
        end else begin
            key_pulse <= 1'b0;
            if (key_in != key_reg) begin
                cnt <= cnt + 1'b1;
                if (cnt == CNT_MAX) begin
                    key_reg <= key_in;
                    if (key_in == 1'b0) // 按下时为低电平，触发脉冲
                        key_pulse <= 1'b1;
                    cnt <= 20'd0;
                end
            end else begin
                cnt <= 20'd0;
            end
        end
    end
endmodule