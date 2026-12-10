#include <femtorv32.h>
#include <peripheral_registers.h>

#ifndef MOUSE_REPORT_EVERY
#define MOUSE_REPORT_EVERY 0
#endif

_Static_assert(MOUSE_REPORT_EVERY >= 0 && MOUSE_REPORT_EVERY <= 10,
               "MOUSE_REPORT_EVERY debe ser un entero de 0 a 10");

#if MOUSE_REPORT_EVERY > 0
static _Noreturn void report_packets(void)
{
    uint32_t count = 0;
    uint8_t previous = 0;
    unsigned repeats = 0;
    int pending = 0;
    static char line[] = "OUT=00\r\n";
    unsigned next_byte = sizeof(line) - 1;
    static const char hex[] = "0123456789ABCDEF";

    for (;;) {
        uint32_t packets = hw_mouse_read(MOUSE_PACKET_COUNT);
        if (packets != count) {
            uint8_t current = hw_mouse_out();
            if (packets != hw_mouse_read(MOUSE_PACKET_COUNT))
                continue;

            count = packets;
            if (current == 0 || current != previous) {
                previous = current;
                repeats = 0;
                pending = current != 0;
            } else if (++repeats == MOUSE_REPORT_EVERY) {
                repeats = 0;
                pending = 1;
            }
        }

        // Sondear el mouse entre bytes. Una sola linea pendiente usa el OUT
        // mas reciente, y la linea en curso conserva su valor hasta el final.
        if (UART_CTRL_REG & UART_TX_BUSY)
            continue;
        if (next_byte == sizeof(line) - 1 && pending) {
            line[4] = hex[previous >> 4];
            line[5] = hex[previous & 0x0f];
            next_byte = 0;
            pending = 0;
        }
        if (next_byte < sizeof(line) - 1) {
            UART_DATA_REG = line[next_byte++];
            UART_CTRL_REG = UART_TX_WR;
            UART_CTRL_REG = 0;
        }
    }
}
#endif

int main(void)
{
    hw_mouse_set_init(0);
    print_string("MOUSE 00490000: INIT por C, ultimo paquete\r\n");
    hw_mouse_set_init(1); /* iniciar; el registro conserva este nivel */
    if (hw_mouse_get_init() != 1u) {
        print_string("ERROR INIT\r\n");
        for (;;) {}
    }

#if MOUSE_REPORT_EVERY > 0
    report_packets();
#else
    uint8_t previous = 0xffu;
    for (;;) {
        uint8_t current = hw_mouse_out();
        if (current != previous) {
            previous = current;
            if (current == 0)
                continue;
            print_string("OUT=");
            print_hex_digits(current, 2);
            print_string("\r\n");
        }
    }
#endif
}
