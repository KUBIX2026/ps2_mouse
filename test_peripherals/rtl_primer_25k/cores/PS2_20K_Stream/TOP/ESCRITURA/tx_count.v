// COUNT (ESCRITURA): LD carga el valor del mux, DEC resta 1
module tx_count (
    input             clk, dec, ld,
    input      [31:0] d,
    output reg [31:0] q
);
    always @(posedge clk)
        if (ld)       q <= d;
        else if (dec) q <= q - 32'd1;
endmodule
