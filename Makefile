ROOT_DIR := $(CURDIR)
include $(ROOT_DIR)/build-tools/make/common.mk

LIB_MODS := core hs_phy circ_buf_pair qspi_slave_async pin_crossbar core_pair

.PHONY: help gen test formal build precheck export-tt clean

help:
	@echo "Karburator (LIB_DIR=$(LIB_DIR))"
	@echo "  make gen        Generate RTL from Hardcaml into each module's build/rtl/"
	@echo "  make test       Run Hardcaml and RTL verification tests"
	@echo "  make formal     Run SymbiYosys formal proofs"
	@echo "  make build      Harden tt_um_karburator (and any out-of-date child macros)"
	@echo "  make precheck   Run official Tiny Tapeout precheck"
	@echo "  make export-tt  Export generated RTL into legacy root src/ for tt-gds-action"
	@echo "  make clean      Remove all per-component build/ directories"

gen:
	@for m in $(LIB_MODS); do $(MAKE) -C silicon/lib/$$m gen; done
	$(MAKE) -C silicon/tt_um_karburator gen

test: $(STAMP_HARDCAML)
	$(DOCKER_HARDCAML) dune runtest

formal:
	@for m in $(LIB_MODS); do $(MAKE) -C silicon/lib/$$m formal; done

build:
	$(MAKE) -C silicon/tt_um_karburator build

precheck:
	$(MAKE) -C silicon/tt_um_karburator precheck

export-tt: gen
	cp -f silicon/tt_um_karburator/build/rtl/tt_um_karburator.v     src/project.v
	cp -f silicon/lib/core_pair/build/rtl/core_pair_bb.v            src/core_pair_bb.v
	cp -f silicon/lib/qspi_slave_async/build/rtl/qspi_slave_async.v src/qspi_slave_async.v
	cp -f silicon/lib/pin_crossbar/build/rtl/pin_crossbar.v         src/pin_crossbar.v
	cp -f silicon/lib/circ_buf_pair/build/rtl/circ_buf_pair.v       src/circ_buf_pair.v

clean:
	find $(ROOT_DIR)/silicon -name build -type d -prune -exec rm -rf {} +
