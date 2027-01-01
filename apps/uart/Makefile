ROOT_DIR := $(abspath ../..)
include $(ROOT_DIR)/build-tools/make/common.mk

.PHONY: test clean

test: $(STAMP_HARDCAML)
	$(DOCKER_HARDCAML) dune runtest apps/uart/test

clean:
	rm -rf build
