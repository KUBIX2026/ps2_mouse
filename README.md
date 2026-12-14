# Mouse PS/2 para la Tang Nano 20K

La **Tang Nano 20K a 27 MHz** es la placa de referencia de esta guía. Durante las pruebas físicas usamos sus seis LED para observar desplazamientos, rueda y clics. Con el SoC FemtoRV, el mismo controlador entrega un byte de acciones al juego y el firmware muestra los cambios por UART.

- [Simular, compilar y cargar en la Nano 20K](test_peripherals/rtl/Readme.md)
- [Prueba con los seis LED](test_peripherals/rtl/cores/PS2_20K_Stream/README.md#prueba-con-led)
- [Registros del mouse y lectura desde C](test_peripherals/rtl/cores/PS2_20K_Stream/README.md#registros-del-soc)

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

En la Nano 20K, conecta el reloj PS/2 al pin **73**, los datos al **74** y comparte GND. Ambos pines usan LVCMOS33 con resistencias de polarización externas a 3,3 V.

- **Clock:** señal de reloj.
- **Data:** línea bidireccional. Cada trama del mouse contiene 11 bits (inicio, ocho datos, paridad y parada).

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

### Funcionamiento en la Nano 20K

El botón S1 reinicia el sistema. En la prueba con LED, el adaptador activa `PS2_INIT` al terminar el barrido inicial. En el SoC, el programa en C escribe el registro `INIT`. A partir de esa señal, el controlador espera unos 20 ms antes del primer comando.

1. **Escritura (TX).** El controlador recorre la memoria de comandos. Envía `FF` y la secuencia `F3 C8 F3 64 F3 50` para activar IntelliMouse. Después envía `F2` para solicitar el identificador y `F4` para habilitar los reportes automáticos.
2. **Lectura (RX).** Durante la configuración, la máquina principal avanza al recibir `RX_DONE` por cada trama esperada. En modo Stream, el mouse inicia los reportes. Cada paquete contiene cuatro bytes en este orden — estado, X, Y y rueda.
3. **Conversión (MOStoNES).** Cada byte se carga en su turno. Al completar el paquete, el controlador señala `PS2_DONE` durante 30 ciclos (aproximadamente 1,11 µs) y se prepara para recibir el siguiente.

#### Conversión del mouse a controles NES

En la Nano 20K, MOStoNES evalúa cada paquete por separado. Para X e Y activa la dirección cuando la magnitud del eje supera 80. Por ejemplo, X = +80 deja el bit de derecha en cero y X = +81 lo activa. Para la rueda usa el signo del desplazamiento cuando es distinto de cero. Los clics se leen del primer byte.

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

## Diagrama de flujo del raton

### Funcionamiento General del controlador PS/2 para el mouse.

<img src="imagenes/ps2mousebloquegeneral.drawio.svg" width="600" alt="Funcionamiento del setup del raton en el proyecto">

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

### Diagrama de estados del módulo de Escritura

<img src="Diagramas/Diagrama de Estados - ESCRITURA.svg" width="800" alt="Diagrama de estados del módulo de Escritura">

### Diagrama de estados del módulo de Lectura

<img src="Diagramas/Diagrama de Estados - LECTURA.svg" width="800" alt="Diagrama de estados del módulo de Lectura">

### Diagrama de estados del módulo MOStoNES

<img src="Diagramas/Diagrama de Estados - MOStoNES.svg" width="800" alt="Diagrama de estados del módulo MOStoNES">

### Diagrama de estados General

<img src="Diagramas/Diagrama de Estados - GENERAL.svg" width="800" alt="Diagrama de estados General">

### Periferico para el procesador 

En la implementación final de KUBIX, el mouse ocupa `0x440000–0x44FFFF`. El SoC de pruebas de este repositorio usa `0x00490000` como base para simulación y pruebas independientes.

En la Nano 20K, el registro `OUT` conserva el último paquete completo. El programa [test_mouse.c](test_peripherals/firmware/c/test_mouse.c) consulta ese byte e imprime los cambios por UART a 57600 8N1. Un clic izquierdo sin movimiento produce `OUT=01` y soltarlo produce `OUT=00`. Consulta el [mapa de registros](test_peripherals/rtl/cores/PS2_20K_Stream/README.md#registros-del-soc).

La [guía de la Tang Primer 25K](test_peripherals/rtl_primer_25k/Readme.md) documenta la variante de 50 MHz por separado.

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
