# Controlador PS/2 Mouse y periférico MMIO

Para integrar en la consola, usar la [ficha vigente de la Primer 25K](ENTREGA_25K.md). Las direcciones y los procedimientos históricos que siguen corresponden al desarrollo previo.


Entrega independiente del SoC. Base: `rtl/cores/ps2_mouse` de PS2_V24_1_preparacion_automatica.zip. Revisión Stream Mode basada en la versión Remote Mode con INIT que funcionó físicamente. Se modifican exclusivamente CMD_MEM, TOP y CTRL en el RTL, además del testbench y esta documentación. Referencia de diseño: https://github.com/KUBIX2026/ps2_mouse (secuencia de inicialización y planteamiento general). Se conserva el proyecto independiente y se añade el adaptador físico de prueba de la Tang Nano 20K, basado en la V15, con CST y objetivos de síntesis/programación. No contiene CPU, SoC, UART ni firmware. Los LEDs y el reset de encendido pertenecen exclusivamente a PRUEBAS/prueba_tang.v.

## Organización

- `TOP/TOP.v`: controlador puro, módulo TOP.
- `TOP/control.v`: máquina principal; setup, recepción espontánea de paquetes y DONE.
- `TOP/CMD_MEM.v`, `contador.v`, `comparador.v`: secuencia de comandos y conteo (incluye COUNT/COMP de DONE).
- `TOP/ESCRITURA/`: envío host a mouse.
- `TOP/LECTURA/`: recepción de tramas de 11 bits.
- `TOP/MOSTONES/`: conversión de paquete de cuatro bytes a ocho bits de salida; LD e INC separados.
- `peripheral_ps2_mouse.v`: módulo superior del periférico MMIO.
- `PRUEBAS/`: adaptador prueba_tang.v, CST y TOP_TB.v (solo controlador puro).

## Controlador puro

```verilog
module TOP(clk, rst_n, PS2_INIT, PS2_CLK, PS2_DATA, PS2_DONE, OUT);
```

`clk`: 50 MHz por defecto (`CLK_MHZ=50`). `rst_n`: reset activo bajo. `PS2_INIT`: entrada activa alta que inicia el setup desde IDLE. Las señales INIT internas de los subbloques no se eliminan: son parte de sus interfaces de control. `PS2_CLK` y `PS2_DATA`: bidireccionales, drenador abierto (el host conduce cero o alta impedancia; requieren pull-ups y niveles eléctricos compatibles). `PS2_DONE`: indica paquete terminado durante exactamente 30 ciclos (600 ns a 50 MHz). `OUT[7:0]`: resultado interno, puede limpiarse al iniciar otro paquete.

Tras liberar el reset, el CTRL espera INIT; al activarse, espera aproximadamente 20 ms (START_WAIT) y ejecuta el setup:

| COUNT | Comando | Respuestas que se consumen (sin comparar valores) |
|---|---|---|
| 0 | FF | FA, AA, 00 |
| 1 | F3 | FA |
| 2 | C8 | FA |
| 3 | F3 | FA |
| 4 | 64 | FA |
| 5 | F3 | FA |
| 6 | 50 | FA |
| 7 | F2 | FA, 03 |
| 8 | F4 | FA |

FF deja el mouse en Stream Mode con el reporte deshabilitado; F4 habilita el reporte. Las frecuencias son la secuencia de activación de la rueda, no un ajuste adicional de sensibilidad. F2 consulta el ID según el README del repositorio, pero no se comprueba si el byte es 03 (alcance sin verificaciones).

Después del ACK de F4, el CTRL deja de transmitir comandos. START inicializa MOStoNES, RX activa LECTURA, RXW espera una trama completa de 11 bits, CAP entrega la trama, MTN_INC separa LOAD de INC y DECIDE consulta MOS_DONE. Después de cuatro bytes, DONE permanece alto durante 30 ciclos; vuelve a START para recibir otro paquete. No hay F0, EB, POLL_WAIT ni POLL_CYCLES. La espera de 20 ms inicial se conserva. Sin datos, LECTURA espera flancos de PS/2 indefinidamente.

La señal `ID_QUERY` de Comp_ID (COUNT=7) distingue F2 para consumir una trama adicional reutilizando ID/IDW. `Z` de Comp (COUNT=8) identifica F4, no un eje del mouse. El receptor se rearma en pocos ciclos del sistema; no hay FIFO ni arbitraje adicional.

Los umbrales `UMBRAL_XY` y `UMBRAL_Z` son parámetros con valor por defecto cero: se activa la dirección cuando la magnitud supera estrictamente el umbral. X e Y se interpretan con el signo del byte de estado y los ocho bits de desplazamiento; Z usa los cuatro bits bajos con signo. No se implementó validación de paridad, ACK/BAT/ID, overflow, timeouts ni recuperación automática de errores: se mantiene el alcance acordado. Requiere un mouse compatible con los paquetes de cuatro bytes tras el setup; si falta una respuesta puede quedar esperando hasta reset. No implementa FIFO de eventos.

## Mapa real de OUT

| Bit | Función | Máscara |
|---|---|---|
| 7 | X positivo | 80h |
| 6 | X negativo | 40h |
| 5 | Y negativo | 20h |
| 4 | Y positivo | 10h |
| 3 | Z positivo | 08h |
| 2 | Z negativo | 04h |
| 1 | Click derecho | 02h |
| 0 | Click izquierdo | 01h |

Las direcciones están expresadas según el signo de los datos PS/2, no según coordenadas de una pantalla. Un paquete con desplazamientos nulos y sin botones produce OUT=0. En Stream Mode el mouse no tiene obligación de enviar un paquete de reposo; OUT interno se limpia al preparar la siguiente recepción. El mapa lógico se conserva de la versión probada: no coincide con la tabla de signos X/Y del README público, que debe reconciliarse aparte según la orientación física deseada.

## Periférico MMIO

La interfaz conserva el estilo del `rtl/cores/ps2/perip_ps2.v` original del teclado, salvo líneas PS/2 bidireccionales, ausencia de IRQ y el registro `result` que conserva el último paquete completo. El reset del periférico es activo alto y se invierte hacia TOP. `d_in[15:0]`, `rd` y `wr` se conservan por compatibilidad de interfaz; no hay registros de escritura y la lectura registrada está habilitada por `cs`, no por `rd`.

| Puerto | Dirección | Función |
|---|---|---|
| clk | entrada | Reloj de 50 MHz |
| reset | entrada | Reset activo alto |
| ps2_init | entrada | Inicio del setup, activo alto |
| cs | entrada | Selección externa de periférico |
| addr[4:0] | entrada | Offset de registro |
| rd, wr | entrada | Señales del bus, sin efecto en esta implementación de solo lectura |
| d_in[15:0] | entrada | Datos de escritura, sin efecto |
| d_out[31:0] | salida | Lectura registrada, extensión con ceros |
| clk_ps2, data_ps2 | inout | Bus PS/2 |

Mapa acordado para la futura integración: base `0x00440000`, rango de chip-select `0x00440000–0x0044FFFF`.

| Offset | Dirección absoluta | Registro |
|---|---|---|
| 0x10 | 0x00440010 | OUT[7:0] persistente, solo lectura |
| 0x14 | 0x00440014 | DONE[0] instantáneo, solo lectura |

El periférico no decodifica los bits altos de la dirección: lo hará el SOC mediante `cs` (por ejemplo `mem_addr[31:16] == 16'h0044`); debido a `addr[4:0]` hay alias dentro del rango. `d_out` se actualiza en flanco ascendente con `cs=1` y mantiene su valor cuando `cs=0`. Las direcciones internas no implementadas devuelven cero. Las escrituras no modifican OUT ni DONE. `result` se captura en el primer flanco con DONE alto y se mantiene hasta otro paquete o reset. Una lectura registrada justo en ese flanco puede observar el valor anterior. No se requiere esperar DONE para consultar OUT; el pulso dura solo 600 ns y un lector por polling puede perderlo. Hay entrada externa `ps2_init` (activa alta), sin IRQ ni registro MMIO de INIT. Debe mantenerse baja durante reset y activarse cuando el mouse esté listo.

El puerto de salida `done` expone directamente `PS2_DONE` del TOP durante 30 ciclos, sin modificar el registro MMIO ni generar interrupciones.

Ejemplo de futura instanciación, no un SOC incluido:

```verilog
peripheral_ps2_mouse #(.CLK_MHZ(50)) ps2_0 (
    .clk(clk), .reset(!resetn), .ps2_init(mouse_init),
    .d_in(mem_wdata[15:0]), .cs(cs[9]),
    .addr(mem_addr[4:0]), .rd(rd), .wr(wr),
    .d_out(ps2_dout), .done(mouse_done), .data_ps2(data_ps2), .clk_ps2(clk_ps2)
);
```

## Simulación del controlador puro

`PRUEBAS/TOP_TB.v` instancia únicamente TOP; no incluye el periférico MMIO, adaptador LED ni SOC. Simula el mouse, comprueba comandos, paridad/stop del envío, INIT, 14 paquetes (direcciones, clicks, reposo, combinaciones), reset y DONE de 30 ciclos. No comprueba errores de protocolo ni desconexión física.

```sh
make test CLK_MHZ=27
make test CLK_MHZ=50
make sim CLK_MHZ=27  # genera build/TOP_TB.vcd para GTKWave
```

La prueba se adaptó al mouse espontáneo: comprueba F2 e ID, tramas y paquetes consecutivos sin pausa adicional, reposo de 25 ms sin TX ni DONE, captura OUT al subir DONE y reset durante un paquete incompleto. No fue ejecutada en esta revisión porque no están disponibles Icarus Verilog ni vvp. No se incluyen resultados históricos. El respaldo Remote Mode es una copia intacta de PS2_20K_todos_CTRL_comentados.zip; no sustituirlo hasta verificar Stream Mode físicamente.

## Prueba física — Tang Nano 20K

El módulo `prueba_tang` recupera el montaje de V15: los seis LEDs de la placa, S1 para reset, barrido inicial y retención de 150 ms de cada indicador. Instancia el controlador **puro TOP** con `.CLK_MHZ(27)`; no requiere CPU ni periférico MMIO para esta prueba física. El periférico queda disponible para integración; no forma parte de la simulación de esta entrega. El valor por defecto de TOP y del periférico sigue siendo 50 MHz para la Primer 25K. La prueba para la Nano 20K usa 27 MHz, no 50 MHz.

Al encender, POR y antirrebote de S1 siguen el procedimiento de V15. El adaptador libera TOP del reset al soltar S1; durante el barrido de aproximadamente 1 s mantiene PS2_INIT bajo. Al finalizar activa PS2_INIT y el CTRL inicia el setup tras su espera de 20 ms. S1 reinicia este proceso. Los LEDs se activan en bajo y se mantienen encendidos durante 150 ms tras la última muestra activa de DONE; no representan el OUT instantáneo. En Stream Mode, un click mantenido sin movimiento puede no producir más paquetes y su LED apagarse después de ese tiempo; el adaptador se conserva intacto. Se pueden encender varios simultáneamente.

| LED | Pin FPGA | Modo 0 (predeterminado) | Modo 1 |
|---|---|---|---|
| 0 | 15 | X+ (bit 7) | Click izquierdo visual (bit 1) |
| 1 | 16 | X- (bit 6) | Click derecho visual (bit 0) |
| 2 | 17 | Y+ (bit 4) | X+ visual (bit 6) |
| 3 | 18 | Y- (bit 5) | X- visual (bit 7) |
| 4 | 19 | Z+ visual (bit 2) | Z+ visual (bit 2) |
| 5 | 20 | Z- visual (bit 3) | Z- visual (bit 3) |

La corrección de Z se aplica solo a la visualización de los LEDs, en ambos modos, según la observación física del usuario. El mapa de OUT y el periférico MMIO se mantienen intactos. En el modo 1 se intercambian los dos clicks y los dos indicadores X segun la prueba fisica del usuario. El modo 0 y Z permanecen intactos.

| Señal | Pin FPGA (CST V15) |
|---|---|
| clk (27 MHz) | 4 |
| S1 (btn_rst) | 88 |
| PS/2 CLK | 73 |
| PS/2 DATA | 74 |

Los pines PS/2 se conservaron del CST previo; verificar que correspondan al cableado real. Mantener GND común y pull-ups a 3.3 V o adaptación de nivel apropiada; no conectar señales de 5 V directamente a la FPGA. Referencia de placa: https://wiki.sipeed.com/hardware/en/tang/tang-nano-20k/example/led.html .

### Compilar y programar

Con OSS CAD Suite activo, desde la raíz del proyecto:

```sh
make prog                 # modo 0: X, Y, rueda
make prog LED_MODE=1      # modo 1: clicks, X, rueda
make bit LED_MODE=1       # solo genera el bitstream
make flash LED_MODE=1     # programa Flash
```

El Makefile selecciona el modo al leer Verilog con `-DPS2_TEST_LED_MODE=0` o `=1`, sin `chparam`. El barrido inicial identifica el modo: 0 recorre LED0 a LED5; 1 recorre LED5 a LED0. S1 vuelve a mostrar el barrido del modo programado. El modo 0 no cambia.

Se usa el flujo de V15: Yosys, nextpnr-himbaechel (GW2AR-LV18QN88C8/I7, GW2A-18C, 27 MHz), gowin_pack y openFPGALoader. Se generan archivos separados por modo en `build/tang20k_mode0` y `build/tang20k_mode1`. En Gowin IDE se puede seleccionar `prueba_tang` como top, añadir únicamente los `.v` de TOP y `PRUEBAS/prueba_tang.v`, y usar `PRUEBAS/prueba_tang.cst`. Para modo 1 en IDE modificar el parámetro LED_MODE del adaptador.

## Revisión de compatibilidad y límites

Referencias inspeccionadas: `template/peripheral/perip_test.v`, `template/cores/blink/rtl/perip_blink.v`, `rtl/cores/ps2/perip_ps2.v`, `rtl/Readme.md` y `Calculadora/multiplicador/perip_mult.v`. El template genérico y el multiplicador tienen INIT escribible en 0x0C; el teclado tiene solo OUT y DONE, con lectura registrada por cs. Nuestro periférico sigue este último modelo, con INIT externo, sin IRQ y con OUT persistente. En la integración habrá que decidir de dónde procede INIT; no se ha agregado un registro 0x0C por decisión de conservar la interfaz probada. El template blink usa lectura combinacional por cs && rd, que no se debe sustituir automáticamente por la lectura registrada del teclado.

ACK, BAT e ID son recepciones distintas: después de FF se consumen FA, AA y 00; después de F2, FA y 03; los demás comandos reciben FA. Cada estado de inicio activa RX_INIT y su pareja W espera RX_DONE. first_cmd distingue FF; id_query indica el índice 7 (F2); z indica el índice 8 (F4). NEXT incrementa COUNT un ciclo. No se comprueban los valores de las respuestas.

Riesgos pendientes: CLK/DATA sin pull-up efectivo al desconectar pueden flotar (el CST tiene PULL_MODE=NONE); sin validación de trama pueden generarse eventos falsos. Verificar pull-ups externos compatibles con 3.3 V y evitar desconexiones en caliente si el hardware no las admite. No hay timeout ni reintento automático. El modo de cuatro bytes se supone: se consulta F2 pero no se comprueba el valor del ID. DONE es breve y puede perderse por sondeo del procesador; OUT retiene solo el último paquete, no una cola. En Stream Mode el registro MMIO puede mantener una dirección de movimiento cuando el mouse se detiene y no envía más paquetes. El consumidor debe tratar el resultado como un evento, no como una dirección actual garantizada. No se añadió timeout ni registro de evento pendiente para preservar la interfaz existente. Las direcciones se repiten cada 32 bytes dentro de cs. Las inversiones visuales del modo 1 y Z no alteran el mapa lógico de OUT, pendiente de contrastar con la documentación física antes de integrar.
