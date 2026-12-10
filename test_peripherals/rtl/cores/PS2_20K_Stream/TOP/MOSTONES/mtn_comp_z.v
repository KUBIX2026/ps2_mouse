// Z en complemento a dos de 4 bits; magnitud sin signo de 0 a 8.
// El signo de direccion sigue siendo b[3] en mtn_out.
module mtn_comp_z #(parameter integer UMBRAL=0)(input [3:0] b,output z);
 wire [3:0] magnitud = b[3] ? (~b + 4'd1) : b;
 assign z = ({28'b0,magnitud} > UMBRAL);
endmodule
