ROOT_DIR := $(abspath ../../..)
include $(ROOT_DIR)/build-tools/make/common.mk

MACRO   := dual_latch_bank_16x9
VARIANT ?= sq
PNR_CFG := pnr/$(VARIANT)/config.json
OUT_DIR := build/pnr

.PHONY: build test clean

build: $(OUT_DIR)/.done

$(OUT_DIR)/.done: $(STAMP_EDA) src/$(MACRO).v $(PNR_CFG)
	@mkdir -p $(OUT_DIR)
	$(DOCKER_EDA) librelane --pdk $(PDK) --force-run-dir /workspace/silicon/lib/$(MACRO)/$(OUT_DIR) \
		/workspace/silicon/lib/$(MACRO)/$(PNR_CFG)
	@touch $@

test: $(STAMP_EDA)
	@mkdir -p build/sim
	$(DOCKER_EDA) sh -c "iverilog -g2012 -o /workspace/silicon/lib/$(MACRO)/build/sim/tb.vvp \
		/workspace/silicon/lib/$(MACRO)/src/$(MACRO).v \
		/workspace/silicon/lib/$(MACRO)/test/$(MACRO)_tb.v \
	 && vvp /workspace/silicon/lib/$(MACRO)/build/sim/tb.vvp"

clean:
	rm -rf build
