// Secuencia fija: se consumen las respuestas sin examinar su contenido.
module control(clk, rst_n, ps2_init, rx_done, tx_done, z, id_query, mos_done,
               ps2_done, rx_init, tx_init, inc, rst, mos_init, mos_valid,
               comp_done, count_done, clear_done, frame, basic_mouse, restart);

    parameter CLK_MHZ = 50;

    // Entradas del bloque de control
    input clk;
    input rst_n;
    input ps2_init;
    input rx_done;
    input tx_done;
    input z; // Comparador de CMD_MEM: cuenta == 8 (F4), no es el eje Z.
    input id_query; // Comparador de CMD_MEM: cuenta == 7 (F2).
    input mos_done;
    input comp_done;
    output count_done, clear_done;

    // Salidas del bloque de control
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
                // Activa TX_INIT durante un ciclo para enviar el comando de CMD_MEM.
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
                // Activa INC durante un ciclo para seleccionar el siguiente comando de CMD_MEM.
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
                // Activa MOS_VALID para entregar la trama recibida a MOStoNES.
                CAP: begin
                    state <= MTN_INC;
                end
                // LECTURA permanece inactiva durante el incremento.
                // Ciclo separado para el incremento interno de MOStoNES, sin iniciar LECTURA.
                MTN_INC: begin
                    state <= DECIDE;
                end
                // Consulta MOS_DONE en este ciclo: si es 1 va a DONE, si es 0 vuelve a RX.
                // No permanece esperando en DECIDE ni verifica el contenido del paquete.
                DECIDE: begin
                    state <= mos_done ? DONE : RX;
                end
                // Mantiene PS2_DONE alto hasta COMP_DONE (contador de 0 a 29).
                DONE: begin
                    if (comp_done)
                        state <= START; // Rearmar MOStoNES y RX para el siguiente paquete espontaneo.
                end
                default: state <= IDLE;
            endcase
        end
    end

    // Salidas combinacionales: tabla de control por estado.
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
