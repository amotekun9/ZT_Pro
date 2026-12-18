module second(sys_clk,sys_rst_n,n,sec);
input sys_clk,sys_rst_n;
input [25:0] n;
output reg sec;

reg  [25:0] cnt;

always@(posedge sys_clk,negedge sys_rst_n) begin
  if(!sys_rst_n)
    cnt<=0;
  else if(cnt==n-1) 
    cnt<=0;
  else
    cnt<=cnt+1;
end

always@(posedge sys_clk,negedge sys_rst_n) begin
  if(!sys_rst_n)
    sec<=0;
  else if(cnt==n-2) 
    sec<=1;
  else
    sec<=0;
end
	 
endmodule
