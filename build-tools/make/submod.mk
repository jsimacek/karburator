# Generic Makefile rules for a module under silicon/lib/<MOD>/.
# Caller sets:
#   MOD      := <module name, e.g. hs_phy>
# Optional:
#   SBY_NAME := <formal target basename> (defaults to $(MOD))

ROOT_DIR := $(abspath ../../..)
include $(ROOT_DIR)/build-tools/make/common.mk

SBY_NAME ?= $(MOD)

.PHONY: gen formal clean

gen: $(STAMP_HARDCAML)
	@mkdir -p build/rtl
	$(DOCKER_HARDCAML) dune exec -- karburator_hc_emit $(MOD) > build/rtl/$(MOD).v

formal: $(STAMP_EDA)
	@mkdir -p build/formal
	$(DOCKER_EDA) sby \
		-f /workspace/silicon/lib/$(MOD)/formal/$(SBY_NAME).sby \
		-d /workspace/silicon/lib/$(MOD)/build/formal/$(SBY_NAME)

clean:
	rm -rf build
