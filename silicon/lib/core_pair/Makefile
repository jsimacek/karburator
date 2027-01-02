MOD         := core_pair
FORMAL_DEPS := hs_phy core circ_buf_pair
include $(abspath ../../../build-tools/make/submod.mk)

OUT_DIR   := build/pnr
LATCH_DIR := $(LIB_DIR)/dual_latch_bank_16x9/build/pnr/final

.PHONY: build gen-bb
gen: gen-bb

gen-bb: $(STAMP_HARDCAML)
	@mkdir -p build/rtl
	$(DOCKER_HARDCAML) dune exec -- karburator_hc_emit core_pair_bb > build/rtl/core_pair_bb.v

build: $(OUT_DIR)/.done

$(LATCH_DIR)/lef/dual_latch_bank_16x9.lef:
	$(MAKE) -C ../dual_latch_bank_16x9 build

$(OUT_DIR)/.done: $(STAMP_EDA) $(LATCH_DIR)/lef/dual_latch_bank_16x9.lef pnr/config.json
	@mkdir -p $(OUT_DIR)
	$(DOCKER_EDA) librelane --pdk $(PDK) --force-run-dir silicon/lib/$(MOD)/$(OUT_DIR) \
		silicon/lib/$(MOD)/pnr/config.json
	@touch $@
