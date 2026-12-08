// Magnitud de desplazamientos PS/2 de nueve bits en complemento a dos.
module mtn_comp_xy #(parameter integer UMBRAL=230)(input [7:0] b,input [1:0] aux,output x,y);
 wire [8:0] dx={aux[0],b}, dy={aux[1],b};
 wire [8:0] mag_x=aux[0] ? (~dx + 9'd1) : dx;
 wire [8:0] mag_y=aux[1] ? (~dy + 9'd1) : dy;
 assign x = ({mag_x} > 80);
 assign y = ({mag_y} > 80);
endmodule
