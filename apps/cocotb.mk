# Standalone cocotb runner for apps/<APP>/test/ (zero dependency on root test/).
SIM           ?= icarus
FST           ?= -fst
TOPLEVEL_LANG ?= verilog
TOPLEVEL      := tb

REPO_ROOT     := $(abspath ../../..)

include $(REPO_ROOT)/silicon/sim/sim.mk
include $(shell cocotb-config --makefiles)/Makefile.sim
