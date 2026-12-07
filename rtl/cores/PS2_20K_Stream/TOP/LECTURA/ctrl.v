// =====================================================================
//  CTRL  (bloque de LECTURA)
//  Entradas : RX_INIT, CLK (reloj del sistema), NEDGE (flanco de bajada del
//             CLK del PS/2, condicion "NEDGE CLK" del diagrama de flujo), Z
//  Salidas  : RX_DONE, DEC, LD, RST   (+ SH hacia el RSR)
//
//  Diagrama de flujo:   i=11 ; OUT=0
//     ( i==0 ? )--Si--> DONE
//         |No
//     esperar NEDGE CLK -> OUT[MSB]=DATA ; OUT>>1 ; i-- -> volver a ( i==0 ? )
// =====================================================================
module ctrl(clk, rst_n, rx_init, nedge, z, rx_done, dec, ld, rst_sr, sh);

    input clk;
    input rst_n;
    input rx_init;
    input nedge;
    input z;

    output reg rx_done;
    output reg dec;
    output reg ld;
    output reg rst_sr;
    output reg sh;

    localparam S_IDLE     = 3'b000;
    localparam S_INIT     = 3'b001;
    localparam S_CHECK    = 3'b010;
    localparam S_WAIT     = 3'b011;
    localparam S_SHIFT    = 3'b100;
    localparam S_DONE     = 3'b101;   // RX_DONE=1

    // FSM sincronizada con clk de la FPGA, no con el reloj PS/2.
    // nedge: pulso de un ciclo generado en lectura.v a partir de CLK PS/2.
    // z: COUNT llego a cero (11 bits capturados); no indica trama valida.
    // ld carga COUNT=11; rst_sr limpia RSR; sh captura; dec resta un bit.
    // RX_DONE indica fin de recepcion, sin validar start, stop ni paridad.
    // Si falta un flanco, S_WAIT permanece activo hasta recibirlo o reset.
    reg [2:0] state;

    always @(posedge clk) begin
        if (!rst_n) state <= S_IDLE;
        else case (state)
            // Espera RX_INIT=1 del CTRL principal. Sin INIT conserva el estado.
            S_IDLE : if (rx_init) state <= S_INIT;
            // LD=1 y RST_SR=1 durante un ciclo: carga 11 y limpia el RSR.
            S_INIT : state <= S_CHECK;
            // Consulta el comparador de COUNT. Si z=1 termina; si no, espera otro bit.
            S_CHECK: state <= z ? S_DONE : S_WAIT;
            // Espera NEDGE=1 (flanco de bajada sincronizado del reloj del mouse).
            // No hay retardo fijo ni timeout; con nedge=0 conserva el estado.
            S_WAIT : if (nedge) state <= S_SHIFT;
            // SH=1 y DEC=1: en el siguiente posedge de clk captura DATA sincronizado
            // y decrementa COUNT. Regresa a consultar si faltan bits.
            S_SHIFT: state <= S_CHECK;
            // RX_DONE=1 durante un ciclo; el CTRL principal puede consumir el RSR.
            // Vuelve a IDLE para esperar otra orden de lectura.
            S_DONE : state <= S_IDLE;
            // Recuperacion de un estado no reconocido: vuelve a IDLE.
            default: state <= S_IDLE;
        endcase
    end

    // Salidas combinacionales: tabla de control por estado.
    always @(*) begin
        case (state)
            S_IDLE: begin
                ld         = 1'b0;
                rst_sr     = 1'b0;
                sh         = 1'b0;
                dec        = 1'b0;
                rx_done    = 1'b0;
            end

            S_INIT: begin
                ld         = 1'b1;
                rst_sr     = 1'b1;
                sh         = 1'b0;
                dec        = 1'b0;
                rx_done    = 1'b0;
            end

            S_CHECK: begin
                ld         = 1'b0;
                rst_sr     = 1'b0;
                sh         = 1'b0;
                dec        = 1'b0;
                rx_done    = 1'b0;
            end

            S_WAIT: begin
                ld         = 1'b0;
                rst_sr     = 1'b0;
                sh         = 1'b0;
                dec        = 1'b0;
                rx_done    = 1'b0;
            end

            S_SHIFT: begin
                ld         = 1'b0;
                rst_sr     = 1'b0;
                sh         = 1'b1;
                dec        = 1'b1;
                rx_done    = 1'b0;
            end

            S_DONE: begin
                ld         = 1'b0;
                rst_sr     = 1'b0;
                sh         = 1'b0;
                dec        = 1'b0;
                rx_done    = 1'b1;
            end

            default: begin
                ld         = (state == S_INIT);
                rst_sr     = (state == S_INIT);
                sh         = (state == S_SHIFT);
                dec        = (state == S_SHIFT);
                rx_done    = (state == S_DONE);
            end
        endcase
    end
`ifdef BENCH
    reg [8*40:1] state_name;
    always @(*) begin
        case (state)
            S_IDLE: state_name = "S_IDLE";
            S_INIT: state_name = "S_INIT";
            S_CHECK: state_name = "S_CHECK";
            S_WAIT: state_name = "S_WAIT";
            S_SHIFT: state_name = "S_SHIFT";
            S_DONE: state_name = "S_DONE";
            default: state_name = "UNKNOWN";
        endcase
    end
`endif
endmodule
