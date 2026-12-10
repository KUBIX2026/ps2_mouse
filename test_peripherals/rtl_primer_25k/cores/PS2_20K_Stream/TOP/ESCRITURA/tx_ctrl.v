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
module tx_ctrl(clk, rst_n, tx_init, z, y, x, nedge, pedge,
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
    // SEL=2 (50 us) existe en tx_mux, pero no se selecciona en esta FSM.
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
            // Espera que termine el contador de 10 us; CLK y DATA siguen bajos.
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

    // Salidas combinacionales: tabla de control por estado.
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
