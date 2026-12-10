OBJECTS =  microwait.o  milliwait.o  wait_cycles.o  femtorv32.o  uart.o cycles_32.o print.o printf.o hwmath.o hwps2.o hwmouse.o
#CROSS   = riscv64-unknown-elf
CROSS   = riscv64-unknown-elf
CC      = $(CROSS)-gcc
AS      = $(CROSS)-as
LD      = $(CROSS)-ld
AR      = $(CROSS)-ar
RANLIB  = $(CROSS)-ranlib
OBJCOPY = $(CROSS)-objcopy
OBJDUMP = $(CROSS)-objdump
AFLAGS  = -march=rv32i -mabi=ilp32
CFLAGS  = -Iinclude -I. -fno-pic -march=rv32i -mabi=ilp32 -fno-stack-protector -w -Wl,--no-relax


all: libfemtorv.a crt0_baremetal.o

libfemtorv.a: $(OBJECTS) 
	$(AR) cq $@ $(OBJECTS)
	$(RANLIB) $@	
%.o: %.c
	$(CC) $(CFLAGS) -c $<
hwps2.o hwmouse.o: include/peripheral_registers.h include/femtorv32.h
%.o: %.S
	$(AS) $(AFLAGS) -c $< -o $@
clean:
	rm -rf  $(OBJECTS) *.elf *.bin .*~ *~ *.map *.d *.hex *.o libfemtorv.a
.PHONY: clean


#export PATH=$PATH:/home/carlos/Embedded/litex_work/learn-fpga/FemtoRV/FIRMWARE/TOOLCHAIN/riscv64-unknown-elf-gcc-8.3.0-2020.04.0-x86_64-linux-ubuntu14/bin/
#riscv64-unknown-elf-as -march=rv32imafc -mabi=ilp32f -I. -I/home/carlos/Embedded/litex_work/learn-fpga/FemtoRV/FIRMWARE//LIBFEMTOC  femtorv32.S -o femtorv32.o 
#riscv64-unknown-elf-ar cq libfemtorv32.a femtorv32.o  uart.o cycles_32.o cycles_64.o femto_elf.o  
#riscv64-unknown-elf-ranlib libfemtorv32.a


# Construccion aislada para mouse, sin sobrescribir objetos de otros ejemplos.
MOUSE_LIB_DIR ?= build/mouse
MOUSE_LIB_CFLAGS = -Os -march=rv32i -mabi=ilp32 -ffreestanding -fno-builtin -fno-pic -fno-pie -msmall-data-limit=0 -mno-relax -ffunction-sections -fdata-sections -Iinclude -I.
.PHONY: mouse_library
mouse_library: $(addprefix $(MOUSE_LIB_DIR)/,$(OBJECTS))
	$(AR) rcs $(MOUSE_LIB_DIR)/libfemtorv.a $^
$(MOUSE_LIB_DIR)/%.o: %.c $(wildcard include/*.h)
	mkdir -p $(MOUSE_LIB_DIR)
	$(CC) $(MOUSE_LIB_CFLAGS) -c $< -o $@
$(MOUSE_LIB_DIR)/%.o: %.S femtorv32.inc
	mkdir -p $(MOUSE_LIB_DIR)
	$(AS) $(AFLAGS) -I. $< -o $@
