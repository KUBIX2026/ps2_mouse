// COMP del diagrama general: eq = (a == K)   (K = constante dibujada en el diagrama)
module comparador #(parameter W = 4, parameter K = 0) (
    input  [W-1:0] a,
    output         eq
);
    assign eq = (a == K);
endmodule
