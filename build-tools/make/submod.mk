# Generic Makefile rules for a module under silicon/lib/<MOD>/.
# Caller sets:
#   MOD         := <module name, e.g. hs_phy>
# Optional:
#   SBY_NAME    := <formal target basename> (defaults to $(MOD))
#   FORMAL_DEPS := <space-separated sibling module names whose build/rtl/<d>.v is needed>

ROOT_DIR := $(abspath ../../..)
include $(ROOT_DIR)/build-tools/make/common.mk

SBY_NAME    ?= $(MOD)
FORMAL_DEPS ?=

.PHONY: gen formal clean

gen: $(STAMP_HARDCAML)
	@mkdir -p build/rtl
	$(DOCKER_HARDCAML) dune exec -- karburator_hc_emit $(MOD) > build/rtl/$(MOD).v

$(foreach d,$(FORMAL_DEPS),$(eval ../$(d)/build/rtl/$(d).v: ; $$(MAKE) -C ../$(d) gen))

formal: DOCKER_WORKDIR := /workspace/silicon/lib/$(MOD)/formal
formal: $(STAMP_EDA) $(foreach d,$(FORMAL_DEPS),../$(d)/build/rtl/$(d).v)
	@mkdir -p build/formal
	$(DOCKER_EDA) sby -f $(SBY_NAME).sby -d ../build/formal/$(SBY_NAME)

clean:
	rm -rf build
