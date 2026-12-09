# Mouse PS/2 con FemtoRV en la Tang Primer 25K

## Estado de las pruebas

- [x] Probado en la Tang Primer 25K a 50 MHz, según la prueba física del grupo.

La [ficha de integración](cores/PS2_20K_Stream/ENTREGA_25K.md) identifica el módulo Verilog principal y documenta los puertos, el mapa de registros y el archivo CST.

## Compilación y simulación

Desde la raíz del clon, en Bash sobre Linux con Python 3 y GNU Make, ejecutar:

```sh
cd rtl_primer_25k
# Ajustar a la instalación local de OSS CAD Suite 2026-07-24.
export MOUSE_OPEN_BIN="$HOME/gitPackages/digital-logic-design-tools/oss-cad-suite-2026-07-24/bin"
export PATH="$MOUSE_OPEN_BIN:$PATH"
make test_primer_25k_mouse
make -B build_tang_primer_25k
```

La prueba integrada simula FemtoRV, el firmware y la UART. La compilación prepara las fuentes del controlador con `prepare_soc_sources.py`, incorpora el adaptador MMIO, `SOC.v` y `soc_mouse_tang_primer_25k.v`, y copia la imagen incluida `firmware.hex` y las memorias del panel. Yosys sintetiza, nextpnr coloca y enruta con `mouse_tang_primer_25k.cst` y `sipeed_tang_primer_25k.sdc`, y `gowin_pack` genera `build/primer25k_mouse/soc_mouse_tang_primer_25k.fs`. La opción `-B` reconstruye aun si el clon contiene artefactos compilados. Para sintetizar sólo el controlador, desde la misma carpeta ejecutar `make synth_ps2_mouse MOUSE_CLK_MHZ=50`.

Herramientas identificadas en el entorno del proyecto: Yosys 0.67+92, nextpnr-himbaechel 0.10-98-gda46844c y gowin_pack de la distribución indicada. Se usaron también Icarus Verilog/vvp, Python 3, GNU Make y openFPGALoader. El entorno local consultado tiene Icarus 13.0 de desarrollo, Python 3.7.16, Make 4.2.1 y openFPGALoader 0.11.0. Para compilar el SoC basta la imagen de firmware incluida.

Para simular el controlador por separado, desde la raíz del clon:

```sh
cd rtl_primer_25k/cores/PS2_20K_Stream
make sim
make sim_post_syn
```

La simulación postsíntesis usa pines lógicos de tres estados y excluye los pads físicos y los retardos de enrutado. El segundo comando sintetiza TOP para GW5A y ejecuta el mismo banco de 16 paquetes sobre la netlist con los modelos funcionales de Gowin. Usa la variable `MOUSE_OPEN_BIN` indicada arriba. La postsíntesis requiere Verilator 5.051 (incluido en esa distribución) y g++ con soporte de corrutinas. Icarus ejecuta la simulación RTL.

## Carga en placa y comprobación

Con la placa conectada por USB y el mouse conectado según el CST, ejecutar desde `rtl_primer_25k/`:

```sh
make configure_tang_primer_25k_mouse   # SRAM
# Para instalación persistente en la flash:
make flash_tang_primer_25k_mouse
```

Abrir la UART de la placa a **57600, 8N1**, sin control de flujo, y pulsar y soltar S2. El programa imprime `MOUSE 00490000: INIT por C, ultimo paquete` y, en reposo inicial, `OUT=00`. Pulsar sólo el botón izquierdo produce `OUT=01` y soltarlo produce `OUT=00`. La UART imprime cambios. La advertencia de ancho de puertos del panel puede aparecer durante la compilación. Un error 127 de nextpnr indica que falta el ejecutable o se está usando otra carpeta o instalación.

## Integración con el juego

El SoC usa un reloj de 50 MHz. El mouse se conecta a G2 (CLK) y G1 (DATA), ambos bidireccionales, con pull-up a 3,3 V. S2 en H10 activa el reset al pulsarlo.

La simulación del SoC utiliza la base `0x00490000` del SoC de pruebas. El firmware de demostración y el bitstream de ese SoC usan el mismo mapa. Para la **implementación final**, el rango asignado al mouse es **`0x440000–0x44FFFF`**. Para integrar el mouse, ajustar el decodificador del SoC y el firmware a esa base. En el SoC de demostración, el decodificador ya asigna `0x00440000–0x0044FFFF` a BIN2BCD. Resolver esa asignación antes de reutilizar ese mapa para la consola.

| Registro | Dirección de pruebas | Dirección final |
|---|---|---|
| INIT | `0x0049000C` | `0x0044000C` |
| OUT | `0x00490010` | `0x00440010` |
| DONE | `0x00490014` | `0x00440014` |

El firmware escribe 1 en INIT para iniciar la secuencia IntelliMouse. El juego lee OUT para obtener los botones, las direcciones y la rueda. DONE dura 30 ciclos. Los tres registros vuelven a cero al reset.

El reporte de la implementación completa registra 2653 LUT4, 6 BSRAM y una frecuencia máxima estimada de 78,77 MHz. La ficha del periférico incluye la lista de puertos, el mapa de bits, los permisos y los pines. [Ficha del periférico](cores/PS2_20K_Stream/ENTREGA_25K.md) · [Reporte de enrutado](build/primer25k_mouse/pnr.log)


## Pendientes de entrega

- Incluir los fuentes del driver C y del programa de prueba con sus dependencias. El repositorio incluye la imagen ejecutable `firmware.hex` y esta guía documenta la salida esperada por UART.
- Adjuntar una captura, foto o registro de la prueba física en la Tang Primer 25K.
- Confirmar quién del grupo participará en la integración y las pruebas de la consola.
