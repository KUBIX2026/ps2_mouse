// Setup IntelliMouse en Stream Mode. FF restaura el modo de envio automatico.
// F3 precede a cada frecuencia; F2 solicita ID; F4 habilita el envio.
module CMD_MEM(input [3:0] sel,output reg [7:0] cmd);
 always @* case(sel)
   0:cmd=8'hFF; 1:cmd=8'hF3; 2:cmd=8'hC8;
   3:cmd=8'hF3; 4:cmd=8'h64; 5:cmd=8'hF3;
   6:cmd=8'h50; 7:cmd=8'hF2; 8:cmd=8'hF4;
   default:cmd=8'h00;
 endcase
endmodule
