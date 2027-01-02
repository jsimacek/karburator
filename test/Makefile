# Makefile
# See https://docs.cocotb.org/en/stable/quickstart.html for more info

# defaults
SIM ?= icarus
FST ?= -fst # Use more efficient FST format
TOPLEVEL_LANG ?= verilog
SRC_DIR = $(CURDIR)/../src
PROJECT_SOURCES = project.v qspi_slave_async.v qspi_cdc_fifo.v core_pair.v circ_buf_pair.v pin_crossbar.v core.v hs_phy.v

ifneq ($(GATES),yes)

# RTL simulation (tests the legacy src/ Verilog built by tt-gds-action):
SIM_BUILD        = sim_build/rtl
VERILOG_SOURCES += $(addprefix $(SRC_DIR)/,$(PROJECT_SOURCES))
VERILOG_SOURCES += $(CURDIR)/../silicon/sim/rm_ihpsg13_1p_64x16_c2_sim.v
VERILOG_SOURCES += $(CURDIR)/../silicon/sim/sg13cmos5l_latch_sim.v

else

# Gate level simulation:
SIM_BUILD				= sim_build/gl
COMPILE_ARGS    += -DGL_TEST
COMPILE_ARGS    += -DFUNCTIONAL
COMPILE_ARGS    += -DSIM
# Cell models for the PDK in $(PDK) (ihp-sg13cmos5l or ihp-sg13g2), e.g. sg13cmos5l_stdcell.v
PDK ?= ihp-sg13cmos5l
PDK_CELL_PREFIX = $(patsubst ihp-%,%,$(PDK))
PDK_LIBS_REF = $(PDK_ROOT)/$(PDK)/libs.ref
VERILOG_SOURCES += $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_io/verilog/$(PDK_CELL_PREFIX)_io.v
# Newer PDK versions ship the UDP (user-defined primitive) models in a separate file
VERILOG_SOURCES += $(wildcard $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_stdcell/verilog/$(PDK_CELL_PREFIX)_udp.v)
# Icarus Verilog leaves `delayed_*` notifier wires at X when `specify` blocks are present.
STDCELL_SRC := $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_stdcell/verilog/$(PDK_CELL_PREFIX)_stdcell.v
STDCELL_IV  := $(CURDIR)/sim_build/gl/$(PDK_CELL_PREFIX)_stdcell_iv.v
$(shell python3 $(CURDIR)/prep_stdcell_iv.py $(STDCELL_SRC) $(STDCELL_IV))
VERILOG_SOURCES += $(STDCELL_IV)

# this gets copied in by the GDS action workflow
VERILOG_SOURCES += $(CURDIR)/gate_level_netlist.v
VERILOG_SOURCES += $(CURDIR)/../legacy/artifacts/core_pair/core_pair.nl.v
VERILOG_SOURCES += $(CURDIR)/../legacy/artifacts/dual_latch_bank_16x9/dual_latch_bank_16x9.nl.v
VERILOG_SOURCES += $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_sram/verilog/RM_IHPSG13_1P_core_behavioral.v
VERILOG_SOURCES += $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_sram/verilog/RM_IHPSG13_1P_64x16_c2.v

endif

# Allow sharing configuration between design and testbench via `include`:
COMPILE_ARGS 		+= -I$(SRC_DIR)

# Testbench (shared from silicon/sim/tb.v):
VERILOG_SOURCES += $(CURDIR)/../silicon/sim/tb.v
TOPLEVEL = tb

# List test modules to run, separated by commas and without the .py suffix:
COCOTB_TEST_MODULES = test

# Allow `from tools.profile import ...` in cocotb tests without sys.path hacks:
export PYTHONPATH := $(abspath $(CURDIR)/..):$(PYTHONPATH)

# include cocotb's make rules to take care of the simulator setup
include $(shell cocotb-config --makefiles)/Makefile.sim
