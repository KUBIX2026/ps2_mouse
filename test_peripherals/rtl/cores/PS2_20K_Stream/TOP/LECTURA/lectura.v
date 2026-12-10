// =====================================================================
//  LECTURA : lee UNA trama PS/2 completa de 11 bits (start + 8 datos +
//  paridad + stop).  Solo interconecta los bloques del diagrama:
//     CTRL , COUNT , COMP , RSR-INPUT
//  Al terminar:  OUT[0]=start  OUT[8:1]=byte  OUT[9]=paridad  OUT[10]=stop
// =====================================================================
module lectura(clk, rst_n, rx_init, ps2_clk, data, rx_done, out);

    input clk;
    input rst_n;
    input rx_init;
    input ps2_clk;
    input data;
    output rx_done;
    output [10:0] out;

    reg [2:0] c_sync;
    reg [1:0] d_sync;
    always @(posedge clk) begin
        if (!rst_n) begin c_sync <= 3'b111; d_sync <= 2'b11; end
        else begin c_sync <= {c_sync[1:0],ps2_clk}; d_sync <= {d_sync[0],data}; end
    end
    wire nedge = c_sync[2] & ~c_sync[1];
    wire       dec, ld, rst_sr, sh, z;
    wire [3:0] cnt;

    ctrl  u_ctrl  (.clk(clk), .rst_n(rst_n), .rx_init(rx_init), .nedge(nedge), .z(z),
                   .rx_done(rx_done), .dec(dec), .ld(ld), .rst_sr(rst_sr), .sh(sh));
    ps2_rx_count u_count (.clk(clk), .dec(dec), .ld(ld), .q(cnt));
    comp  u_comp  (.a(cnt), .z(z));
    rsr   u_rsr   (.clk(clk), .sh(sh), .rst(rst_sr), .din(d_sync[1]), .q(out));
endmodule
