#include <femtorv32.h>
#include "include/peripheral_registers.h"

uint32_t hw_mouse_read(uint32_t offset)
{
    volatile uint32_t *mouse = (volatile uint32_t *)MOUSE_BASE;
    return mouse[offset / 4]; /* offset en bytes, elementos de 32 bits */
}

void hw_mouse_write(uint32_t offset, uint32_t value)
{
    volatile uint32_t *mouse = (volatile uint32_t *)MOUSE_BASE;
    mouse[offset / 4] = value; /* solo MOUSE_INIT es escribible */
}

uint8_t hw_mouse_out(void)
{
    return (uint8_t)(hw_mouse_read(MOUSE_OUT) & MOUSE_OUT_MASK);
}

uint8_t hw_mouse_done(void)
{
    return (uint8_t)(hw_mouse_read(MOUSE_DONE) & MOUSE_DONE_MASK);
}

void hw_mouse_set_init(uint8_t value)
{
    hw_mouse_write(MOUSE_INIT, value ? 1u : 0u);
}
uint8_t hw_mouse_get_init(void)
{
    return (uint8_t)(hw_mouse_read(MOUSE_INIT) & MOUSE_INIT_MASK);
}
