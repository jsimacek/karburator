ROOT_DIR := $(abspath ../..)
include $(ROOT_DIR)/build-tools/make/common.mk

MACRO         := tt_um_karburator
OUT_DIR       := build/pnr
RTL_DIR       := build/rtl
PRECHECK_OUT  := $(CURDIR)/build/precheck
CORE_PAIR_DIR := $(LIB_DIR)/core_pair/build/pnr/final

.PHONY: gen build precheck clean

gen: $(STAMP_HARDCAML)
	@mkdir -p $(RTL_DIR)
	$(DOCKER_HARDCAML) dune exec -- karburator_hc_emit top > $(RTL_DIR)/$(MACRO).v

build: $(OUT_DIR)/.done

$(CORE_PAIR_DIR)/lef/core_pair.lef:
	$(MAKE) -C ../lib/core_pair build

$(OUT_DIR)/.done: $(STAMP_EDA) $(CORE_PAIR_DIR)/lef/core_pair.lef pnr/config.json
	@mkdir -p $(OUT_DIR)
	$(DOCKER_EDA) librelane --pdk $(PDK) --force-run-dir /workspace/silicon/$(MACRO)/$(OUT_DIR) \
		/workspace/silicon/$(MACRO)/pnr/config.json
	@touch $@

precheck: $(STAMP_EDA) $(OUT_DIR)/.done
	@mkdir -p $(PRECHECK_OUT)
	@ln -sfn $(CURDIR)/$(OUT_DIR)/final/gds/$(MACRO).gds $(PRECHECK_OUT)/$(MACRO).gds
	@ln -sfn $(CURDIR)/$(OUT_DIR)/final/lef/$(MACRO).lef $(PRECHECK_OUT)/$(MACRO).lef
	@cp -f   $(CURDIR)/$(OUT_DIR)/final/nl/$(MACRO).nl.v $(PRECHECK_OUT)/$(MACRO).v
	$(DOCKER_PRECHECK) --gds /workspace/silicon/$(MACRO)/build/precheck/$(MACRO).gds --tech $(PDK)

clean:
	rm -rf build
