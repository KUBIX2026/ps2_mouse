# Controlador PS/2 para Tang Nano 20K

El controlador trabaja a **27 MHz** y recibe paquetes IntelliMouse de cuatro bytes. El montaje con LED permite probarlo directamente. El SoC añade acceso por registros y una aplicación en C. Consulta la [guía de compilación y carga](../../Readme.md) y la [ficha de integración](INTEGRACION_ESTADO.txt).

## Organización

- `TOP/TOP.v`: controlador puro, módulo TOP.
- `TOP/control.v`: máquina principal; setup, recepción espontánea de paquetes y DONE.
- `TOP/CMD_MEM.v`, `contador.v`, `comparador.v`: secuencia de comandos y conteo (incluye COUNT/COMP de DONE).
- `TOP/ESCRITURA/`: envío host a mouse.
- `TOP/LECTURA/`: recepción de tramas de 11 bits.
- `TOP/MOSTONES/`: conversión de paquete de cuatro bytes a ocho bits de salida; LD e INC separados.
- `peripheral_ps2_mouse.v`: módulo superior del periférico MMIO.
- `PRUEBAS/`: adaptador prueba_tang.v, CST y TOP_TB.v (solo controlador puro).


## Secuencia del controlador

El módulo `TOP` usa `clk` a 27 MHz en esta placa, `rst_n` activo en bajo y `PS2_INIT` activo en alto. `PS2_CLK` y `PS2_DATA` son bidireccionales. Las salidas son `OUT[7:0]` y `PS2_DONE`.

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

El controlador recorre [CMD_MEM.v](TOP/CMD_MEM.v). Cada transmisión termina con `TX_DONE` y cada trama recibida con `RX_DONE`. El comando FF requiere tres recepciones, F2 requiere dos y el resto una. F4 habilita el envío automático.

Al comenzar cada paquete, START prepara MOStoNES. RX solicita una trama, RXW espera su recepción y CAP la entrega al convertidor. MTN_INC separa la carga del avance del contador. DECIDE vuelve a RX si faltan bytes. Con los cuatro bytes completos, DONE mantiene `PS2_DONE` en alto durante 30 ciclos (1,11 µs) y vuelve a START.

## Acciones NES

En cada paquete, [mtn_comp_xy.v](TOP/MOSTONES/mtn_comp_xy.v) compara la magnitud de cada eje con 80. Los valores ±80 quedan en reposo y ±81 activan la dirección. La rueda utiliza los cuatro bits bajos con signo del cuarto byte.

| Bit | Máscara | Acción | Dato |
|---|---|---|---|
| 7 | `0x80` | Derecha | X positivo |
| 6 | `0x40` | Izquierda | X negativo |
| 5 | `0x20` | Abajo | Y negativo |
| 4 | `0x10` | Arriba | Y positivo |
| 3 | `0x08` | Start | Z positivo |
| 2 | `0x04` | Select | Z negativo |
| 1 | `0x02` | B | Clic derecho |
| 0 | `0x01` | A | Clic izquierdo |

## Registros del SoC

[peripheral_ps2_mouse_mmio.v](peripheral_ps2_mouse_mmio.v) gestiona INIT y conecta el bus con [peripheral_ps2_mouse.v](peripheral_ps2_mouse.v). En la Nano 20K de pruebas, SOC.v selecciona la base `0x00490000` mediante `cs[10]`. El rango asignado al mouse en KUBIX es `0x440000–0x44FFFF`.

| Registro | Offset | Dirección de prueba | Bits | Acceso | Reset |
|---|---|---|---|---|---|
| INIT | `0x0C` | `0x0049000C` | 0 | R/W con wmask[0] | 0 |
| OUT | `0x10` | `0x00490010` | 7 a 0 | R | 0 |
| DONE | `0x14` | `0x00490014` | 0 | R | 0 |

El [driver C](../../../firmware/c/libfemtorv/hwmouse.c) ofrece `hw_mouse_set_init()`, `hw_mouse_get_init()`, `hw_mouse_out()` y `hw_mouse_done()`. El [programa de prueba](../../../firmware/c/test_mouse.c) escribe 0 y luego 1 en INIT. Con `MOUSE_REPORT_EVERY=0`, imprime al cambiar el byte. OUT conserva el último paquete completo. Si el mouse queda quieto, puede permanecer el valor anterior hasta el próximo reporte.

### Puertos del adaptador MMIO

| Puerto | Ancho | Dirección | Uso |
|---|---|---|---|
| clk, reset | 1 cada uno | Entrada | Reloj de 27 MHz y reset activo alto |
| cs, rd, wr | 1 cada uno | Entrada | Selección y control del bus |
| addr | 5 | Entrada | Offset en bytes |
| wmask | 4 | Entrada | Selección de bytes de escritura |
| d_in | 32 | Entrada | Datos de escritura |
| d_out | 32 | Salida | Datos de lectura |
| done | 1 | Salida | Pulso de paquete completo |
| clk_ps2, data_ps2 | 1 cada uno | Bidireccional | Pines externos 73 y 74 |

## Simulación

Desde `test_peripherals/rtl/cores/PS2_20K_Stream` ejecuta `make test`, `make test_mmio`, `make sim` o `make sim_post_syn`. Los bancos usan [mouse_packets.vh](PRUEBAS/mouse_packets.vh) y comprueban 17 paquetes, los límites de movimiento, el reposo, la duración de DONE y el arranque tras un reset a mitad de paquete.

## Prueba con LED

[prueba_tang.v](PRUEBAS/prueba_tang.v) conecta TOP directamente a los seis LED activos en bajo. S1 reinicia el barrido de un segundo. Al terminar el barrido se activa INIT. Cada indicador se mantiene unos 150 ms desde la última activación. La tabla indica el índice del vector `led` y el bit de OUT que enciende cada indicador.

| Índice | Pin | LED_MODE=0 | LED_MODE=1 |
|---|---|---|---|
| 0 | 15 | X+ (7) | Clic derecho (1) |
| 1 | 16 | X− (6) | Clic izquierdo (0) |
| 2 | 17 | Y+ (4) | X− (6) |
| 3 | 18 | Y− (5) | X+ (7) |
| 4 | 19 | Z− (2) | Z− (2) |
| 5 | 20 | Z+ (3) | Z+ (3) |

Desde esta carpeta, elige el modo y el destino de carga. El barrido del modo 0 recorre los índices de 0 a 5 y el modo 1 los recorre en orden inverso.

```sh
make bit LED_MODE=0    # Generar build/tang20k_mode0/prueba_tang.fs
make prog LED_MODE=0   # Cargar en SRAM
make prog LED_MODE=1   # Probar clics en SRAM
make flash LED_MODE=1  # Grabar en flash el montaje de LED
```
