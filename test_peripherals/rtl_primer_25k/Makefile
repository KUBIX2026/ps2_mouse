# Mouse PS/2 y FemtoRV en Tang Primer 25K
.DEFAULT_GOAL := build_tang_primer_25k_mouse
.DELETE_ON_ERROR:
MOUSE_CLK_MHZ ?= 50
MOUSE_OPEN_BIN ?= $(HOME)/gitPackages/digital-logic-design-tools/oss-cad-suite-2026-07-24/bin
MOUSE_YOSYS ?= $(MOUSE_OPEN_BIN)/yosys
MOUSE_NEXTPNR ?= $(MOUSE_OPEN_BIN)/nextpnr-himbaechel
MOUSE_PACK ?= $(MOUSE_OPEN_BIN)/gowin_pack

COMM_OBJS+= cores/cpu/femtorv32_quark_un_irq.v
COMM_OBJS+= cores/uart/perip_uart.v
COMM_OBJS+= cores/uart/uart.v

COMM_OBJS += cores/bram/bram.v

MOUSE_DIR = cores/PS2_20K_Stream
MOUSE_BUILD_DIR ?= build/ps2_mouse
MOUSE_RTL = $(MOUSE_BUILD_DIR)/mouse_rtl.v
COMM_OBJS += $(MOUSE_RTL) $(MOUSE_DIR)/peripheral_ps2_mouse_mmio.v

PS2_DIR = cores/ps2
PS2_OBJS = perip_ps2.v
PS2_OBJS += PS2_flujo_verilog/PS2_FLUJO.v
PS2_OBJS += PS2_flujo_verilog/controlPS2_FLUJO.v
PS2_OBJS += PS2_flujo_verilog/datapathPS2_FLUJO.v
PS2_OBJS += Recepcion_verilog/RX_PS2.v
PS2_OBJS += Recepcion_verilog/controlRX_PS2.v
PS2_OBJS += Recepcion_verilog/datapathRX_PS2.v
PS2_OBJS += IdentificarTrama_verilog/ID_trama.v
PS2_OBJS += salida_nes_verilog/salida_nes.v
COMM_OBJS += $(addprefix $(PS2_DIR)/,$(PS2_OBJS))

LED_PANEL_DIR = cores/Led_panel_AI_12bpp
LED_PANEL_OBJS = perip_led_panel.v led_panel_4k.v ctrl_lp4k.v count.v memory_V2.v comp.v lsr_led.v mux_led.v
LED_PANEL_OBJS += text_ram.v font_rom.v text_palette.v text_color.v text_memory.v text_mix.v text_overlay.v
LED_PANEL_OBJS += sprite_demo.v sprite_table.v sprite_detector.v sprite_select.v sprite_half.v sprite_rom.v sprite_collision.v sprite_engine.v
COMM_OBJS += $(addprefix $(LED_PANEL_DIR)/,$(LED_PANEL_OBJS))
LED_PANEL_MEM_FILES = image0.hex image1.hex font8x8.mem pal16.mem text_demo_top.mem sprite_demo_patterns.mem sprite_demo_palette.mem

COMM_OBJS +=  SOC.v

# Pruebas del controlador, del bus y de la netlist funcional.
.PHONY: sim test test_mmio sim_post_syn test_ps2_mouse synth_ps2_mouse
sim test test_mmio sim_post_syn:
	$(MAKE) -C $(MOUSE_DIR) $@ CLK_MHZ=$(MOUSE_CLK_MHZ) MOUSE_OPEN_BIN="$(MOUSE_OPEN_BIN)"

test_ps2_mouse: test test_mmio

$(MOUSE_RTL): $(MOUSE_DIR)/prepare_soc_sources.py $(wildcard $(MOUSE_DIR)/TOP/*.v $(MOUSE_DIR)/TOP/*/*.v) $(MOUSE_DIR)/peripheral_ps2_mouse.v
	python3 $(MOUSE_DIR)/prepare_soc_sources.py $@
synth_ps2_mouse: $(MOUSE_RTL)
	"$(MOUSE_YOSYS)" -Q -l $(MOUSE_BUILD_DIR)/synth.log -p 'read_verilog $(MOUSE_BUILD_DIR)/mouse_rtl.v; chparam -set CLK_MHZ $(MOUSE_CLK_MHZ) peripheral_ps2_mouse; hierarchy -check -top peripheral_ps2_mouse; synth -top peripheral_ps2_mouse; check; write_json $(MOUSE_BUILD_DIR)/mouse.json'

.PHONY: build_tang_primer_25k configure_tang_primer_25k
build_tang_primer_25k: build_tang_primer_25k_mouse
configure_tang_primer_25k: configure_tang_primer_25k_mouse

# Primer 25K con mouse. Si se indica N, recompilar el firmware para esa variante.
PRIMER_MOUSE_TOP = soc_mouse_tang_primer_25k
PRIMER_MOUSE_DIR ?= build/primer25k_mouse
PRIMER_MOUSE_FIRMWARE = firmware.hex
PRIMER_MOUSE_ASSETS = $(addprefix $(LED_PANEL_DIR)/,$(LED_PANEL_MEM_FILES))
ifneq ($(origin MOUSE_REPORT_EVERY),undefined)
ifeq ($(filter 0 1 2 3 4 5 6 7 8 9 10,$(MOUSE_REPORT_EVERY)),)
$(error MOUSE_REPORT_EVERY debe ser un entero de 0 a 10)
endif
ifneq ($(words $(MOUSE_REPORT_EVERY)),1)
$(error MOUSE_REPORT_EVERY debe ser un entero de 0 a 10)
endif
PRIMER_MOUSE_DIR = build/primer25k_mouse/report-$(MOUSE_REPORT_EVERY)
PRIMER_MOUSE_FIRMWARE = $(PRIMER_MOUSE_DIR)/firmware.hex

.PHONY: primer_mouse_firmware_force
$(PRIMER_MOUSE_FIRMWARE): primer_mouse_firmware_force
	$(MAKE) -C ../firmware/c mouse_firmware MOUSE_FW_DIR="$(abspath $(PRIMER_MOUSE_DIR)/firmware)" MOUSE_FW_DEST="$(abspath $@)"
endif

.PHONY: primer_mouse_assets
primer_mouse_assets: $(PRIMER_MOUSE_FIRMWARE) $(PRIMER_MOUSE_ASSETS)
	mkdir -p $(PRIMER_MOUSE_DIR)
	cp $(PRIMER_MOUSE_ASSETS) $(PRIMER_MOUSE_DIR)/
ifneq ($(PRIMER_MOUSE_FIRMWARE),$(PRIMER_MOUSE_DIR)/firmware.hex)
	cp $(PRIMER_MOUSE_FIRMWARE) $(PRIMER_MOUSE_DIR)/firmware.hex
endif

PRIMER_MOUSE_FS = $(PRIMER_MOUSE_DIR)/$(PRIMER_MOUSE_TOP).fs
.PHONY: build_tang_primer_25k_mouse configure_tang_primer_25k_mouse flash_tang_primer_25k_mouse
build_tang_primer_25k_mouse: $(PRIMER_MOUSE_FS)

$(PRIMER_MOUSE_FS): $(COMM_OBJS) $(PRIMER_MOUSE_TOP).v $(PRIMER_MOUSE_FIRMWARE) mouse_tang_primer_25k.cst sipeed_tang_primer_25k.sdc $(PRIMER_MOUSE_ASSETS) Makefile | primer_mouse_assets
	cd $(PRIMER_MOUSE_DIR) && "$(MOUSE_YOSYS)" -Q -T -q -l synth.log -p 'read_verilog $(abspath $(COMM_OBJS) $(PRIMER_MOUSE_TOP).v); synth_gowin -family gw5a -strict-gw5a-dffs -nolutram -top $(PRIMER_MOUSE_TOP) -json synth.json; check -assert'
	"$(MOUSE_NEXTPNR)" --device GW5A-LV25MG121NC1/I0 --json $(PRIMER_MOUSE_DIR)/synth.json --write $(PRIMER_MOUSE_DIR)/pnr.json --sdc sipeed_tang_primer_25k.sdc --freq 50 --vopt cst=mouse_tang_primer_25k.cst --vopt i2c_as_gpio --vopt sspi_as_gpio --seed 1 --log $(PRIMER_MOUSE_DIR)/pnr.log
	"$(MOUSE_PACK)" -d GW5A-25A --cpu_as_gpio --i2c_as_gpio --sspi_as_gpio --mspi_as_gpio --ready_as_gpio --done_as_gpio -o $@ $(PRIMER_MOUSE_DIR)/pnr.json

configure_tang_primer_25k_mouse: $(PRIMER_MOUSE_FS)
	openFPGALoader -b tangprimer25k -m $<

flash_tang_primer_25k_mouse: $(PRIMER_MOUSE_FS)
	openFPGALoader -b tangprimer25k -f --verify $<

.PHONY: test_primer_25k_mouse
test_primer_25k_mouse: $(COMM_OBJS) $(PRIMER_MOUSE_TOP).v primer25k_mouse_TB.v | primer_mouse_assets
	iverilog -g2012 -s primer25k_mouse_TB -o $(PRIMER_MOUSE_DIR)/cpu.vvp $(filter %.v,$^)
	cd $(PRIMER_MOUSE_DIR) && vvp cpu.vvp +MOUSE_REPORT_EVERY=$(or $(MOUSE_REPORT_EVERY),0)
