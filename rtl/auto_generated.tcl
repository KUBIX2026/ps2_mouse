# Script TCL generado automáticamente desde Makefile
# Fecha: lun 07 dic 2026 08:56:19 -05

# Configurar dispositivo
set_device -name GW5A-25A GW5A-LV25MG121NC1/I0

add_file sipeed_tang_primer_25k.cst
add_file sipeed_tang_primer_25k.sdc
# Agregar archivos fuente
add_file -type verilog cores/cpu/femtorv32_quark_un_irq.v
add_file -type verilog cores/uart/perip_uart.v
add_file -type verilog cores/uart/uart.v
add_file -type verilog cores/bin2bcd/add_sub_c2.v
add_file -type verilog cores/bin2bcd/bin2bcd.v
add_file -type verilog cores/bin2bcd/mux2.v
add_file -type verilog cores/bin2bcd/count.v
add_file -type verilog cores/bin2bcd/ctrl_b2b.v
add_file -type verilog cores/bin2bcd/perip_bin2bcd.v
add_file -type verilog cores/bin2bcd/lsr4.v
add_file -type verilog cores/bin2bcd/reg_msb.v
add_file -type verilog cores/bcd2bin/bcd2bin.v
add_file -type verilog cores/bcd2bin/perip_bcd2bin.v
add_file -type verilog cores/bcd2bin/rsr4.v
add_file -type verilog cores/bram/bram.v
add_file -type verilog cores/test/perip_test.v
add_file -type verilog cores/test/mult/mult_32.v
add_file -type verilog cores/test/mult/acc.v
add_file -type verilog cores/test/mult/comp.v
add_file -type verilog cores/test/mult/lsr_mult.v
add_file -type verilog cores/test/mult/control_mult2.v
add_file -type verilog cores/test/mult/rsr.v
add_file -type verilog build/ps2_mouse/mouse_rtl.v
add_file -type verilog cores/ps2/perip_ps2.v
add_file -type verilog cores/ps2/PS2_flujo_verilog/PS2_FLUJO.v
add_file -type verilog cores/ps2/PS2_flujo_verilog/controlPS2_FLUJO.v
add_file -type verilog cores/ps2/PS2_flujo_verilog/datapathPS2_FLUJO.v
add_file -type verilog cores/ps2/Recepcion_verilog/RX_PS2.v
add_file -type verilog cores/ps2/Recepcion_verilog/controlRX_PS2.v
add_file -type verilog cores/ps2/Recepcion_verilog/datapathRX_PS2.v
add_file -type verilog cores/ps2/IdentificarTrama_verilog/ID_trama.v
add_file -type verilog cores/ps2/salida_nes_verilog/salida_nes.v
add_file -type verilog cores/Led_panel_AI_12bpp/perip_led_panel.v
add_file -type verilog cores/Led_panel_AI_12bpp/led_panel_4k.v
add_file -type verilog cores/Led_panel_AI_12bpp/ctrl_lp4k.v
add_file -type verilog cores/Led_panel_AI_12bpp/count.v
add_file -type verilog cores/Led_panel_AI_12bpp/memory_V2.v
add_file -type verilog cores/Led_panel_AI_12bpp/comp.v
add_file -type verilog cores/Led_panel_AI_12bpp/lsr_led.v
add_file -type verilog cores/Led_panel_AI_12bpp/mux_led.v
add_file -type verilog cores/Led_panel_AI_12bpp/text_ram.v
add_file -type verilog cores/Led_panel_AI_12bpp/font_rom.v
add_file -type verilog cores/Led_panel_AI_12bpp/text_palette.v
add_file -type verilog cores/Led_panel_AI_12bpp/text_color.v
add_file -type verilog cores/Led_panel_AI_12bpp/text_memory.v
add_file -type verilog cores/Led_panel_AI_12bpp/text_mix.v
add_file -type verilog cores/Led_panel_AI_12bpp/text_overlay.v
add_file -type verilog cores/Led_panel_AI_12bpp/sprite_demo.v
add_file -type verilog cores/Led_panel_AI_12bpp/sprite_table.v
add_file -type verilog cores/Led_panel_AI_12bpp/sprite_detector.v
add_file -type verilog cores/Led_panel_AI_12bpp/sprite_select.v
add_file -type verilog cores/Led_panel_AI_12bpp/sprite_half.v
add_file -type verilog cores/Led_panel_AI_12bpp/sprite_rom.v
add_file -type verilog cores/Led_panel_AI_12bpp/sprite_collision.v
add_file -type verilog cores/Led_panel_AI_12bpp/sprite_engine.v
add_file -type verilog SOC.v

# Configurar opciones del proyecto
set_option -use_mspi_as_gpio 1
set_option -use_i2c_as_gpio 1
set_option -use_ready_as_gpio 1
set_option -use_done_as_gpio 1
set_option -use_cpu_as_gpio 1
set_option -rw_check_on_ram 1
run all
