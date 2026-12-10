// Interconexion exclusiva de los siete bloques del diagrama MOStoNES.
module MOStoNES(clk, rst_n, init, valid, frame, basic_mouse, done, OUT);

    parameter integer UMBRAL_XY = 230;
    parameter integer UMBRAL_Z = 0;

    input basic_mouse;
    input clk;
    input rst_n;
    input init;
    input valid;
    input [10:0] frame;
    output done;
    output [7:0] OUT;

    wire [7:0] b = frame[8:1];
    wire [2:0] cuenta;
    wire [1:0] aux;
    wire c,x,y,z,ld1,ld2,ld3,ld4,inc,rst_count;
    mtn_ctrl CTRL ( .clk(clk), .rst_n(rst_n), .init(init), .valid(valid), .cuenta(cuenta), .c(c), .x(x),
        .y(y), .z(z), .ld1(ld1), .ld2(ld2), .ld3(ld3), .ld4(ld4), .inc(inc), .rst_count(rst_count),
        .done(done) );
    mtn_count Count ( .clk(clk), .rst(rst_count), .inc(inc), .q(cuenta) );
    assign c = cuenta == (basic_mouse ? 3 : 4);
    mtn_comp_xy #(.UMBRAL(UMBRAL_XY)) CompXY ( .b(b), .aux(aux), .x(x), .y(y) );
    mtn_comp_z #(.UMBRAL(UMBRAL_Z)) CompZ ( .b(b[3:0]), .z(z) );
    mtn_aux AUX ( .clk(clk), .rst_n(rst_n), .ld1(ld1), .signos(b[5:4]), .aux(aux) );
    mtn_out Salida ( .clk(clk), .rst_n(rst_n), .init(init), .ld1(ld1), .ld2(ld2), .ld3(ld3), .ld4(ld4),
        .b(b), .aux(aux), .q(OUT) );
endmodule
