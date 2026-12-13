# Mouse PS/2 con FemtoRV en Tang Primer 25K

La **Tang Primer 25K a 50 MHz** es la plataforma principal de integración con FemtoRV y KUBIX. La **Tang Nano 20K a 27 MHz** se utilizó durante el desarrollo para probar físicamente el controlador. Sus seis LED permitieron observar movimientos, rueda y clics en dos modos de prueba.

La [ficha de integración](cores/PS2_20K_Stream/INTEGRACION_ESTADO.txt) resume el cableado y el arranque. Consulta el [mapa NES y el ejemplo de lectura](cores/PS2_20K_Stream/README.md#mapa-de-out) para interpretar la UART. La consola final utiliza `0x440000–0x44FFFF`. Las direcciones absolutas de esta guía corresponden al SoC de pruebas independiente.

Desde la raíz del repositorio, entra en la carpeta de la placa. Se utiliza GNU Make, Python 3, Icarus Verilog con vvp y OSS CAD Suite 2026-07-24 (Yosys, nextpnr-himbaechel, gowin_pack y Verilator). La postsíntesis necesita g++ con soporte de corrutinas. Ajusta la ruta si instalaste la suite en otra ubicación.

```sh
cd test_peripherals/rtl_primer_25k
export MOUSE_OPEN_BIN="$HOME/gitPackages/digital-logic-design-tools/oss-cad-suite-2026-07-24/bin"
```

## Simulación a 50 MHz

| Comando desde esta carpeta | Comprobación |
|---|---|
| `make test` | Inicialización IntelliMouse, 17 paquetes, pulsos DONE de 30 ciclos, reposo y reset |
| `make test_mmio` | Mismos estímulos y lectura del último OUT, DONE y contador de paquetes |
| `make test_ps2_mouse` | Ejecuta test y test_mmio |
| `make sim` | Ejecuta test y guarda `cores/PS2_20K_Stream/build/TOP_TB.vcd` |
| `make sim_post_syn` | Verilator ejecuta el banco sobre la netlist GW5A de Yosys con E/S lógicas, sin retardos de ruta |
| `make test_primer_25k_mouse` | SoC, firmware y UART con resultados 01, 81 y 00 en el modo predeterminado |

Los bancos de TOP y MMIO incluyen `cores/PS2_20K_Stream/PRUEBAS/mouse_packets.vh`. Este archivo de cabecera Verilog contiene los estímulos y resultados esperados de la 25K. Debe acompañar a los bancos al copiar el proyecto. La versión de la Nano 20K tiene sus propios vectores.

El banco del SoC comprueba la UART automáticamente. Los antiguos bancos genéricos sim_quark y sim_irq se sustituyen en este flujo por test_primer_25k_mouse. El [banco del núcleo](cores/PS2_20K_Stream/README.md) describe los casos de movimiento.

## Síntesis y carga

```sh
make synth_ps2_mouse          # síntesis aislada del periférico
make build_tang_primer_25k   # SoC, enrutado y empaquetado
```

El segundo comando también es el objetivo predeterminado. El Makefile genera el RTL del mouse, compila SOC.v y soc_mouse_tang_primer_25k.v con las memorias del panel y firmware.hex, y usa mouse_tang_primer_25k.cst y sipeed_tang_primer_25k.sdc. El resultado es `build/primer25k_mouse/soc_mouse_tang_primer_25k.fs`.

Con openFPGALoader, elige `make configure_tang_primer_25k` para SRAM o `make flash_tang_primer_25k_mouse` para grabar y verificar la flash. Conecta CLK a G2, DATA a G1 y masa común, con señales compatibles con 3,3 V. Abre la UART a 57600 8N1 y pulsa S2 (H10). En el modo por defecto espera `OUT=01` con clic izquierdo y `OUT=00` al soltarlo. En reposo no se imprimen líneas nuevas. Si falta una herramienta revisa MOUSE_OPEN_BIN y el PATH.

## Reporte UART del mouse en Primer 25K

Desde `test_peripherals/rtl_primer_25k`, con la toolchain riscv64-unknown-elf instalada, elige un entero de
0 a 10 con `MOUSE_REPORT_EVERY`. Con `0`, el firmware imprime cuando cambia
`OUT`, como en la imagen incluida. Con `1` a `10`, imprime el último
`OUT` cada N paquetes completos, aunque el valor sea igual al anterior.

```sh
make build_tang_primer_25k_mouse MOUSE_REPORT_EVERY=10
make test_primer_25k_mouse MOUSE_REPORT_EVERY=10
```

El primer comando recompila el firmware y genera el bitstream en
`build/primer25k_mouse/report-10/`. Pase el mismo valor al objetivo
`configure_tang_primer_25k_mouse` para compilar y cargar esa configuración
en SRAM. El segundo comando simula 30 paquetes idénticos y comprueba las
líneas `OUT=` y el reposo. Con la UART disponible, N=2, N=3 y N=10
producen 15, 10 y 3 líneas, respectivamente.

Si llegan varios grupos completos mientras se imprime, el firmware emite
una sola línea con el último `OUT` y conserva los paquetes sobrantes para
el siguiente grupo. El registro MMIO de solo lectura `MOUSE_PACKET_COUNT`
(`0x00490018`) tiene 32 bits, aumenta una vez por paquete completo y vuelve
a cero con el reset.
