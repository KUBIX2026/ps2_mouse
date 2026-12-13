# Controlador PS/2 del mouse de la Primer 25K

Ejecuta estos comandos desde `test_peripherals/rtl_primer_25k/cores/PS2_20K_Stream`. Para las herramientas, el SoC y la programación consulta la [guía de la placa](../../Readme.md).

```sh
make test          # TOP a 50 MHz
make test_mmio     # periférico con bus registrado
make sim           # TOP con captura VCD
make sim_post_syn  # netlist funcional de TOP para GW5A
```

Los bancos usan [los mismos vectores](PRUEBAS/mouse_packets.vh). La magnitud de cada eje debe superar 50. El tercer paquete (X=1) da 00. Tanto +50 como −50 dan 00. Con +51 y −51 se espera 80 y 40 en X, 10 y 20 en Y. Se comprueban 17 paquetes, un pulso DONE de 30 ciclos por paquete y un segundo arranque tras interrumpir un paquete con reset.

## Inicialización y registros

El firmware escribe 1 en INIT. El controlador envía `FF F3 C8 F3 64 F3 50 F2 F4`, comprueba las respuestas y usa paquetes de tres bytes con ID 00 o cuatro con ID 03. Los vectores compartidos simulan ID 03. Tras F4, el mouse inicia cada transmisión.

El adaptador `peripheral_ps2_mouse_mmio.v` conecta el bus del SoC con `peripheral_ps2_mouse.v`. La base de pruebas es `0x00490000`. La implementación final de KUBIX utiliza el rango `0x440000–0x44FFFF` para el mouse. Los offsets siguientes corresponden al SoC de pruebas.

| Offset | Registro | Acceso | Reset |
|---|---|---|---|
| 0x0C | INIT, bit 0 | R/W con wmask[0] | 0 |
| 0x10 | OUT, bits 7 a 0 | R | 0 |
| 0x14 | DONE, bit 0 | R | 0 |
| 0x18 | Paquetes completos, 32 bits | R | 0 |

OUT conserva el último paquete. El contador permite distinguir reportes idénticos incluso cuando el sondeo pierde el pulso DONE de 600 ns.

## Mapa de OUT

El byte `OUT` sigue la [sección 7 de nes_controller](https://github.com/KUBIX2026/nes_controller#7-interfaz-con-la-cpu). Cada bit activo vale 1 y se pueden combinar acciones. Por ejemplo, derecha y clic izquierdo producen `0x81`.

| Bit | Máscara | Acción NES | Entrada del mouse | Dato PS/2 |
|---|---|---|---|---|
| 7 | `0x80` | Derecha | Movimiento a la derecha | X positivo |
| 6 | `0x40` | Izquierda | Movimiento a la izquierda | X negativo |
| 5 | `0x20` | Abajo | Movimiento hacia abajo | Y negativo |
| 4 | `0x10` | Arriba | Movimiento hacia arriba | Y positivo |
| 3 | `0x08` | Start | Rueda hacia arriba | Z positivo |
| 2 | `0x04` | Select | Rueda hacia abajo | Z negativo |
| 1 | `0x02` | B | Clic derecho | Botón derecho |
| 0 | `0x01` | A | Clic izquierdo | Botón izquierdo |

La columna de entrada indica el gesto previsto para el juego. La sección 7 define las máscaras NES. El signo de la rueda se comprueba por separado en `mtn_out.v` y en la simulación con Z = +1 y Z = −1. Para verificar el sentido físico del mouse conectado, gira la rueda en cada sentido sin mover el mouse ni pulsar botones y compara la UART con la tabla.

## Lectura desde el juego

Cada paquete completo actualiza `OUT` e incrementa `MOUSE_PACKET_COUNT` una vez. `DONE` dura 30 ciclos a 50 MHz (600 ns). Aunque el procesador lea después del pulso, puede consultar el contador y el último byte. Leer estos registros no los borra.

| Momento | Contador | OUT | Qué ocurrió |
|---|---|---|---|
| Primera lectura | 40 | `0x00` | Sin botones |
| Entre lecturas | 41 | `0x01` | Se pulsó A |
| Entre lecturas | 42 | `0x00` | Se soltó A |
| Segunda lectura | 42 | `0x00` | Hay dos paquetes nuevos y el último indica que A está suelto |

La FPGA recibió ambos paquetes. El contador permite detectar que llegaron dos, pero el segundo reemplazó al primero en `OUT`. El juego no puede reconstruir el clic a partir del último byte. No hay FIFO de paquetes ni interrupción del mouse.

Para leer un valor coherente, lee el contador, luego `OUT` y de nuevo el contador. Repite si los dos conteos difieren. Calcula la diferencia respecto del último conteo atendido con enteros de 32 bits sin signo. Tras un reset, vuelve a tomar la referencia.

- Si la diferencia es cero, evita repetir el desplazamiento anterior. En modo Stream el mouse puede quedar en silencio al detenerse. Un botón puede seguir presionado.
- Si es uno, procesa el paquete aunque coincida con el byte anterior.
- Si es mayor que uno, solo conoces el contenido del último paquete. No asumas que los anteriores fueron idénticos.

La salida UART de [test_mouse.c](../../../firmware/c/test_mouse.c) tiene su propio criterio. Con `MOUSE_REPORT_EVERY=0` imprime al cambiar el byte. Con valores de 1 a 10 usa el contador para agrupar paquetes. Si se acumulan varios grupos durante una impresión, emite una sola línea con el último valor. Contar líneas de UART no permite medir por sí solo cuántos paquetes recibió la FPGA.
