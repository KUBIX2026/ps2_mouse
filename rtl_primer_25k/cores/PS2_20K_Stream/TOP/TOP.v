// Controlador puro. Bloques del diagrama; Comp_ID distingue F2 durante setup.
module TOP(clk, rst_n, PS2_INIT, PS2_CLK, PS2_DATA, PS2_DONE, OUT);

    parameter CLK_MHZ = 50;
    parameter integer UMBRAL_XY = 230;
    parameter integer UMBRAL_Z = 0;

    input clk;
    input rst_n;
    input PS2_INIT;
    inout PS2_CLK;
    inout PS2_DATA;
    output PS2_DONE;
    output [7:0] OUT;

    wire RX_INIT, RX_DONE, TX_INIT, TX_DONE, INC, RST, Z, ID_QUERY;
    wire [3:0] cuenta;
    wire [4:0] cuenta_done;
    wire count_done, clear_done, comp_done;
    wire [7:0] cmd;
    wire [10:0] frame;
    wire clk_low, data_low, mos_init, mos_done, mos_valid;
    assign PS2_CLK = clk_low ? 1'b0 : 1'bz;
    assign PS2_DATA = data_low ? 1'b0 : 1'bz;
    wire basic_mouse, restart;
    wire link_resetn = rst_n && !restart;
    control #(.CLK_MHZ(CLK_MHZ)) CTRL ( .clk(clk), .rst_n(link_resetn), .ps2_init(PS2_INIT), .rx_done(RX_DONE), .frame(frame), .basic_mouse(basic_mouse), .restart(restart),
        .tx_done(TX_DONE), .z(Z), .id_query(ID_QUERY), .mos_done(mos_done), .ps2_done(PS2_DONE), .rx_init(RX_INIT),
        .tx_init(TX_INIT), .inc(INC), .rst(RST), .mos_init(mos_init), .mos_valid(mos_valid),
        .comp_done(comp_done), .count_done(count_done), .clear_done(clear_done) );
    contador #(.W(4)) Count ( .clk(clk), .inc(INC), .rst(RST), .q(cuenta) );
    comparador #(.W(4),.K(8)) Comp ( .a(cuenta), .eq(Z) ); // Ultimo comando: F4.
    comparador #(.W(4),.K(7)) Comp_ID ( .a(cuenta), .eq(ID_QUERY) ); // F2: una trama ID adicional.
    contador #(.W(5)) Count_DONE ( .clk(clk), .inc(count_done), .rst(clear_done), .q(cuenta_done) );
    comparador #(.W(5),.K(29)) Comp_DONE ( .a(cuenta_done), .eq(comp_done) );
    CMD_MEM MEM ( .sel(cuenta), .cmd(cmd) );
    escritura #(.CLK_MHZ(CLK_MHZ)) ESCRITURA ( .clk(clk), .rst_n(link_resetn), .tx_init(TX_INIT), .cmd(cmd),
        .clk_in(PS2_CLK), .data_in(PS2_DATA), .tx_done(TX_DONE), .clk_low(clk_low), .data_low(data_low) );
    lectura LECTURA ( .clk(clk), .rst_n(link_resetn), .rx_init(RX_INIT), .ps2_clk(PS2_CLK), .data(PS2_DATA),
        .rx_done(RX_DONE), .out(frame) );
    MOStoNES #(.UMBRAL_XY(UMBRAL_XY),.UMBRAL_Z(UMBRAL_Z)) MOSTONES ( .clk(clk), .rst_n(link_resetn),
        .basic_mouse(basic_mouse), .init(mos_init), .valid(mos_valid), .frame(frame), .done(mos_done), .OUT(OUT) );
endmodule
