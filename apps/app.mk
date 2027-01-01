# Generic Makefile rules for an app under apps/<APP>/ with a cocotb test.
# Assembles the YAML profile via Hardcaml `karburator_hc_asm` into
# test/build/profile.json, then runs cocotb against Hardcaml build/rtl/*.v.
#
# Caller sets:
#   APP          := <app folder, e.g. i2c>
#   COCOTB_MOD   := <python test module without .py, e.g. test_i2c>
#   PROFILE_NAME := <yaml filename under apps/, e.g. i2c_100k.yaml>

ROOT_DIR := $(abspath ../..)
include $(ROOT_DIR)/build-tools/make/common.mk

TEST_BUILD := test/build
BUNDLE     := $(TEST_BUILD)/profile.json
TOP_RTL    := $(ROOT_DIR)/silicon/tt_um_karburator/build/rtl/tt_um_karburator.v

.PHONY: test clean

$(TOP_RTL):
	$(MAKE) -C $(ROOT_DIR) gen

$(BUNDLE): $(STAMP_HARDCAML) ../$(PROFILE_NAME)
	@mkdir -p $(dir $@)
	$(DOCKER_HARDCAML) dune exec -- karburator_hc_asm --profile apps/$(PROFILE_NAME) > $@

test: DOCKER_WORKDIR := /workspace/apps/$(APP)/test
test: $(STAMP_COCOTB) $(TOP_RTL) $(BUNDLE)
	@mkdir -p $(TEST_BUILD)/sim
	$(DOCKER_COCOTB) make -f ../../cocotb.mk \
		COCOTB_TEST_MODULES=$(COCOTB_MOD) \
		SIM_BUILD=build/sim \
		COCOTB_RESULTS_FILE=build/results.xml \
		PYTHONPATH=../../..:../../../silicon/sim:. \
		KARBURATOR_BUNDLE=build/profile.json \
		TESTCASE= \
		build/results.xml

clean:
	rm -rf build test/build formal/build

ifdef FORMAL_SBY
.PHONY: formal
formal: DOCKER_WORKDIR := /workspace/apps/$(APP)/formal
formal: $(STAMP_EDA)
	@mkdir -p formal/build
	$(DOCKER_EDA) sby -f $(FORMAL_SBY).sby -d build/$(FORMAL_SBY)

test: formal
endif
