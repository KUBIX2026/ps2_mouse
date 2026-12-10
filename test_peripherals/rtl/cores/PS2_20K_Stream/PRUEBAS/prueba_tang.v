// Adaptador exclusivo para la Tang Nano 20K.
`ifndef PS2_TEST_LED_MODE
`define PS2_TEST_LED_MODE 0
`endif
module prueba_tang #(parameter integer LED_MODE=`PS2_TEST_LED_MODE,
    parameter integer STARTUP_WAIT=27_000_000,
    parameter integer POR_BITS=16,
    parameter integer DEBOUNCE_BITS=16,
    parameter integer LED_HOLD_CYCLES=4_050_000) (
    input        clk,          // 27 MHz
    input        btn_rst,      // S1
    inout        ps2_clk,
    inout        ps2_data,
    output [5:0] led
);
    // ---------------- reset de encendido (~2.4 ms) ----------------
    reg [POR_BITS-1:0] por = 0;
    wire por_done = &por;
    always @(posedge clk) if (!por_done) por <= por + 1'b1;

    // ---------------- boton S1: sincronizar, polaridad, antirrebote ----------------
    reg [1:0]  bs       = 2'b00;
    reg        idle_lvl = 1'b0;
    reg [DEBOUNCE_BITS-1:0] db = 0;
    wire       pressed  = por_done & (bs[1] != idle_lvl);
    always @(posedge clk) begin
        bs <= {bs[0], btn_rst};
        if (!por_done) idle_lvl <= bs[1];
        if (!pressed)       db <= 0;
        else if (!(&db))    db <= db + 1'b1;
    end
    wire rst_n = por_done & ~(&db);

    // Espera de encendido antes de activar INIT, como en V15.
    reg [24:0] iw = 0;
    wire startup_done = (iw >= STARTUP_WAIT);
    always @(posedge clk)
        if (!rst_n) iw <= 0;
        else if (!startup_done) iw <= iw + 1'b1;
    wire ps2_init = rst_n && startup_done;

    // Solo se consume la interfaz publica del controlador puro.
    wire PS2_DONE;
    wire [7:0] OUT;
    TOP #(.CLK_MHZ(27)) DUT (
        .clk(clk), .rst_n(rst_n), .PS2_INIT(ps2_init), .PS2_CLK(ps2_clk),
        .PS2_DATA(ps2_data), .PS2_DONE(PS2_DONE), .OUT(OUT)
    );
    // LED_MODE=0: X+, X-, Y+, Y-, Z+, Z- (orden fisico).
    // LED_MODE=1: click izquierdo, click derecho, X+, X-, Z+, Z- (corregidos segun prueba fisica).
    // Z se invierte exclusivamente en los LEDs: LED4=OUT[2], LED5=OUT[3].
    wire [5:0] direction = (LED_MODE == 1) ?
        {OUT[3],OUT[2],OUT[7],OUT[6],OUT[0],OUT[1]} :
        {OUT[3],OUT[2],OUT[5],OUT[4],OUT[6],OUT[7]};
    wire [5:0] raw_on;
    genvar i;
    generate for(i=0;i<6;i=i+1) begin: LED_HOLD
        reg [21:0] cnt = 0;
        always @(posedge clk) begin
            if (!rst_n) cnt <= 0;
            else if (PS2_DONE && direction[i]) cnt <= LED_HOLD_CYCLES;
            else if (cnt != 0) cnt <= cnt - 1'b1;
        end
        assign raw_on[i] = (cnt != 0);
    end endgenerate
    // Barrido de los seis LEDs durante la espera de arranque existente.
    wire [5:0] sweep = (iw < STARTUP_WAIT/6)   ? 6'b000001 :
                       (iw < STARTUP_WAIT/3)   ? 6'b000010 :
                       (iw < STARTUP_WAIT/2)   ? 6'b000100 :
                       (iw < STARTUP_WAIT*2/3) ? 6'b001000 :
                       (iw < STARTUP_WAIT*5/6) ? 6'b010000 : 6'b100000;
    // Modo 1: barrido inverso para identificar el bitstream cargado.
    wire [5:0] sweep_mode = (LED_MODE == 1) ?
        {sweep[0],sweep[1],sweep[2],sweep[3],sweep[4],sweep[5]} : sweep;
    assign led = ~(rst_n ? (startup_done ? raw_on : sweep_mode) : 6'b0);
endmodule
