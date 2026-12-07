// Los signos solo se consultan aqui (no en los comparadores).
module mtn_out(input clk,rst_n,init,ld1,ld2,ld3,ld4,
 input [7:0] b,input [1:0] aux,output reg [7:0] q);
 always @(posedge clk) begin
  if(!rst_n || init) q<=0;
  else begin
   if(ld1) q[1:0]<=b[1:0];
   if(ld2) q[7:6]<={~aux[0],aux[0]};
   if(ld3) q[5:4]<={aux[1],~aux[1]};
   if(ld4) q[3:2]<={~b[3],b[3]};
  end
 end
endmodule
