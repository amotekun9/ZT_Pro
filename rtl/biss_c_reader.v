`timescale 1ns / 1ps

module biss_c_reader (
    input  wire        sys_clk,          // 50MHz 系统时钟
    input  wire        sys_rst_n,
    input  wire        cnt_clr,          // 按键触发清零

    output reg         biss_clk,       
    input  wire        biss_dat,         
//    input   wire            uart_rx     ,
//	output  wire            uart_tx     ,   
    output reg [19:0]  read_angle_count,
    output reg [19:0]  CRC_Right_count,
    
    output reg [15:0]  current_angle     // 新增：实时正确角度输出
);

//parameter CLK_FRE=30'd50_000_00;	//100ms
//second      second_inst(sys_clk,sys_rst_n,CLK_FRE,sec);

//reg [7:0]  head;
//reg [7:0]  send_data[8];
//reg tx_flag;

//uart_test uart_test_inst(
//.sys_clk    (sys_clk ),
//.sys_rst_n  (sys_rst_n ),
//.head		(head),
//.data0		(send_data[0]),
//.data1		(send_data[1]),
//.data2		(send_data[2]),
//.data3		(send_data[3]),
//.data4		(send_data[4]),
//.data5		(send_data[5]),
//.data6		(send_data[6]),
//.data7		(send_data[7]),
//.uart_rx	(uart_rx),
//.uart_tx	(uart_tx),
//.flag		(tx_flag)
//);


// ==========================================
// 核心调整 1: 降低 BiSS 驱动时钟频率到 1MHz
// 50MHz / 1MHz = 50个周期。半周期为 25个周期。
// 这完美匹配了单片机 GPIO 翻转的物理速度，消除线缆延迟误码。
// ==========================================
localparam DELAY_HALF = 5'd24; 

// 异步信号同步，防止亚稳态
reg dat_sync_0, dat_sync_1;
always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        dat_sync_0 <= 1'b1;
        dat_sync_1 <= 1'b1;
    end else begin
        dat_sync_0 <= biss_dat;
        dat_sync_1 <= dat_sync_0;
    end
end

localparam IDLE            = 4'd0;
localparam CLK_LOW         = 4'd1;
localparam CLK_HIGH        = 4'd2;
localparam CLK_LOW_LAST    = 4'd3; 
localparam ALIGN_FRAME     = 4'd4; 
localparam CALC_CRC        = 4'd5;
localparam WAIT_HIGH       = 4'd6;
localparam WAIT_NEXT_FRAME = 4'd7; 

reg [3:0]  state;
reg [5:0]  bit_cnt;         

// ==========================================
// 核心调整 2: 扩大过采样窗口到 40 位
// ==========================================
reg [39:0] shift_reg;       
reg [23:0] aligned_frame;   

reg [4:0]  delay_cnt;       
reg [11:0] timeout_cnt;     
reg [15:0] delay_next_cnt;  

wire [17:0] core_data    = aligned_frame[23:6];
wire [5:0]  received_crc = aligned_frame[5:0];
reg  [5:0]  calc_crc;
reg  [4:0]  crc_step;

always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n) begin
        state            <= IDLE;
        biss_clk         <= 1'b1;
        read_angle_count <= 20'd0;
        CRC_Right_count  <= 20'd0;
        current_angle    <= 16'd0;
        bit_cnt          <= 6'd0;
        delay_cnt        <= 5'd0;
        timeout_cnt      <= 12'd0;
        delay_next_cnt   <= 16'd0;
        shift_reg        <= 40'd0;
        aligned_frame    <= 24'd0;
    end else if (cnt_clr) begin
        read_angle_count <= 20'd0;
        CRC_Right_count  <= 20'd0;
        state            <= IDLE;
        biss_clk         <= 1'b1;
    end else begin
        case (state)
            IDLE: begin
                biss_clk  <= 1'b1;
                delay_cnt <= 5'd0;
                bit_cnt   <= 6'd0;
                shift_reg <= 40'd0;
                state     <= CLK_LOW; 
            end

            CLK_LOW: begin
                biss_clk <= 1'b0;
                if (delay_cnt >= DELAY_HALF) begin 
                    delay_cnt <= 5'd0;
                    state     <= CLK_HIGH;
                end else delay_cnt <= delay_cnt + 1'b1;
            end

            CLK_HIGH: begin
                biss_clk <= 1'b1;
                if (delay_cnt >= DELAY_HALF) begin 
                    delay_cnt <= 5'd0;
                    shift_reg <= {shift_reg[38:0], dat_sync_1}; 
                    
                    // 强制采集 40 次，彻底覆盖各种毛刺和 Ack 延长
                    if (bit_cnt == 6'd39) state <= CLK_LOW_LAST; 
                    else begin
                        bit_cnt <= bit_cnt + 1'b1;
                        state   <= CLK_LOW;
                    end
                end else delay_cnt <= delay_cnt + 1'b1;
            end

            CLK_LOW_LAST: begin
                biss_clk <= 1'b0;
                if (delay_cnt >= DELAY_HALF) begin 
                    delay_cnt <= 5'd0;
                    biss_clk  <= 1'b1;       
                    state     <= ALIGN_FRAME;
                end else delay_cnt <= delay_cnt + 1'b1;
            end

            ALIGN_FRAME: begin
                // 超级宽容窗口：在 40 位数据中滑动寻找唯一的 3'b010 (Ack, Start, CDS) 头
                if   (shift_reg[39:37] == 3'b010) aligned_frame <= shift_reg[36:13];
                else if (shift_reg[38:36] == 3'b010) aligned_frame <= shift_reg[35:12];
                else if (shift_reg[37:35] == 3'b010) aligned_frame <= shift_reg[34:11];
                else if (shift_reg[36:34] == 3'b010) aligned_frame <= shift_reg[33:10];
                else if (shift_reg[35:33] == 3'b010) aligned_frame <= shift_reg[32:9];
                else if (shift_reg[34:32] == 3'b010) aligned_frame <= shift_reg[31:8];
                else if (shift_reg[33:31] == 3'b010) aligned_frame <= shift_reg[30:7];
                else if (shift_reg[32:30] == 3'b010) aligned_frame <= shift_reg[29:6];
                else if (shift_reg[31:29] == 3'b010) aligned_frame <= shift_reg[28:5];
                else if (shift_reg[30:28] == 3'b010) aligned_frame <= shift_reg[27:4];
                else if (shift_reg[29:27] == 3'b010) aligned_frame <= shift_reg[26:3];
                else if (shift_reg[28:26] == 3'b010) aligned_frame <= shift_reg[25:2];
                else if (shift_reg[27:25] == 3'b010) aligned_frame <= shift_reg[24:1];
                else if (shift_reg[26:24] == 3'b010) aligned_frame <= shift_reg[23:0];
                else aligned_frame <= 24'd0; 
                
                state <= CALC_CRC;
                crc_step <= 5'd17;
                calc_crc <= 6'd0;
            end

            CALC_CRC: begin
                biss_clk <= 1'b1;
                if (crc_step <= 17) begin
                    if (calc_crc[5] ^ core_data[crc_step])
                        calc_crc <= {calc_crc[4:0], 1'b0} ^ 6'h03;
                    else
                        calc_crc <= {calc_crc[4:0], 1'b0};

                    if (crc_step == 0) begin
                        state       <= WAIT_HIGH;
                        timeout_cnt <= 12'd0;
                        if (read_angle_count < 20'd999_999)
                            read_angle_count <= read_angle_count + 1'b1;
                    end else crc_step <= crc_step - 1'b1;
                end
            end

            WAIT_HIGH: begin
                biss_clk <= 1'b1;
                if (timeout_cnt == 0) begin
                    if ((received_crc == (~calc_crc & 6'h3F)) && (aligned_frame != 24'd0)) begin
                        if (CRC_Right_count < 20'd999_999)
                            CRC_Right_count <= CRC_Right_count + 1'b1;
                            // 校验成功，提取18位数据的高16位作为角度更新显示
                        	current_angle <= aligned_frame[23:8];
                    end
                end
                
                // 放宽超时检测限制到 40us (2000个周期)
                if (dat_sync_1 == 1'b1 || timeout_cnt >= 12'd2000) begin
                    state <= WAIT_NEXT_FRAME; 
                    delay_next_cnt <= 16'd0;
                end else timeout_cnt <= timeout_cnt + 1'b1;
            end
            
            WAIT_NEXT_FRAME: begin
                biss_clk <= 1'b1;
                // 20us 强制帧间隔，满足单片机读取特性的安全余量
                if (delay_next_cnt >= 16'd1000) begin 
                    state <= IDLE;
                end else delay_next_cnt <= delay_next_cnt + 1'b1;
            end

            default: state <= IDLE;
        endcase
    end
end

//always @(posedge sys_clk or negedge sys_rst_n) begin
//    if (!sys_rst_n) begin
//        tx_flag      <= 1'b0;
//        head         <= 8'h00;
//        send_data[1] <= 8'd0;
//        send_data[0] <= 8'd0;
//    end else if (sec) begin
//        tx_flag      <= 1'b1;
//        head         <= 8'ha0;
//        send_data[0] <= read_angle_count/65536;
//        send_data[1] <= read_angle_count/256;
//        send_data[2] <= read_angle_count%256;
//        send_data[3] <= CRC_Right_count/65536;
//        send_data[4] <= CRC_Right_count/256;
//        send_data[5] <= CRC_Right_count%256;
//        send_data[6] <= current_angle/256;
//        send_data[7] <= current_angle%256;
//    end else begin
//        tx_flag <= 1'b0; // 单周期脉冲触发，无需依赖子模块握手信号清零
//    end
//end

endmodule
