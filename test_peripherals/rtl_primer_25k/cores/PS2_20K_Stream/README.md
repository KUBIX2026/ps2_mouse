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

El adaptador `peripheral_ps2_mouse_mmio.v` conecta el bus del SoC con `peripheral_ps2_mouse.v`. La base de pruebas es `0x00490000`. La base reservada para la consola es `0x00440000`.

| Offset | Registro | Acceso | Reset |
|---|---|---|---|
| 0x0C | INIT, bit 0 | R/W con wmask[0] | 0 |
| 0x10 | OUT, bits 7 a 0 | R | 0 |
| 0x14 | DONE, bit 0 | R | 0 |
| 0x18 | Paquetes completos, 32 bits | R | 0 |

OUT conserva el último paquete. El contador permite distinguir reportes idénticos incluso cuando el sondeo pierde el pulso DONE de 600 ns.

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

Las direcciones están expresadas según el signo de los datos PS/2, no según coordenadas de una pantalla. Un paquete con desplazamientos nulos y sin botones produce OUT=0. En Stream Mode el mouse no tiene obligación de enviar un paquete de reposo. El OUT interno se limpia al preparar la siguiente recepción, mientras el registro MMIO conserva el último valor completo.
