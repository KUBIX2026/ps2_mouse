// RSR - INPUT (ESCRITURA): RST carga CMD, SH desplaza a la derecha.  Y = LSB
module tx_rsr (
    input        clk, sh, rst,
    input  [7:0] cmd,
    output       y
);
    reg [7:0] q;
    always @(posedge clk)
        if (rst)     q <= cmd;
        else if (sh) q <= {1'b0, q[7:1]};
    assign y = q[0];
endmodule
