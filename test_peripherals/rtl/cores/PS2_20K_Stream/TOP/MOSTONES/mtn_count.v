module mtn_count(input clk,rst,inc,output reg [2:0] q);
 always @(posedge clk) if(rst) q<=0; else if(inc) q<=q+1'b1;
endmodule
