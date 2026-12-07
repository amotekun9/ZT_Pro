`timescale 1ns/1ns

module sys_ctrl
#(
    parameter CNT_5S_MAX  = 28'd249_999_999 // 50MHz时钟 5s
)
(
    input  wire        sys_clk,
    input  wire        sys_rst_n,
    
    input  wire        key1_pulse,
    input  wire        key2_pulse,
    input  wire        key3_pulse,
    
    input  wire [19:0] read_angle_count,
    input  wire [19:0] CRC_Right_count,
    input  wire [15:0] current_angle,   // 新增接收最新角度
    
    output reg         cnt_clr,
    
    output reg  [19:0] data,
    output reg  [5:0]  point,
    output wire        seg_en,
    output wire        sign
);

    localparam S_IDLE         = 4'd0;
    localparam S_M1_COUNT     = 4'd1;  
    localparam S_M1_DISP      = 4'd2;  
    localparam S_M2_COUNT     = 4'd3;  
    localparam S_M2_DISP      = 4'd4;  
    localparam S_M3_COUNT     = 4'd5;  
    localparam S_M3_CALC      = 4'd6;  
    localparam S_M3_DISP      = 4'd7;  

    reg [3:0]  state;
    reg [27:0] timer_cnt;
    
    reg [19:0] snap_total_cnt;
    reg [19:0] snap_crc_cnt;

    reg [39:0] div_dividend; 
    reg [19:0] div_divisor;
    reg [19:0] div_quotient;
    reg [5:0]  div_step;

    assign sign  = 1'b0;
    assign seg_en = 1'b1;

    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            state <= S_IDLE;
            timer_cnt <= 28'd0;
            cnt_clr <= 1'b0;
            data <= 20'd0;
            point <= 6'b000_000;
            snap_total_cnt <= 20'd0;
            snap_crc_cnt <= 20'd0;
        end else begin
            cnt_clr <= 1'b0; 

            if (key1_pulse) begin
                state <= S_M1_COUNT;
                cnt_clr <= 1'b1; 
                timer_cnt <= 28'd0;
                point <= 6'b000_000;
            end else if (key2_pulse) begin
                state <= S_M2_COUNT;
                cnt_clr <= 1'b1;
                timer_cnt <= 28'd0;
                point <= 6'b000_000;
            end else if (key3_pulse) begin
                state <= S_M3_COUNT;
                cnt_clr <= 1'b1;
                timer_cnt <= 28'd0;
                point <= 6'b000_000;
            end else begin
                case (state)
                    S_IDLE: begin
                        // 功能变更：上电/空闲时，持续显示最新通过校验的角度
                        data <= {4'h0, current_angle};
                        point <= 6'b000_000;
                    end
                    
                    // ============ 模式 1: 采样总次数 ============
                    S_M1_COUNT: begin
                        data <= 20'd0; 
                        if (timer_cnt >= CNT_5S_MAX) begin
                            snap_total_cnt <= read_angle_count; 
                            state <= S_M1_DISP;
                        end else timer_cnt <= timer_cnt + 1'b1;
                    end
                    S_M1_DISP: data <= snap_total_cnt; 
                    
                    // ============ 模式 2: CRC成功次数 ============
                    S_M2_COUNT: begin
                        data <= 20'd0; 
                        if (timer_cnt >= CNT_5S_MAX) begin
                            snap_crc_cnt <= CRC_Right_count; 
                            state <= S_M2_DISP;
                        end else timer_cnt <= timer_cnt + 1'b1;
                    end
                    S_M2_DISP: data <= snap_crc_cnt; 

                    // ============ 模式 3: 成功率计算 ============
                    S_M3_COUNT: begin
                        data <= 20'd0; 
                        if (timer_cnt >= CNT_5S_MAX) begin
                            snap_total_cnt <= read_angle_count;
                            snap_crc_cnt <= CRC_Right_count;
                            
                            div_dividend <= {20'd0, CRC_Right_count} * 40'd10000;
                            div_divisor <= read_angle_count;
                            div_quotient <= 20'd0;
                            div_step <= 6'd39; 
                            
                            state <= S_M3_CALC;
                        end else timer_cnt <= timer_cnt + 1'b1;
                    end
                    
                    S_M3_CALC: begin
                        if (snap_total_cnt == 0) begin 
                            div_quotient <= 20'd0;
                            state <= S_M3_DISP;
                        end else begin
                            if (div_dividend >= ({20'd0, div_divisor} << div_step)) begin
                                div_dividend <= div_dividend - ({20'd0, div_divisor} << div_step);
                                div_quotient[div_step] <= 1'b1;
                            end else begin
                                div_quotient[div_step] <= 1'b0;
                            end
                            
                            if (div_step == 0) state <= S_M3_DISP;
                            else div_step <= div_step - 1'b1;
                        end
                    end
                    
                    S_M3_DISP: begin
                        data <= div_quotient; 
                        point <= 6'b000_100;  
                    end
                    
                    default: state <= S_IDLE;
                endcase
            end
        end
    end
endmodule