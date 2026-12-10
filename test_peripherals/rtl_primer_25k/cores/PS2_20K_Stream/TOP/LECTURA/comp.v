// COMP (bloque de LECTURA): compara la cuenta contra 0 -> Z
module comp (
    input  [3:0] a,
    output       z
);
    assign z = (a == 4'd0);
endmodule
