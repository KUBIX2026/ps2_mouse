// RSR - INPUT (bloque de LECTURA): registro de desplazamiento a la derecha.
// SH desplaza y mete DATA por el MSB; RST pone todo en 0.
module rsr (
    input             clk,
    input             sh,
    input             rst,
    input             din,       // DATA
    output reg [10:0] q          // OUT
);
    always @(posedge clk)
        if (rst)     q <= 11'd0;
        else if (sh) q <= {din, q[10:1]};
endmodule
