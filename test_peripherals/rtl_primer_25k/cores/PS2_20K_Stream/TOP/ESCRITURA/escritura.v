// =====================================================================
//  ESCRITURA : manda un byte (CMD) al mouse (host -> mouse).
//  Bloques del diagrama: CTRL, Comp (CLK,DATA,1 -> X), MUX (T1..T4),
//                        Count, Comp (==0 -> Z), RSR-INPUT
// =====================================================================
module escritura(clk, rst_n, tx_init, cmd, clk_in, data_in, tx_done, clk_low, data_low);

    parameter CLK_MHZ = 50;

    input clk;
    input rst_n;
    input tx_init;
    input [7:0] cmd;
    input clk_in;
    input data_in;
    output tx_done;
    output clk_low;
    output data_low;

    reg [2:0] c_sync;
    reg [1:0] d_sync;
    always @(posedge clk) begin
        if (!rst_n) begin c_sync <= 3'b111; d_sync <= 2'b11; end
        else begin c_sync <= {c_sync[1:0],clk_in}; d_sync <= {d_sync[0],data_in}; end
    end
    wire nedge = c_sync[2] & ~c_sync[1];
    wire pedge = ~c_sync[2] & c_sync[1];
    wire        z, y, x, dec, ld, rst_sr, sh;
    wire [1:0]  sel;
    wire [31:0] t, q;

    tx_ctrl  u_ctrl  (.clk(clk), .rst_n(rst_n), .tx_init(tx_init), .z(z), .y(y), .x(x),
                      .nedge(nedge), .pedge(pedge), .clk_low(clk_low), .data_low(data_low),
                      .tx_done(tx_done), .dec(dec), .ld(ld), .rst_sr(rst_sr), .sh(sh), .sel(sel));
    tx_mux   #(.CLK_MHZ(CLK_MHZ)) u_mux (.sel(sel), .t(t));
    tx_count u_count (.clk(clk), .dec(dec), .ld(ld), .d(t), .q(q));
    tx_comp   #(.W(32), .K(0)) u_z (.a(q), .eq(z));                          // Comp con 0
    tx_comp   #(.W(2),  .K(3)) u_x (.a({c_sync[1], d_sync[1]}), .eq(x));          // Comp CLK,DATA,1
    tx_rsr   u_rsr   (.clk(clk), .sh(sh), .rst(rst_sr), .cmd(cmd), .y(y));
endmodule
