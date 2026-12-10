// COUNT (bloque de LECTURA): contador descendente. LD carga 11, DEC resta 1.
module ps2_rx_count (
    input            clk,
    input            dec,
    input            ld,
    output reg [3:0] q
);
    always @(posedge clk)
        if (ld)       q <= 4'd11;
        else if (dec) q <= q - 4'd1;
endmodule
