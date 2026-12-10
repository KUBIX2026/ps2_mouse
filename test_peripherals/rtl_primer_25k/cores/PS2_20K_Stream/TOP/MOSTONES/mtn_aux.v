module mtn_aux(input clk,rst_n,ld1,input [1:0] signos,output reg [1:0] aux);
 always @(posedge clk) if(!rst_n) aux<=0; else if(ld1) aux<=signos;
endmodule
