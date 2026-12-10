// Generado: no editar. Fuentes originales conservadas en PS2_20K_Stream.

// Fuente: TOP/CMD_MEM.v
// Setup IntelliMouse en Stream Mode. FF restaura el modo de envio automatico.
// F3 precede a cada frecuencia; F2 solicita ID; F4 habilita el envio.
module mouse_CMD_MEM(input [3:0] sel,output reg [7:0] cmd);
 always @* case(sel)
   0:cmd=8'hFF; 1:cmd=8'hF3; 2:cmd=8'hC8;
   3:cmd=8'hF3; 4:cmd=8'h64; 5:cmd=8'hF3;
   6:cmd=8'h50; 7:cmd=8'hF2; 8:cmd=8'hF4;
   default:cmd=8'h00;
 endcase
endmodule


// Fuente: TOP/ESCRITURA/escritura.v
// =====================================================================
//  ESCRITURA : manda un byte (CMD) al mouse (host -> mouse).
//  Bloques del diagrama: CTRL, Comp (CLK,DATA,1 -> X), MUX (T1..T4),
//                        Count, Comp (==0 -> Z), RSR-INPUT
// =====================================================================
module mouse_escritura(clk, rst_n, tx_init, cmd, clk_in, data_in, tx_done, clk_low, data_low);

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

    mouse_tx_ctrl  u_ctrl  (.clk(clk), .rst_n(rst_n), .tx_init(tx_init), .z(z), .y(y), .x(x),
                      .nedge(nedge), .pedge(pedge), .clk_low(clk_low), .data_low(data_low),
                      .tx_done(tx_done), .dec(dec), .ld(ld), .rst_sr(rst_sr), .sh(sh), .sel(sel));
    mouse_tx_mux   #(.CLK_MHZ(CLK_MHZ)) u_mux (.sel(sel), .t(t));
    mouse_tx_count u_count (.clk(clk), .dec(dec), .ld(ld), .d(t), .q(q));
    mouse_tx_comp   #(.W(32), .K(0)) u_z (.a(q), .eq(z));                          // Comp con 0
    mouse_tx_comp   #(.W(2),  .K(3)) u_x (.a({c_sync[1], d_sync[1]}), .eq(x));          // Comp CLK,DATA,1
    mouse_tx_rsr   u_rsr   (.clk(clk), .sh(sh), .rst(rst_sr), .cmd(cmd), .y(y));
endmodule


// Fuente: TOP/ESCRITURA/tx_comp.v
// COMP (ESCRITURA): eq = (a == K).  Se usa como Comp con 0 (Z) y Comp CLK,DATA,1 (X)
module mouse_tx_comp #(parameter W = 4, parameter K = 0) (
    input  [W-1:0] a,
    output         eq
);
    assign eq = (a == K);
endmodule


// Fuente: TOP/ESCRITURA/tx_count.v
// COUNT (ESCRITURA): LD carga el valor del mux, DEC resta 1
module mouse_tx_count (
    input             clk, dec, ld,
    input      [31:0] d,
    output reg [31:0] q
);
    always @(posedge clk)
        if (ld)       q <= d;
        else if (dec) q <= q - 32'd1;
endmodule


// Fuente: TOP/ESCRITURA/tx_ctrl.v
// =====================================================================
//  CTRL (ESCRITURA).  Sigue el diagrama de flujo:
//   300us delay -> CLK=0 -> 300us delay -> DATA=0 -> 10us delay -> CLK=Z
//   repetir: NEGEDGE CLK ; si i==0 salir ; DATA=INPUT[LSB] ; INPUT>>1 ; i-- ; POSEDGE CLK
//   NEGEDGE: DATA=PAR -> (POSEDGE, NEGEDGE) -> DATA=Z -> (NEGEDGE del ACK) -> esperar reposo (sin retardo adicional)
//   esperar CLK==DATA==1 -> CLK=Z -> TX_DONE
//  Entradas : TX_INIT, Z (i==0 / fin de delay), Y (LSB), X (CLK==DATA==1)
//  Salidas  : TX_DONE, CLK, DATA, DEC, LD, RST, SH (+ SEL del mux de tiempos)
//  clk_low / data_low = 1 -> la linea se fuerza a 0 ; 0 -> alta impedancia (Z)
// =====================================================================
module mouse_tx_ctrl(clk, rst_n, tx_init, z, y, x, nedge, pedge,
               clk_low, data_low, tx_done, dec, ld, rst_sr, sh, sel);

    input clk;
    input rst_n;
    input tx_init;
    input z;
    input y;
    input x;
    input nedge;
    input pedge;

    output reg clk_low;
    output reg data_low;
    output reg tx_done;
    output reg dec;
    output reg ld;
    output reg rst_sr;
    output reg sh;
    output reg [1:0] sel;

    localparam S_IDLE     = 5'b00000;
    localparam S_INIT     = 5'b00001;
    localparam S_D1       = 5'b00010;
    localparam S_CLK0     = 5'b00011;
    localparam S_D2       = 5'b00100;
    localparam S_DAT0     = 5'b00101;
    localparam S_D3       = 5'b00110;
    localparam S_CLKZ     = 5'b00111;
    localparam S_WNEG     = 5'b01000;
    localparam S_CHK      = 5'b01001;
    localparam S_BIT      = 5'b01010;
    localparam S_WPOS     = 5'b01011;
    localparam S_PAR      = 5'b01100;
    localparam S_WPS2     = 5'b01101;
    localparam S_WNG2     = 5'b01110;
    localparam S_STOP     = 5'b01111;
    localparam S_WHI      = 5'b10001;
    localparam S_FIN      = 5'b10010;
    localparam S_WNG3     = 5'b10011;

    // z indica COUNT=0: se reutiliza para retardos y numero de bits.
    // y es el LSB del RSR de transmision; x indica CLK y DATA sincronizados altos.
    // nedge/pedge son pulsos de flanco del reloj PS/2, no del reloj de la FPGA.
    // SEL=0 carga 300 us, SEL=1 carga 10 us, SEL=3 carga 8 bits.
    // SEL=2 (50 us) existe en mouse_tx_mux, pero no se selecciona en esta FSM.
    // clk_low/data_low son registros: 1 fuerza nivel bajo; 0 libera la linea.
    // El mouse genera CLK despues de liberar la linea en S_CLKZ.
    // Las esperas por flancos o reposo no tienen timeout.
    // Se calcula paridad impar para transmitir, pero no se valida una respuesta.
    reg [4:0] state;
    reg       par;                       // PAR (paridad impar)

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= S_IDLE; clk_low <= 1'b0; data_low <= 1'b0; par <= 1'b1;
        end else case (state)
            // Libera CLK y DATA; espera TX_INIT del CTRL principal.
            S_IDLE: begin clk_low <= 1'b0; data_low <= 1'b0; if (tx_init) state <= S_INIT; end
            // Carga CMD en el RSR mediante RST_SR, carga COUNT con 300 us
            // y pone el acumulador de paridad en 1.
            S_INIT: begin par <= 1'b1; state <= S_D1; end              // PAR=1, INPUT=CMD, T1
            // Decrementa COUNT cada ciclo de FPGA mientras z=0; espera 300 us nominales.
            S_D1  : if (z) state <= S_CLK0;                            // 300us
            // Fuerza CLK a 0 y recarga COUNT con 300 us (LD=1, SEL=0).
            S_CLK0: begin clk_low <= 1'b1; state <= S_D2; end          // CLK=0
            // Mantiene CLK bajo; decrementa COUNT hasta z=1.
            S_D2  : if (z) state <= S_DAT0;                            // 300us
            // Fuerza DATA a 0 (inicio de solicitud) y carga COUNT con 10 us.
            S_DAT0: begin data_low <= 1'b1; state <= S_D3; end         // DATA=0
            // Espera que termine el mouse_contador de 10 us; CLK y DATA siguen bajos.
            S_D3  : if (z) state <= S_CLKZ;                            // 10us
            // Libera CLK para que el mouse genere pulsos; LD=1 y SEL=3 cargan 8.
            S_CLKZ: begin clk_low <= 1'b0; state <= S_WNEG; end        // CLK=Z, i=8
            // Espera un flanco de bajada de CLK PS/2; no avanza sin nedge.
            S_WNEG: if (nedge) state <= S_CHK;                         // NEGEDGE CLK
            // Consulta COUNT: si quedan bits va a S_BIT; si termino va a S_PAR.
            S_CHK : state <= z ? S_PAR : S_BIT;                        // i == 0 ?
            // Coloca el LSB en DATA (0 forzado o linea liberada); acumula paridad con XOR.
            // SH y DEC desplazan el RSR y restan un bit en el posedge de clk.
            S_BIT : begin data_low <= ~y; par <= par ^ y; state <= S_WPOS; end  // DATA=LSB, >>, i--
            // Espera flanco de subida de CLK PS/2 antes de solicitar el siguiente de bajada.
            S_WPOS: if (pedge) state <= S_WNEG;                        // POSEDGE CLK
            // Coloca el bit de paridad impar acumulado en DATA.
            S_PAR : begin data_low <= ~par; state <= S_WPS2; end       // DATA=PAR
            // Espera el flanco de subida correspondiente a la paridad.
            S_WPS2: if (pedge) state <= S_WNG2;
            // Espera el siguiente flanco de bajada para preparar el bit de stop.
            S_WNG2: if (nedge) state <= S_STOP;
            // Libera DATA para el stop y para que el mouse pueda responder.
            S_STOP: begin data_low <= 1'b0; state <= S_WNG3; end       // DATA=Z
            // Espera el flanco de bajada asociado al ACK fisico de la transmision.
            // No comprueba el nivel DATA del ACK ni recibe aqui el byte FA.
            S_WNG3: if (nedge) state <= S_WHI;                          // el mouse baja CLK (ACK)
            // Espera x=1: CLK y DATA sincronizados en alto (bus en reposo).
            // No es una comprobacion del contenido de la respuesta.
            S_WHI : if (x) state <= S_FIN;                             // CLK==DATA==1
            // TX_DONE=1 durante este estado; libera CLK y regresa a IDLE.
            // El CTRL principal iniciara LECTURA para recibir el byte esperado como ACK.
            S_FIN : begin clk_low <= 1'b0; state <= S_IDLE; end        // CLK liberado, TX_DONE
            // Vuelve a IDLE si el estado no se reconoce.
            default: state <= S_IDLE;
        endcase
    end

    wire in_delay = (state == S_D1) | (state == S_D2) | (state == S_D3);

    // Salidas combinacionales: tabla de mouse_control por estado.
    always @(*) begin
        case (state)
            S_IDLE: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_INIT: begin
                ld         = 1'bZZZ1;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b1;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_D1: begin
                ld         = 1'b0;
                dec        = ~z;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_CLK0: begin
                ld         = 1'b1;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_D2: begin
                ld         = 1'b0;
                dec        = ~z;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_DAT0: begin
                ld         = 1'b1;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd1;
            end

            S_D3: begin
                ld         = 1'b0;
                dec        = ~z;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_CLKZ: begin
                ld         = 1'b1;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd3;
            end

            S_WNEG: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_CHK: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_BIT: begin
                ld         = 1'b0;
                dec        = 1'b1;
                sh         = 1'b1;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_WPOS: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_PAR: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_WPS2: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_WNG2: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_STOP: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_WHI: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            S_FIN: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b1;
                sel        = 2'd0;
            end

            S_WNG3: begin
                ld         = 1'b0;
                dec        = 1'b0;
                sh         = 1'b0;
                rst_sr     = 1'b0;
                tx_done    = 1'b0;
                sel        = 2'd0;
            end

            default: begin
                ld         = (state == S_INIT) | (state == S_CLK0) | (state == S_DAT0) | (state == S_CLKZ);
                dec        = (in_delay & ~z) | (state == S_BIT);
                sh         = (state == S_BIT);
                rst_sr     = (state == S_INIT);
                tx_done    = (state == S_FIN);
                sel        = (state == S_DAT0) ? 2'd1 : (state == S_CLKZ) ? 2'd3 : 2'd0;
            end
        endcase
    end
`ifdef BENCH
    reg [8*40:1] state_name;
    always @(*) begin
        case (state)
            S_IDLE: state_name = "S_IDLE";
            S_INIT: state_name = "S_INIT";
            S_D1: state_name = "S_D1";
            S_CLK0: state_name = "S_CLK0";
            S_D2: state_name = "S_D2";
            S_DAT0: state_name = "S_DAT0";
            S_D3: state_name = "S_D3";
            S_CLKZ: state_name = "S_CLKZ";
            S_WNEG: state_name = "S_WNEG";
            S_CHK: state_name = "S_CHK";
            S_BIT: state_name = "S_BIT";
            S_WPOS: state_name = "S_WPOS";
            S_PAR: state_name = "S_PAR";
            S_WPS2: state_name = "S_WPS2";
            S_WNG2: state_name = "S_WNG2";
            S_STOP: state_name = "S_STOP";
            S_WHI: state_name = "S_WHI";
            S_FIN: state_name = "S_FIN";
            S_WNG3: state_name = "S_WNG3";
            default: state_name = "UNKNOWN";
        endcase
    end
`endif
endmodule


// Fuente: TOP/ESCRITURA/tx_mux.v
// MUX de tiempos (ESCRITURA): T1=300us T2=10us T3=50us T4=8 (numero de bits)
module mouse_tx_mux #(parameter CLK_MHZ = 50) (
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


// Fuente: TOP/ESCRITURA/tx_rsr.v
// RSR - INPUT (ESCRITURA): RST carga CMD, SH desplaza a la derecha.  Y = LSB
module mouse_tx_rsr (
    input        clk, sh, rst,
    input  [7:0] cmd,
    output       y
);
    reg [7:0] q;
    always @(posedge clk)
        if (rst)     q <= cmd;
        else if (sh) q <= {1'b0, q[7:1]};
    assign y = q[0];
endmodule


// Fuente: TOP/LECTURA/comp.v
// COMP (bloque de LECTURA): compara la cuenta contra 0 -> Z
module mouse_comp (
    input  [3:0] a,
    output       z
);
    assign z = (a == 4'd0);
endmodule


// Fuente: TOP/LECTURA/count.v
// COUNT (bloque de LECTURA): mouse_contador descendente. LD carga 11, DEC resta 1.
module mouse_ps2_rx_count (
    input            clk,
    input            dec,
    input            ld,
    output reg [3:0] q
);
    always @(posedge clk)
        if (ld)       q <= 4'd11;
        else if (dec) q <= q - 4'd1;
endmodule


// Fuente: TOP/LECTURA/ctrl.v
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
module mouse_ctrl(clk, rst_n, rx_init, nedge, z, rx_done, dec, ld, rst_sr, sh);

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
    // nedge: pulso de un ciclo generado en mouse_lectura.v a partir de CLK PS/2.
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
            // Consulta el mouse_comparador de COUNT. Si z=1 termina; si no, espera otro bit.
            S_CHECK: state <= z ? S_DONE : S_WAIT;
            // Espera NEDGE=1 (flanco de bajada sincronizado del reloj del mouse).
            // No hay retardo fijo ni timeout; con nedge=0 conserva el estado.
            S_WAIT : if (nedge) state <= S_SHIFT;
            // SH=1 y DEC=1: en el siguiente posedge de clk captura DATA sincronizado
            // y decrementa COUNT. Regresa a consultar si faltan bits.
            S_SHIFT: state <= S_CHECK;
            // RX_DONE=1 durante un ciclo; el CTRL principal puede consumir el RSR.
            // Vuelve a IDLE para esperar otra orden de mouse_lectura.
            S_DONE : state <= S_IDLE;
            // Recuperacion de un estado no reconocido: vuelve a IDLE.
            default: state <= S_IDLE;
        endcase
    end

    // Salidas combinacionales: tabla de mouse_control por estado.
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


// Fuente: TOP/LECTURA/lectura.v
// =====================================================================
//  LECTURA : lee UNA trama PS/2 completa de 11 bits (start + 8 datos +
//  paridad + stop).  Solo interconecta los bloques del diagrama:
//     CTRL , COUNT , COMP , RSR-INPUT
//  Al terminar:  OUT[0]=start  OUT[8:1]=byte  OUT[9]=paridad  OUT[10]=stop
// =====================================================================
module mouse_lectura(clk, rst_n, rx_init, ps2_clk, data, rx_done, out);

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

    mouse_ctrl  u_ctrl  (.clk(clk), .rst_n(rst_n), .rx_init(rx_init), .nedge(nedge), .z(z),
                   .rx_done(rx_done), .dec(dec), .ld(ld), .rst_sr(rst_sr), .sh(sh));
    mouse_ps2_rx_count u_count (.clk(clk), .dec(dec), .ld(ld), .q(cnt));
    mouse_comp  u_comp  (.a(cnt), .z(z));
    mouse_rsr   u_rsr   (.clk(clk), .sh(sh), .rst(rst_sr), .din(d_sync[1]), .q(out));
endmodule


// Fuente: TOP/LECTURA/rsr.v
// RSR - INPUT (bloque de LECTURA): registro de desplazamiento a la derecha.
// SH desplaza y mete DATA por el MSB; RST pone todo en 0.
module mouse_rsr (
    input             clk,
    input             sh,
    input             rst,
    input             din,       // DATA
    output reg [10:0] q          // OUT
);
    always @(posedge clk)
        if (rst)     q <= 11'd0;
        else if (sh) q <= {din, q[10:1]};
endmodule


// Fuente: TOP/MOSTONES/MOStoNES.v
// Interconexion exclusiva de los siete bloques del diagrama mouse_MOStoNES.
module mouse_MOStoNES(clk, rst_n, init, valid, frame, basic_mouse, done, OUT);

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
    mouse_mtn_ctrl CTRL ( .clk(clk), .rst_n(rst_n), .init(init), .valid(valid), .cuenta(cuenta), .c(c), .x(x),
        .y(y), .z(z), .ld1(ld1), .ld2(ld2), .ld3(ld3), .ld4(ld4), .inc(inc), .rst_count(rst_count),
        .done(done) );
    mouse_mtn_count Count ( .clk(clk), .rst(rst_count), .inc(inc), .q(cuenta) );
    assign c = cuenta == (basic_mouse ? 3 : 4);
    mouse_mtn_comp_xy #(.UMBRAL(UMBRAL_XY)) CompXY ( .b(b), .aux(aux), .x(x), .y(y) );
    mouse_mtn_comp_z #(.UMBRAL(UMBRAL_Z)) CompZ ( .b(b[3:0]), .z(z) );
    mouse_mtn_aux AUX ( .clk(clk), .rst_n(rst_n), .ld1(ld1), .signos(b[5:4]), .aux(aux) );
    mouse_mtn_out Salida ( .clk(clk), .rst_n(rst_n), .init(init), .ld1(ld1), .ld2(ld2), .ld3(ld3), .ld4(ld4),
        .b(b), .aux(aux), .q(OUT) );
endmodule


// Fuente: TOP/MOSTONES/mtn_aux.v
module mouse_mtn_aux(input clk,rst_n,ld1,input [1:0] signos,output reg [1:0] aux);
 always @(posedge clk) if(!rst_n) aux<=0; else if(ld1) aux<=signos;
endmodule


// Fuente: TOP/MOSTONES/mtn_comp.v
module mouse_mtn_comp(input [2:0] q,output c);
 assign c = (q==3'd4);
endmodule


// Fuente: TOP/MOSTONES/mtn_comp_xy.v
// Magnitud de desplazamientos PS/2 de nueve bits en complemento a dos.
module mouse_mtn_comp_xy #(parameter integer UMBRAL=230)(input [7:0] b,input [1:0] aux,output x,y);
 wire [8:0] dx={aux[0],b}, dy={aux[1],b};
 wire [8:0] mag_x=aux[0] ? (~dx + 9'd1) : dx;
 wire [8:0] mag_y=aux[1] ? (~dy + 9'd1) : dy;
 assign x = ({mag_x} > 50);
 assign y = ({mag_y} > 50);
endmodule


// Fuente: TOP/MOSTONES/mtn_comp_z.v
// Z en complemento a dos de 4 bits; magnitud sin signo de 0 a 8.
// El signo de direccion sigue siendo b[3] en mouse_mtn_out.
module mouse_mtn_comp_z #(parameter integer UMBRAL=0)(input [3:0] b,output z);
 wire [3:0] magnitud = b[3] ? (~b + 4'd1) : b;
 assign z = ({28'b0,magnitud} > UMBRAL);
endmodule


// Fuente: TOP/MOSTONES/mtn_count.v
module mouse_mtn_count(input clk,rst,inc,output reg [2:0] q);
 always @(posedge clk) if(rst) q<=0; else if(inc) q<=q+1'b1;
endmodule


// Fuente: TOP/MOSTONES/mtn_ctrl.v
// INPUT_DONE = valid. LD solo se activa para el byte que corresponde.
// Los bits de OUT se limpian al iniciar cada paquete, no se verifica el protocolo.
module mouse_mtn_ctrl(clk, rst_n, init, valid, cuenta, c, x, y, z,
                ld1, ld2, ld3, ld4, inc, rst_count, done);

    input clk;
    input rst_n;
    input init;
    input valid;
    input [2:0] cuenta;
    input c;
    input x;
    input y;
    input z;

    output ld1;
    output ld2;
    output ld3;
    output ld4;
    output inc;
    output rst_count;
    output done;

    // Este CTRL no tiene un registro state ni un case de estados explicitos.
    // La secuencia se obtiene con COUNT, incremento_pendiente y c_prev.
    // init limpia el mouse_contador y las salidas OUT (en mouse_mtn_out); valid indica
    // que mouse_TOP presenta una trama completa, no que su contenido fue validado.
    // cuenta selecciona el byte 0=status, 1=X, 2=Y, 3=Z; c indica cuenta=4.
    // x/y/z indican magnitud superior al umbral; no validan el protocolo.
    // AUX conserva signos X/Y del status; OUT utiliza esos signos al cargar.
    // LOAD en el ciclo de valid; INC en el ciclo inmediatamente siguiente.
    reg incremento_pendiente;
    reg c_prev;
    wire aceptar;

    // Fase LOAD: aceptar habilita el LD correspondiente durante valid.
    // Fase INC: al siguiente ciclo incremento_pendiente activa inc,
    // impide una segunda aceptacion y separa la carga del avance de COUNT.
    // Registros de mouse_control
    always @(posedge clk) begin
  if (!rst_n || init) incremento_pendiente <= 1'b0;
  else incremento_pendiente <= aceptar;
    end
    // Solo acepta si no hay reset/init, falta algun byte y no hay INC pendiente.
    assign aceptar = rst_n && !init && valid && !c && !incremento_pendiente;
    // Byte 0: cargar clicks en OUT y signos en AUX, sin umbral.
    assign ld1 = aceptar && cuenta==3'd0;
    // Byte 1: cargar direccion X si la magnitud supera UMBRAL_XY.
    assign ld2 = aceptar && cuenta==3'd1 && x;
    // Byte 2: cargar direccion Y si la magnitud supera UMBRAL_XY.
    assign ld3 = aceptar && cuenta==3'd2 && y;
    // Byte 3: cargar direccion Z si la magnitud supera UMBRAL_Z.
    // Aunque no se active un LD por umbral, el byte se consume y COUNT avanza.
    assign ld4 = aceptar && cuenta==3'd3 && z;
    // INC se activa en el ciclo posterior a aceptar, no junto con LOAD.
    assign inc = rst_n && !init && incremento_pendiente;
    // Reinicia el indice al comienzo de cada paquete o con reset externo.
    assign rst_count = !rst_n || init;
    // Pulso al alcanzar cuatro. mouse_TOP lo observa en DECIDE, tras MTN_INC.
    always @(posedge clk) if (!rst_n || init) c_prev<=0; else c_prev<=c;
    // Detecta la subida de c: DONE dura un ciclo cuando COUNT alcanza cuatro.
    // c_prev guarda c del ciclo anterior; no se verifica el contenido del paquete.
    assign done = c && !c_prev && rst_n && !init;
endmodule


// Fuente: TOP/MOSTONES/mtn_out.v
// Los signos solo se consultan aqui (no en los comparadores).
module mouse_mtn_out(input clk,rst_n,init,ld1,ld2,ld3,ld4,
 input [7:0] b,input [1:0] aux,output reg [7:0] q);
 always @(posedge clk) begin
  if(!rst_n || init) q<=0;
  else begin
   if(ld1) q[1:0]<=b[1:0];
   if(ld2) q[7:6]<={~aux[0],aux[0]};
   if(ld3) q[5:4]<={aux[1],~aux[1]};
   if(ld4) q[3:2]<={~b[3],b[3]};
  end
 end
endmodule


// Fuente: TOP/TOP.v
// Controlador puro. Bloques del diagrama; Comp_ID distingue F2 durante setup.
module mouse_TOP(clk, rst_n, PS2_INIT, PS2_CLK, PS2_DATA, PS2_DONE, OUT);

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
    mouse_control #(.CLK_MHZ(CLK_MHZ)) CTRL ( .clk(clk), .rst_n(link_resetn), .ps2_init(PS2_INIT), .rx_done(RX_DONE), .frame(frame), .basic_mouse(basic_mouse), .restart(restart),
        .tx_done(TX_DONE), .z(Z), .id_query(ID_QUERY), .mos_done(mos_done), .ps2_done(PS2_DONE), .rx_init(RX_INIT),
        .tx_init(TX_INIT), .inc(INC), .rst(RST), .mos_init(mos_init), .mos_valid(mos_valid),
        .comp_done(comp_done), .count_done(count_done), .clear_done(clear_done) );
    mouse_contador #(.W(4)) Count ( .clk(clk), .inc(INC), .rst(RST), .q(cuenta) );
    mouse_comparador #(.W(4),.K(8)) Comp ( .a(cuenta), .eq(Z) ); // Ultimo comando: F4.
    mouse_comparador #(.W(4),.K(7)) Comp_ID ( .a(cuenta), .eq(ID_QUERY) ); // F2: una trama ID adicional.
    mouse_contador #(.W(5)) Count_DONE ( .clk(clk), .inc(count_done), .rst(clear_done), .q(cuenta_done) );
    mouse_comparador #(.W(5),.K(29)) Comp_DONE ( .a(cuenta_done), .eq(comp_done) );
    mouse_CMD_MEM MEM ( .sel(cuenta), .cmd(cmd) );
    mouse_escritura #(.CLK_MHZ(CLK_MHZ)) ESCRITURA ( .clk(clk), .rst_n(link_resetn), .tx_init(TX_INIT), .cmd(cmd),
        .clk_in(PS2_CLK), .data_in(PS2_DATA), .tx_done(TX_DONE), .clk_low(clk_low), .data_low(data_low) );
    mouse_lectura LECTURA ( .clk(clk), .rst_n(link_resetn), .rx_init(RX_INIT), .ps2_clk(PS2_CLK), .data(PS2_DATA),
        .rx_done(RX_DONE), .out(frame) );
    mouse_MOStoNES #(.UMBRAL_XY(UMBRAL_XY),.UMBRAL_Z(UMBRAL_Z)) MOSTONES ( .clk(clk), .rst_n(link_resetn),
        .basic_mouse(basic_mouse), .init(mos_init), .valid(mos_valid), .frame(frame), .done(mos_done), .OUT(OUT) );
endmodule


// Fuente: TOP/comparador.v
// COMP del diagrama general: eq = (a == K)   (K = constante dibujada en el diagrama)
module mouse_comparador #(parameter W = 4, parameter K = 0) (
    input  [W-1:0] a,
    output         eq
);
    assign eq = (a == K);
endmodule


// Fuente: TOP/contador.v
// COUNT ascendente con INC y RST (contadores del diagrama general)
module mouse_contador #(parameter W = 3) (
    input              clk,
    input              inc,
    input              rst,
    output reg [W-1:0] q
);
    always @(posedge clk)
        if (rst)      q <= {W{1'b0}};
        else if (inc) q <= q + 1'b1;
endmodule


// Fuente: TOP/control.v
// Secuencia fija: se consumen las respuestas sin examinar su contenido.
module mouse_control(clk, rst_n, ps2_init, rx_done, tx_done, z, id_query, mos_done,
               ps2_done, rx_init, tx_init, inc, rst, mos_init, mos_valid,
               comp_done, count_done, clear_done, frame, basic_mouse, restart);

    parameter CLK_MHZ = 50;

    // Entradas del bloque de mouse_control
    input clk;
    input rst_n;
    input ps2_init;
    input rx_done;
    input tx_done;
    input z; // Comparador de mouse_CMD_MEM: cuenta == 8 (F4), no es el eje Z.
    input id_query; // Comparador de mouse_CMD_MEM: cuenta == 7 (F2).
    input mos_done;
    input comp_done;
    output count_done, clear_done;

    // Salidas del bloque de mouse_control
    output reg ps2_done;
    output reg rx_init;
    output reg tx_init;
    output reg inc;
    output reg rst;
    output reg mos_init;
    output reg mos_valid;

    localparam IDLE       = 5'b00000;
    localparam TX         = 5'b00001;
    localparam TXW        = 5'b00010;
    localparam ACK        = 5'b00011;
    localparam ACKW       = 5'b00100;
    localparam BAT        = 5'b00101;
    localparam BATW       = 5'b00110;
    localparam ID         = 5'b00111;
    localparam IDW        = 5'b01000;
    localparam NEXT       = 5'b01001;
    localparam START      = 5'b01010;
    localparam RX         = 5'b01011;
    localparam RXW        = 5'b01100;
    localparam CAP        = 5'b01101;
    localparam DECIDE     = 5'b01110;
    localparam DONE       = 5'b01111;
    localparam MTN_INC    = 5'b10000;

    // Los localparam anteriores codifican estados, no son comprobaciones.
    // En el always secuencial se decide el siguiente estado; el always
    // combinacional genera las salidas del estado actual (pulsos INIT/INC/VALID).
    // Cuando una condicion de espera no se cumple, state conserva su valor.
    // TX_DONE y RX_DONE indican fin de operacion, no validez de los datos.
    // Las esperas por estas senales no tienen timeout; reset retorna a IDLE.
    reg [4:0] state;
    reg first_cmd; // 1 mientras se consumen las tres respuestas esperadas de FF.
    // Tiempo fijo para liberar cualquier trama interrumpida por reset externo.
    reg [31:0] startup;
    // CLK_MHZ convierte microsegundos a ciclos: 20000 us = 20 ms nominales.
    // startup solo se usa para la espera inicial despues de INIT.
    localparam [31:0] START_WAIT = 20000*CLK_MHZ;

    // Igual que PS2_FLUJO: CTRL gobierna COUNT y COMP del tiempo DONE.
    // Se cuentan los estados 0..29: exactamente 30 ciclos altos.
    assign count_done = rst_n && (state == DONE) && !comp_done;
    assign clear_done = !rst_n || (state != DONE) || comp_done;

    input [10:0] frame;
    output reg basic_mouse;
    output reg restart;
    wire frame_ok = !frame[0] && frame[10] && (^frame[9:1]);
    wire [7:0] payload = frame[8:1];
    reg [2:0] packet_index;
    reg [26:0] wait_cycles;
    // BAT puede tardar cientos de ms. En reposo el mouse no envia paquetes.
    wire waiting = state == TXW || state == ACKW || state == BATW ||
                   state == IDW || (state == RXW && packet_index != 0);
    always @(posedge clk) begin
        if (!rst_n) begin
            restart <= 0;
            basic_mouse <= 0;
            packet_index <= 0;
            wait_cycles <= 0;
        end else begin
            wait_cycles <= waiting ? wait_cycles + 1'b1 : 0;
            restart <= waiting && wait_cycles >= CLK_MHZ * 1000000;
            if (state == START) packet_index <= 0;
            if (state == CAP) packet_index <= packet_index + 1'b1;
            if (rx_done) begin
                if (!frame_ok || (state == ACKW && payload != 8'hfa) ||
                    (state == BATW && payload != 8'haa) ||
                    (state == IDW && first_cmd && payload != 0) ||
                    (state == IDW && !first_cmd && payload != 0 && payload != 3) ||
                    (state == RXW && packet_index == 0 && !payload[3]))
                    restart <= 1;
                if (state == IDW && !first_cmd) basic_mouse <= payload == 0;
            end
        end
    end

    // Transiciones entre estados.
    always @(posedge clk) begin
        if (!rst_n) begin
            state <= IDLE;
            first_cmd <= 1;
            startup <= 0;
        end else begin
            case (state)
                // Espera PS2_INIT y luego cuenta START_WAIT ciclos del reloj del sistema.
                IDLE: begin
                    // Esperar INIT; una vez iniciado, completar la espera de V15.
                    if (ps2_init || startup != 0) begin
                        if (startup == START_WAIT)
                            state <= TX;
                        else
                            startup <= startup + 1;
                    end
                end
                // Activa TX_INIT durante un ciclo para enviar el comando de mouse_CMD_MEM.
                TX: begin
                    state <= TXW;
                end
                // Espera TX_DONE de ESCRITURA; no comprueba el contenido de una respuesta.
                TXW: begin
                    if (tx_done)
                        state <= ACK;
                end
                // Activa RX_INIT para recibir la trama esperada como ACK (normalmente FA).
                ACK: begin
                    state <= ACKW;
                end
                // Espera RX_DONE: 11 bits recibidos. No compara el byte con FA. first_cmd distingue FF; id_query distingue F2; z indica el ultimo comando F4.
                ACKW: begin
                    if (rx_done) begin
                        if (first_cmd)
                            state <= BAT;
                        else if (id_query)
                            state <= ID;
                        else if (z)
                            state <= START;
                        else
                            state <= NEXT;
                    end
                end
                // Activa RX_INIT para recibir la trama esperada como resultado BAT (normalmente AA).
                BAT: begin
                    state <= BATW;
                end
                // Espera RX_DONE de esa trama; no comprueba AA ni el resultado del autotest.
                BATW: begin
                    if (rx_done)
                        state <= ID;
                end
                // Activa RX_INIT para recibir la trama esperada como identificador (00 tras FF, 03 tras F2).
                ID: begin
                    state <= IDW;
                end
                // Espera RX_DONE del identificador; no compara su valor con 00 ni 03. Continua el setup tras FF o F2.
                IDW: begin
                    if (rx_done) begin
                        first_cmd <= 0;
                        state <= NEXT;
                    end
                end
                // Activa INC durante un ciclo para seleccionar el siguiente comando de mouse_CMD_MEM.
                NEXT: begin
                    state <= TX;
                end
                // Activa MOS_INIT para comenzar a procesar un paquete de movimiento.
                // Se entra tras el ACK de F4 y despues de cada DONE, sin volver a TX.
                START: begin
                    state <= RX;
                end
                // Activa RX_INIT durante un ciclo para recibir la siguiente trama del paquete.
                RX: begin
                    state <= RXW;
                end
                // Espera RX_DONE de LECTURA; el mouse inicia la transmision cuando tiene datos.
                // Sin flancos PS/2 permanece esperando; no valida start, paridad, stop ni contenido.
                RXW: begin
                    if (rx_done)
                        state <= CAP;
                end
                // Activa MOS_VALID para entregar la trama recibida a mouse_MOStoNES.
                CAP: begin
                    state <= MTN_INC;
                end
                // LECTURA permanece inactiva durante el incremento.
                // Ciclo separado para el incremento interno de mouse_MOStoNES, sin iniciar LECTURA.
                MTN_INC: begin
                    state <= DECIDE;
                end
                // Consulta MOS_DONE en este ciclo: si es 1 va a DONE, si es 0 vuelve a RX.
                // No permanece esperando en DECIDE ni verifica el contenido del paquete.
                DECIDE: begin
                    state <= mos_done ? DONE : RX;
                end
                // Mantiene PS2_DONE alto hasta COMP_DONE (mouse_contador de 0 a 29).
                DONE: begin
                    if (comp_done)
                        state <= START; // Rearmar mouse_MOStoNES y RX para el siguiente paquete espontaneo.
                end
                default: state <= IDLE;
            endcase
        end
    end

    // Salidas combinacionales: tabla de mouse_control por estado.
    always @(*) begin
        case (state)
            IDLE: begin
                rst        = 1'b1;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            TX: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b1;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            TXW: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            ACK: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b1;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            ACKW: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            BAT: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b1;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            BATW: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            ID: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b1;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            IDW: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            NEXT: begin
                rst        = !rst_n;
                inc        = 1'b1;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            START: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b1;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            RX: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b1;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            RXW: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            CAP: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b1;
                ps2_done   = 1'b0;
            end

            DECIDE: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            DONE: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b1;
            end

            MTN_INC: begin
                rst        = !rst_n;
                inc        = 1'b0;
                tx_init    = 1'b0;
                rx_init    = 1'b0;
                mos_init   = 1'b0;
                mos_valid  = 1'b0;
                ps2_done   = 1'b0;
            end

            default: begin
                rst        = !rst_n || state==IDLE;
                inc        = state==NEXT;
                tx_init    = state==TX;
                rx_init    = state==ACK || state==BAT || state==ID || state==RX;
                mos_init   = state==START;
                mos_valid  = state==CAP;
                ps2_done   = state==DONE;
            end
        endcase
    end
`ifdef BENCH
    reg [8*40:1] state_name;
    always @(*) begin
        case (state)
            IDLE: state_name = "IDLE";
            TX: state_name = "TX";
            TXW: state_name = "TXW";
            ACK: state_name = "ACK";
            ACKW: state_name = "ACKW";
            BAT: state_name = "BAT";
            BATW: state_name = "BATW";
            ID: state_name = "ID";
            IDW: state_name = "IDW";
            NEXT: state_name = "NEXT";
            START: state_name = "START";
            RX: state_name = "RX";
            RXW: state_name = "RXW";
            CAP: state_name = "CAP";
            DECIDE: state_name = "DECIDE";
            DONE: state_name = "DONE";
            MTN_INC: state_name = "MTN_INC";
            default: state_name = "UNKNOWN";
        endcase
    end
`endif
endmodule


// Fuente: peripheral_ps2_mouse.v
module peripheral_ps2_mouse #(parameter CLK_MHZ = 50, parameter UMBRAL_XY = 0, parameter UMBRAL_Z = 0)(
  input clk,
  input reset,
  input ps2_init,
  input [15:0] d_in,
  input cs,
  input [4:0] addr,
  input rd,
  input wr,
  output reg [31:0] d_out,
  output wire done,
  inout data_ps2,
  inout clk_ps2
);

  reg [1:0] s;
  wire [7:0] out_RX;
  reg [7:0] result;
  reg [31:0] packet_count;
  reg done_previous;

  always @(*) begin
    if (cs) begin
      case (addr)
        5'h10: s = 2'b01;
        5'h14: s = 2'b10;
        5'h18: s = 2'b11;
        default: s = 2'b00;
      endcase
    end else begin
      s = 2'b00;
    end
  end

  always @(posedge clk) begin
    if (reset) begin
      d_out <= 32'b0;
    end else if (cs) begin
      case (s)
        2'b01: d_out <= {24'b0, result};
        2'b10: d_out <= {31'b0, done};
        2'b11: d_out <= packet_count;
        default: d_out <= 32'b0;
      endcase
    end
  end

  // El OUT interno puede cambiar durante la recepcion de un paquete.
  // Conservar el ultimo paquete completo para sondeo por el CPU.
  always @(posedge clk) begin
    if (reset) begin
      result <= 8'b0;
      packet_count <= 32'b0;
      done_previous <= 1'b0;
    end else begin
      done_previous <= done;
      if (done && !done_previous) begin
        result <= out_RX;
        packet_count <= packet_count + 32'd1;
      end
    end
  end

  mouse_TOP #(.CLK_MHZ(CLK_MHZ), .UMBRAL_XY(UMBRAL_XY), .UMBRAL_Z(UMBRAL_Z)) MOUSE (
    .clk(clk), .rst_n(!reset), .PS2_INIT(ps2_init),
    .PS2_DATA(data_ps2), .PS2_CLK(clk_ps2),
    .OUT(out_RX), .PS2_DONE(done)
  );

endmodule

