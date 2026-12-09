IVERILOG ?= iverilog
VVP ?= vvp
IVERILOG_FLAGS ?=
CLK_MHZ ?= 50
TOP_RTL := $(sort $(shell find TOP -name '*.v'))
.PHONY: test sim bit prog flash clean

test:
	mkdir -p build
	$(IVERILOG) $(IVERILOG_FLAGS) -g2012 -DBENCH -s TOP_TB -PTOP_TB.CLK_MHZ=$(CLK_MHZ) -o build/TOP_$(CLK_MHZ).vvp $(TOP_RTL) PRUEBAS/TOP_TB.v
	$(VVP) build/TOP_$(CLK_MHZ).vvp $(VVP_ARGS)

sim:
	$(MAKE) test CLK_MHZ=$(CLK_MHZ) VVP_ARGS=+VCD

# Tang Nano 20K: el adaptador instancia TOP a 27 MHz; MMIO no se sintetiza.
LED_MODE ?= 0
ifneq ($(LED_MODE),0)
ifneq ($(LED_MODE),1)
$(error LED_MODE debe ser 0 o 1)
endif
endif
YOSYS ?= yosys
NEXTPNR ?= nextpnr-himbaechel
GOWIN_PACK ?= gowin_pack
LOADER ?= openFPGALoader
BITDIR := build/tang20k_mode$(LED_MODE)

bit:
	@echo "Compilando Tang Nano 20K: LED_MODE=$(LED_MODE), salida=$(BITDIR)"
	mkdir -p $(BITDIR)
	$(YOSYS) -p 'read_verilog -DPS2_TEST_LED_MODE=$(LED_MODE) $(TOP_RTL) PRUEBAS/prueba_tang.v; synth_gowin -top prueba_tang -json $(BITDIR)/prueba_tang.json'
	$(NEXTPNR) --json $(BITDIR)/prueba_tang.json --write $(BITDIR)/prueba_tang_pnr.json --device GW2AR-LV18QN88C8/I7 --vopt family=GW2A-18C --vopt cst=PRUEBAS/prueba_tang.cst --freq 27
	$(GOWIN_PACK) -d GW2A-18C -o $(BITDIR)/prueba_tang.fs $(BITDIR)/prueba_tang_pnr.json

prog: bit
	@echo "Programando LED_MODE=$(LED_MODE): $(BITDIR)/prueba_tang.fs"
	$(LOADER) -b tangnano20k $(BITDIR)/prueba_tang.fs

flash: bit
	@echo "Programando FLASH: LED_MODE=$(LED_MODE)"
	$(LOADER) -b tangnano20k -f $(BITDIR)/prueba_tang.fs

clean:
	rm -rf build

# Integracion MMIO; no modifica el controlador ni su test original.
.PHONY: test_mmio
test_mmio:
	mkdir -p build
	$(IVERILOG) -g2012 -s mouse_mmio_TB -Pmouse_mmio_TB.CLK_MHZ=$(CLK_MHZ) -o build/mmio_$(CLK_MHZ).vvp $(TOP_RTL) peripheral_ps2_mouse.v PRUEBAS/mouse_mmio_TB.v
	$(VVP) build/mmio_$(CLK_MHZ).vvp

# Netlist funcional con primitivas de la Primer 25K (sin retardos de ruta).
MOUSE_OPEN_BIN ?= $(HOME)/gitPackages/digital-logic-design-tools/oss-cad-suite-2026-07-24/bin
POST_DIR := build/post_syn_$(CLK_MHZ)
.PHONY: sim_post_syn
sim_post_syn:
	mkdir -p "$(POST_DIR)"
	"$(MOUSE_OPEN_BIN)/yosys" -Q -q -l "$(POST_DIR)/yosys.log" -p 'read_verilog $(TOP_RTL); chparam -set CLK_MHZ $(CLK_MHZ) TOP; synth_gowin -family gw5a -strict-gw5a-dffs -noiopads -top TOP; check -assert; rename TOP mouse_post_syn; write_verilog -noattr $(POST_DIR)/TOP_netlist.v'
	"$(MOUSE_OPEN_BIN)/verilator" --binary --timing -Wno-fatal -DPOST_SYN --top-module TOP_TB -GCLK_MHZ=$(CLK_MHZ) --Mdir "$(POST_DIR)/obj" PRUEBAS/TOP_TB.v "$(POST_DIR)/TOP_netlist.v" "$$("$(MOUSE_OPEN_BIN)/yosys-config" --datdir)/gowin/cells_sim.v" "$$("$(MOUSE_OPEN_BIN)/yosys-config" --datdir)/simcells.v"
	"$(POST_DIR)/obj/VTOP_TB"
