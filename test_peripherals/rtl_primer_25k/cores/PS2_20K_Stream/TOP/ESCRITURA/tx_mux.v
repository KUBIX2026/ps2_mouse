// MUX de tiempos (ESCRITURA): T1=300us T2=10us T3=50us T4=8 (numero de bits)
module tx_mux #(parameter CLK_MHZ = 50) (
    input      [1:0]  sel,
    output reg [31:0] t
);
    localparam [31:0] T1 = 300 * CLK_MHZ,
                      T2 =  10 * CLK_MHZ,
                      T3 =  50 * CLK_MHZ,
                      T4 = 8;
    always @* case (sel)
        2'd0:    t = T1;
        2'd1:    t = T2;
        2'd2:    t = T3;
        default: t = T4;
    endcase
endmodule
