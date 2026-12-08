

#  Interfaz de Mouse PS/2

## Reproducir la prueba de consola en Tang Primer 25K

**Estado: probado en la Tang Primer 25K**, según la prueba física del grupo. La versión de consola está en `rtl_primer_25k/`. El directorio `rtl/` corresponde a la Nano 20K. La [ficha de integración](rtl_primer_25k/cores/PS2_20K_Stream/ENTREGA_25K.md) describe los puertos, registros, pines y pendientes de entrega.

Desde la raíz del clon, en Bash sobre Linux con Python 3 y GNU Make, ejecutar:

```sh
cd rtl_primer_25k
# Ajustar a la instalación local de OSS CAD Suite 2026-07-24.
export MOUSE_OPEN_BIN="$HOME/gitPackages/digital-logic-design-tools/oss-cad-suite-2026-07-24/bin"
export PATH="$MOUSE_OPEN_BIN:$PATH"
make test_primer_25k_mouse
make -B build_tang_primer_25k
```

La prueba de la placa simula FemtoRV, el firmware y la UART. La compilación prepara las fuentes del controlador con `prepare_soc_sources.py`, incorpora el adaptador MMIO, `SOC.v` y `soc_mouse_tang_primer_25k.v`, y copia la imagen incluida `firmware.hex` y las memorias del panel. Yosys sintetiza, nextpnr coloca y enruta con `mouse_tang_primer_25k.cst` y `sipeed_tang_primer_25k.sdc`, y `gowin_pack` genera `build/primer25k_mouse/soc_mouse_tang_primer_25k.fs`. La opción `-B` reconstruye aun si el clon contiene artefactos compilados. Para sintetizar sólo el controlador, desde la misma carpeta ejecutar `make synth_ps2_mouse MOUSE_CLK_MHZ=50`.

Herramientas identificadas en el entorno del proyecto: Yosys 0.67+92, nextpnr-himbaechel 0.10-98-gda46844c y gowin_pack de la distribución indicada. Se usaron también Icarus Verilog/vvp, Python 3, GNU Make y openFPGALoader. El entorno local consultado tiene Icarus 13.0 de desarrollo, Python 3.7.16, Make 4.2.1 y openFPGALoader 0.11.0. Para compilar el SoC basta la imagen de firmware incluida.

Para simular el controlador por separado, desde la raíz del clon:

```sh
cd rtl_primer_25k/cores/PS2_20K_Stream
make sim
make sim_post_syn
```

El segundo comando sintetiza TOP para GW5A y ejecuta el mismo banco de 16 paquetes sobre la netlist con los modelos funcionales de Gowin. Usa la variable `MOUSE_OPEN_BIN` indicada arriba. Los avisos de Icarus sobre comprobaciones de tiempo de la biblioteca son esperables en esta simulación funcional.

Con la placa conectada por USB y el mouse conectado según el CST, ejecutar desde `rtl_primer_25k/`:

```sh
make configure_tang_primer_25k_mouse   # SRAM
# Para instalación persistente en la flash:
make flash_tang_primer_25k_mouse
```

Abrir la UART de la placa a **57600, 8N1**, sin control de flujo, y pulsar y soltar S2. El programa imprime `MOUSE 00490000: INIT por C, ultimo paquete` y, en reposo inicial, `OUT=00`. Pulsar sólo el botón izquierdo produce `OUT=01` y soltarlo produce `OUT=00`. La UART imprime cambios. La advertencia de ancho de puertos del panel puede aparecer durante la compilación. Un error 127 de nextpnr indica que falta el ejecutable o se está usando otra carpeta o instalación.

## Índice

## Índice

- [Descripción](#descripción)
- [Control de la consola](#control-de-la-consola)
- [Conexiones](#conexiones)
- [Funcionamiento en Mouse](#funcionamiento-en-mouse)
- [Detalles del Microsoft IntelliMouse](#detalles-del-microsoft-intellimouse)
- [Interpretación de los datos](#interpretación-de-los-datos)

<details>
<summary>Secuencia de inicialización del mouse PS/2 Microsoft IntelliMouse</summary>

- [Descripción de la secuencia](#descripción-de-la-secuencia)

</details>

- [Conexiones físicas del dispositivo](#conexiones-fisicas-del-dispositivo)

<details>
<summary>Modos de operación</summary>

- [Reset Mode](#reset-mode)
- [Remote Mode](#remote-mode)
- [Stream Mode](#stream-mode)
- [Wrap Mode](#wrap-mode)

</details>

- [Comandos principales para el host](#comandos-principales-para-el-host)
- [Códigos principales del Mouse](#códigos-principales-del-mouse)
- [Diseño del controlador para el proyecto](#diseño-del-controlador-para-el-proyecto)

<details>
<summary>Diagramas del controlador</summary>

- [Diagrama de flujo del ratón](#diagrama-de-flujo-del-raton)
- [Funcionamiento General](#funcionamiento-general-del-controlador-ps2-para-el-mouse)
- [Setup del mouse](#funcionamiento-del-setup-del-mouse-ps2)
- [Lectura de datos](#diagramas-para-lectura-de-datos-del-mouse)
- [Envío de datos](#diagramas-para-envio-de-datos-al-mouse)
- [Conversión a NES](#diagramas-para-conversion-de-datos-a-salida-de-nes)
- [Periférico para el procesador](#periferico-para-el-procesador)

</details>

- [Referencias](#referencias)
- [Integrantes](#integrantes)

##  Descripción

Este proyecto implementa la comunicación entre un mouse y un sistema anfitrión utilizando el protocolo **PS/2**.

El objetivo es utilizar un mouse PS/2 como periférico de entrada para una consola de videojuegos, interpretando los datos enviados por el mouse para obtener información sobre el movimiento y el estado de sus botones.



##  Control de la consola


<img src="imagenes/control.png" width="1000" alt="Conexiones del dispositivo ps/2">



##  Conexiones

La comunicación PS/2 utiliza dos señales principales:

- **Clock:** señal de reloj.
- **Data:** transmisión de datos de 12 bits.

<img src="imagenes/cajanegra.png" width="1000" alt="Conexiones del dispositivo ps/2">

El protocolo permite comunicación bidireccional, por lo que el sistema anfitrión también puede enviar comandos al mouse.

---

##  Funcionamiento en Mouse

El mouse PS/2 utiliza una comunicación serial síncrona entre el dispositivo y el sistema anfitrión.

Cuando el ratón PS2 envía información, debe enviar tres paquetes de datos consecutivos. Cada paquete contiene información diferente sobre el botón pulsado, el movimiento y la dirección del mismo.

Al encenderse, el mouse realiza un proceso de autodiagnóstico denominado **BAT (Basic Assurance Test)**.

Si el diagnóstico es exitoso, el mouse envía un código de confirmacion:

```text
0xAA
```

Posteriormente envía su identificador:

```text
0x000
```

El identificador `0x00` corresponde al mouse PS/2 estándar.

---


## Detalles del Microsoft IntelliMouse

El mouse a utilizar necesita un procedimiento de setup para llegar a un modo de Microsoft IntelliMouse, el cual proporciona información sobre:

<table>
  <thead>
    <tr>
      <th></th>
      <th>Bit 7</th>
      <th>Bit 6</th>
      <th>Bit 5</th>
      <th>Bit 4</th>
      <th>Bit 3</th>
      <th>Bit 2</th>
      <th>Bit 1</th>
      <th>Bit 0</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><b>Byte 1</b></td>
      <td>Y overflow</td>
      <td>X overflow</td>
      <td>Y sign bit</td>
      <td>X sign bit</td>
      <td>Always 1</td>
      <td>Middle Btn</td>
      <td>Right Btn</td>
      <td>Left Btn</td>
    </tr>
    <tr>
      <td><b>Byte 2</b></td>
      <td colspan="8" align="center">X Movement</td>
    </tr>
    <tr>
      <td><b>Byte 3</b></td>
      <td colspan="8" align="center">Y Movement</td>
    </tr>
    <tr>
      <td><b>Byte 4</b></td>
      <td colspan="8" align="center">Z Movement</td>
    </tr>
  </tbody>
</table>

##  Interpretación de los datos

El primer byte permite determinar el estado de los botones y el signo del movimiento.

El rango de movimiento representable para X y Y es:

```text
-255 a +255
```
El cuarto byte representa el movimiento de la rueda mediante un valor de **4 bits en complemento a dos**.

```text
Bit 7|6|5|4 → Extensión de signo
Bit 3    ---→ Z3
Bit 2    ---→ Z2
Bit 1    ---→ Z1
Bit 0    ---→ Z0
```
El un rango de

```text
-8 a +7
```

El envió y recepción de datos tienen la siguiente forma de onda:

<img src="imagenes/señales.png" width="800" alt="Especificaciones de señal del ps/2">

---

## Secuencia de inicialización del mouse PS/2 Microsoft IntelliMouse

Para activar el modo Microsoft IntelliMouse se debe seguir la siguiente secuencia:


```mermaid
sequenceDiagram
    participant H as Host
    participant M as Mouse

    H->>M: FF - Reset
    M-->>H: FA - ACK
    M-->>H: AA - Self-test OK
    M-->>H: 00 - ID inicial

    H->>M: F3 - Configurar muestreo
    H->>M: C8, 64, 50 - Secuencia para rueda
    M-->>H: FA - ACK después de cada dato

    H->>M: F2 - Consultar ID
    M-->>H: FA, 03 - Mouse con rueda

    H->>M: F4 - Enable data reporting
    M-->>H: FA - ACK

    M-->>H: Paquete de 4 bytes
```

### Descripción de la secuencia

- **FF – Reset:** reinicia el mouse.
- **FA – ACK:** confirma la recepción y aceptación de un comando.
- **AA – Self-test OK:** indica que el autotest terminó correctamente.
- **00 – ID inicial:** identifica el dispositivo antes de configurar el modo de rueda.
- **F3 – Configurar muestreo:** permite enviar la secuencia especial de velocidades `200 (F3 C8), 100 (F3 64), 80 (F3 50)` para activar el modo IntelliMouse.
- **F2 – Consultar ID:** permite verificar el modo de funcionamiento; `0x03` identifica el modo con rueda.
- **F4 – Enable data reporting:** habilita el envío automático de datos.
- **Paquete de 4 bytes:** contiene el estado de los tres botones, los desplazamientos X/Y y el movimiento de la rueda.





## Conexiones fisicas del dispositivo

El ps/2 del mouse consta de un conector de 5 o 6 pines (dependiendo del dispositivo), los cuales asignan 4 pines en ambos casos, y es posible usar un adaptador de uno a otro, o lograr usar algún pin para otro proposito.

<img src="imagenes/conexiones1.png" width="300" alt="Conexiones del dispositivo ps/2">

<img src="imagenes/conexiones2.png" width="300" alt="Conexiones del dispositivo ps/2">










##  Modos de operación

El protocolo PS/2 contempla diferentes modos de funcionamiento:

### Reset Mode
Se utiliza durante el encendido del mouse o cuando recibe el comando:

```text
0xFF
```

El mouse realiza el diagnóstico BAT y restablece sus parámetros.

* **Sample Rate:** 100 samples/sec
* **Resolution:** 4 counts/mm
* **Scaling:** 1:1
* **Data Reporting:** Disabled

### Remote Mode

Funciona para enviar comandos al mouse, en caso de estar en el **stream mode** anteriormente, se debe mantener el clock en LOW por un tiempo para no tener interrupciones en la comunicacion bidireccional


### Stream Mode
Es el modo utilizado normalmente.

El mouse transmite información cuando detecta:

- Movimiento.
- Cambio en el estado de un botón.

### Wrap Mode
Es un modo utilizado principalmente para comprobar la comunicación entre el mouse y el sistema anfitrión, donde regresa cualquier byte enviado.


##  Comandos principales para el host

| Comando | Función |
|--------:|---------|
| `0xFF` | Reset |
| `0xFE` | Resend |
| `0xF6` | Restaurar valores predeterminados |
| `0xF5` | Deshabilitar transmisión de datos |
| `0xF4` | Habilitar transmisión de datos |
| `0xF3` | Configurar frecuencia de muestreo |
| `0xF2` | Obtener ID del dispositivo |
| `0xF0` | Activar Remote Mode |
| `0xEE` | Activar Wrap Mode |
| `0xEC` | Salir de Wrap Mode |
| `0xE8` | Configurar resolución |
| `0xE7` | Escalamiento 2:1 |
| `0xE6` | Escalamiento 1:1 |


##  Códigos principales del Mouse

| Comando | Función |
|---:|---|
| `0xFA` | ACK (Acknowledge) |
| `0xFE` | RESEND | 
| `0xFC` | ERROR / BAT Failed | 
| `0xAA` | BAT Passed | 
| `0x00` | Mouse PS/2 estándar | 
| `0x03` | IntelliMouse | 

### Diagrama para Respuestas del mouse

Hay un procedimiento de verificación ante las confirmaciones del mouse despues de cada comando.

<img src="imagenes/error.png" width="400" alt="Conexiones del dispositivo ps/2">


##  Diseño del controlador para el proyecto

En este proyecto, el sistema debe realizar:

1. Inicializar la interfaz PS/2 en modo IntelliMouse.
2. Capacidad de enviar comandos al dispositivo (mouse).
3. Recibir los cuatro bytes del paquete.
4. Extraer los valores de X, Y y Z.
5. Convertir estos datos como entradas para la consola.

#### Consideraciones generales

Para el procedimiento de este proyecto, se llevara a cabo el diseño de un sistema mas simplificado, a comparacion de las planteacion inicial del controlador ps/2.

##### Verificaciones en setup y recepcion/envio

El ambiente donde se va a aplicar este controlador, es un lugar muy poco propenso a ruido de señal y errores varios, en lo que se decide principalmente recortar todos los procesos de confirmacion del mouse, en lo que se decide llevar el set-up sin verificacion alguna, teniendo la seguridad de que no habra algun problema en ese mismo procedimiento. Esto incluye tambien las verificaciones de paridad.

El unico metodo que se va a establecer ante algun error en el sistema sera el reset, el cual conllevara a un reinicio total de todo el procedimiento, partiendo nuevamente desde el setup.


##### Ajustes del dispositivo

No se haran ajustes de escala ni muestreo al dispositivo, entonces tampoco sera contemplado en el proceso de setup.

#### Planteamiento General

El controlador conllevara principalmente 3 bloques, los cuales son:

* RECEPCION O LECTURA (RX)
* TRANSMISION O ESCRITURA (TX)
* CONVERTIDOR MOUSE A NES (MOStoNES)

Donde se busca enviar desde un bloque de memoria de forma secuencial los comandos al bloque (TX), el cual al activarse realizara su respectivo envio al mouse. Despues sel set-up inicial, se activara de forma perpetua la recepcion de datos (RX), la cual debera llevar un proceso secuencial donde se deben leer los 4 bytes, los cuales seran convertidos a nuestra salida.

#### Sobre la conversion de MOUSE a NES

Para la conversion de los datos, se opto por basarse en los signos de los movimientos X Y Z, junto al estado de los dos botones, esto para tener una salida directa sin necesidad de calculos para determinar que accion se esta ejerciendo.

Una consideracion a tomar a partir del planteamiento anterior, fue la necesidad de determinar un estado donde no se realiza ningun input, aspecto el cual viene ligado a la sensibilidad de los mismos inputs, donde se opto por realizar un calculo independiente en X, Y, y Z, en el cual se debe pasar un cierto rango de desplazamiento para que el valor sea contado como un input, una solucion eficaz ante el problema de la sensibilidad del mouse, el cual detecta movimientos excesivamente pequeños, ademas de complementar el proceso de conversion planteado anteriormente.

Este proceso es la justificacion del por que se realiza un bloque de MOStoNES independiente a RX y TX.

#### Salida adaptada a un Control NES, basada en el OUTPUT del MOUSE

<table>
  <thead>
    <tr>
      <th></th>
      <th>Bit 7</th>
      <th>Bit 6</th>
      <th>Bit 5</th>
      <th>Bit 4</th>
      <th>Bit 3</th>
      <th>Bit 2</th>
      <th>Bit 1</th>
      <th>Bit 0</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><b>Botón</b></td>
      <td>Derecha</td>
      <td>Izquierda</td>
      <td>Abajo</td>
      <td>Arriba</td>
      <td>Start</td>
      <td>Select</td>
      <td>B</td>
      <td>A</td>
    </tr>
    <tr>
      <td><b>OUT</b></td>
      <td>~X sign bit</td>
      <td>X sign bit</td>
      <td>Y sign bit</td>
      <td>~Y sign bit</td>
      <td>Z sign bit</td>
      <td>~Z sign bit</td>
      <td>Right Btn</td>
      <td>Left Btn</td>
    </tr>
  </tbody>
</table>
---



## Diagrama de flujo del raton

### Funcionamiento General del controlador PS/2 para el mouse.

<img src="imagenes/ps2.svg" width="600" alt="Funcionamiento del setup del raton en el proyecto">

### Funcionamiento del setup del mouse PS/2.



<img src="imagenes/setup.svg" width="150" alt="Funcionamiento del setup del raton en el proyecto">
<img src="imagenes/ps2.svg" width="600" alt="Funcionamiento del setup del raton en el proyecto">

### Diagramas para Lectura de datos del mouse


<img src="imagenes/flujolectura.svg" width="400" alt="Funcionamiento de la lectura de datos en el proyecto">
<img src="imagenes/lectura.svg" width="600" alt="Bloques del controlador de la lectura de datos">

### Diagramas para envio de datos al mouse

<img src="imagenes/flujoescritura.svg" width="400" alt="Funcionamiento de la escritura de datos en el proyecto">
<img src="imagenes/escritura.svg" width="600" alt="Bloques del controlador de la escritura de datos">

### Diagramas para conversion de datos a salida de NES

<img src="imagenes/flujoMOStoNES.svg" width="400" alt="Funcionamiento de la escritura de datos en el proyecto">
<img src="Diagramas/DiagramadeBloquesMOStoNES.drawio.svg" width="600" alt="Bloques del controlador de la escritura de datos">

### Periferico para el procesador 

El rango de memoria asignado para este dispositivo es `0x00490000 - 0x0049FFFF`.





##  Referencias

- Adam Chapweske, **PS/2 Mouse Interfacing**  
  https://isdaman.com/alsos/hardware/mouse/ps2interface.htm

- PS/2 Mouse Protocol  
  https://wiki.osdev.org/PS/2_Mouse

---

##  Integrantes

1. Daniel Gustavo Arango Yela
2. Juan Sebastián Rincon Aguilera
3. David Fernando Fúquene Alvarez

---
