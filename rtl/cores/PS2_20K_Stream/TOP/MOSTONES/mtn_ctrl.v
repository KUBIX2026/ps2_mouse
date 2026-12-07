// INPUT_DONE = valid. LD solo se activa para el byte que corresponde.
// Los bits de OUT se limpian al iniciar cada paquete, no se verifica el protocolo.
module mtn_ctrl(clk, rst_n, init, valid, cuenta, c, x, y, z,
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
    // init limpia el contador y las salidas OUT (en mtn_out); valid indica
    // que TOP presenta una trama completa, no que su contenido fue validado.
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
    // Registros de control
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
    // Pulso al alcanzar cuatro. TOP lo observa en DECIDE, tras MTN_INC.
    always @(posedge clk) if (!rst_n || init) c_prev<=0; else c_prev<=c;
    // Detecta la subida de c: DONE dura un ciclo cuando COUNT alcanza cuatro.
    // c_prev guarda c del ciclo anterior; no se verifica el contenido del paquete.
    assign done = c && !c_prev && rst_n && !init;
endmodule
