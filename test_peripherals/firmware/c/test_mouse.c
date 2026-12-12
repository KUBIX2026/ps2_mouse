#include <femtorv32.h>
#include <peripheral_registers.h>

#ifndef MOUSE_REPORT_EVERY
#define MOUSE_REPORT_EVERY 0
#endif

_Static_assert(MOUSE_REPORT_EVERY >= 0 && MOUSE_REPORT_EVERY <= 10,
               "MOUSE_REPORT_EVERY debe ser un entero de 0 a 10");

static void print_mouse_out(uint8_t out)
{
    print_string("OUT=");
    print_hex_digits(out, 2);
    print_string("\r\n");
}

int main(void)
{
#if MOUSE_REPORT_EVERY == 0
    uint8_t previous = 0xffu;
#else
    uint32_t consumed = hw_mouse_read(MOUSE_PACKET_COUNT);
#endif
    hw_mouse_set_init(0);
    print_string("MOUSE 00490000: INIT por C, ultimo paquete\r\n");
    hw_mouse_set_init(1); /* iniciar; el registro conserva este nivel */
    if (hw_mouse_get_init() != 1u) {
        print_string("ERROR INIT\r\n");
        for (;;) {}
    }
    for (;;) {
#if MOUSE_REPORT_EVERY == 0
        uint8_t current = hw_mouse_out();
        if (current != previous) {
            previous = current;
            print_mouse_out(current);
        }
#else
        uint32_t count = hw_mouse_read(MOUSE_PACKET_COUNT);
        uint32_t pending = count - consumed;
        if (pending < MOUSE_REPORT_EVERY)
            continue;

        // Si llega otro paquete durante la lectura de OUT, repetir la muestra.
        uint8_t current = hw_mouse_out();
        if (count != hw_mouse_read(MOUSE_PACKET_COUNT))
            continue;

        // Consumir grupos completos y conservar el resto, incluso al desbordar.
        consumed = count - pending % MOUSE_REPORT_EVERY;
        print_mouse_out(current);
#endif
    }
}
