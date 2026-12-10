// COMP (ESCRITURA): eq = (a == K).  Se usa como Comp con 0 (Z) y Comp CLK,DATA,1 (X)
module tx_comp #(parameter W = 4, parameter K = 0) (
    input  [W-1:0] a,
    output         eq
);
    assign eq = (a == K);
endmodule
