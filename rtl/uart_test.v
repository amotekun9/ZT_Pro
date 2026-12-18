module uart_test(
	input  wire       sys_clk,
	input  wire       sys_rst_n,
	input  wire [7:0] head,
	input  wire [7:0] data0,
	input  wire [7:0] data1,
	input  wire [7:0] data2,
	input  wire [7:0] data3,
	input  wire [7:0] data4,
	input  wire [7:0] data5,
	input  wire [7:0] data6,
	input  wire [7:0] data7,
	input  wire       uart_rx,
	output wire       uart_tx,
	input  wire       flag
);

parameter  CLK_FRE = 50; // MHz
localparam IDLE    = 4'd0;
localparam SEND    = 4'd1;

reg  [7:0] tx_data;
reg  [7:0] tx_str;
reg  [7:0] tx_cnt;
wire [7:0] rx_data;
wire       rx_data_valid;
wire       rx_data_ready;
wire       uart_tx_ready;
reg  [3:0] state;
reg        tx_data_valid;

assign rx_data_ready = 1'b1;

always @(posedge sys_clk or negedge sys_rst_n) begin
	if (!sys_rst_n) begin
		tx_data       <= 8'd0;
		state         <= IDLE;
		tx_cnt        <= 8'd0;
		tx_data_valid <= 1'b0;
	end else begin
		case (state)
			IDLE: begin
				tx_cnt        <= 8'd0;
				tx_data_valid <= 1'b0;
				if (flag) begin
					state <= SEND;
				end
			end

			SEND: begin
				if (!tx_data_valid) begin
					tx_data       <= tx_str;
					tx_data_valid <= 1'b1;
				end else if (tx_data_valid && uart_tx_ready) begin
					if (tx_cnt < 8'd8) begin
						tx_cnt        <= tx_cnt + 8'd1;
						tx_data_valid <= 1'b0;
					end else begin
						tx_cnt        <= 8'd0;
						tx_data_valid <= 1'b0;
						state         <= IDLE;
					end
				end
			end

			default: begin
				state         <= IDLE;
				tx_cnt        <= 8'd0;
				tx_data_valid <= 1'b0;
			end
		endcase
	end
end

always @(*) begin
	case (tx_cnt)
		8'd0:    tx_str = head;
		8'd1:    tx_str = data0;
		8'd2:    tx_str = data1;
		8'd3:    tx_str = data2;
		8'd4:    tx_str = data3;
		8'd5:    tx_str = data4;
		8'd6:    tx_str = data5;
		8'd7:    tx_str = data6;
		8'd8:    tx_str = data7;
		8'd9:    tx_str = "N";
		8'd10:   tx_str = "X";
		8'd11:   tx_str = "\r";
		8'd12:   tx_str = "\n";
		default: tx_str = 8'd0;
	endcase
end

uart_rx #(
	.CLK_FRE(CLK_FRE),
	.BAUD_RATE(115200)
) uart_rx_inst (
	.sys_clk       (sys_clk),
	.sys_rst_n     (sys_rst_n),
	.rx_data       (rx_data),
	.rx_data_valid (rx_data_valid),
	.rx_data_ready (rx_data_ready),
	.rx_pin        (uart_rx)
);

uart_tx #(
	.CLK_FRE(CLK_FRE),
	.BAUD_RATE(115200)
) uart_tx_inst (
	.sys_clk       (sys_clk),
	.sys_rst_n     (sys_rst_n),
	.tx_data       (tx_data),
	.tx_data_valid (tx_data_valid),
	.tx_data_ready (uart_tx_ready),
	.tx_pin        (uart_tx)
);

endmodule