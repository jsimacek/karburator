MOD         := core_pair
FORMAL_DEPS := hs_phy core circ_buf_pair
include $(abspath ../../../build-tools/make/submod.mk)

OUT_DIR   := build/pnr
LATCH_DIR := $(LIB_DIR)/dual_latch_bank_16x9/build/pnr/final

.PHONY: build
build: $(OUT_DIR)/.done

$(LATCH_DIR)/lef/dual_latch_bank_16x9.lef:
	$(MAKE) -C ../dual_latch_bank_16x9 build

$(OUT_DIR)/.done: $(STAMP_EDA) $(LATCH_DIR)/lef/dual_latch_bank_16x9.lef pnr/config.json
	@mkdir -p $(OUT_DIR)
	$(DOCKER_EDA) librelane --pdk $(PDK) --force-run-dir silicon/lib/$(MOD)/$(OUT_DIR) \
		silicon/lib/$(MOD)/pnr/config.json
	@touch $@
