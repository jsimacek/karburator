# Shared simulation source list owned by silicon/ (Hardcaml RTL + behavioral models).
# Zero dependency on legacy root test/.
# Caller sets REPO_ROOT.

ifeq ($(GATES),yes)
VERILOG_SOURCES += $(REPO_ROOT)/silicon/sim/tb.v
else
VERILOG_SOURCES := \
	$(REPO_ROOT)/silicon/tt_um_karburator/build/rtl/tt_um_karburator.v \
	$(REPO_ROOT)/silicon/lib/qspi_slave_async/build/rtl/qspi_slave_async.v \
	$(REPO_ROOT)/silicon/lib/pin_crossbar/build/rtl/pin_crossbar.v \
	$(REPO_ROOT)/silicon/lib/core_pair/build/rtl/core_pair.v \
	$(REPO_ROOT)/silicon/lib/circ_buf_pair/build/rtl/circ_buf_pair.v \
	$(REPO_ROOT)/silicon/lib/core/build/rtl/core.v \
	$(REPO_ROOT)/silicon/lib/hs_phy/build/rtl/hs_phy.v \
	$(REPO_ROOT)/silicon/sim/rm_ihpsg13_1p_64x16_c2_sim.v \
	$(REPO_ROOT)/silicon/sim/sg13cmos5l_latch_sim.v \
	$(REPO_ROOT)/silicon/sim/latch_bank_16x9_sim.v \
	$(REPO_ROOT)/silicon/sim/tb.v

COMPILE_ARGS += -I$(REPO_ROOT)/silicon/tt_um_karburator/build/rtl
endif
