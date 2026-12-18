module led_test
#(
    parameter cnt_max = 30'd49_999_999 // 50MHz时钟下对应20ms
)
(
    input  wire sys_clk,
    input  wire sys_rst_n,
    output reg led
);

reg [29:0] cnt;

always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        cnt         <= 30'd0;
        led <= 1'b1;
    end else if (cnt == cnt_max) begin
        cnt         <= 30'd0;
        led <= ~led;
    end else begin
        cnt <= cnt + 30'd1;
    end
end

endmodule