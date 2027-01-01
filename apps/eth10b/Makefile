ROOT_DIR := $(abspath ../..)
include $(ROOT_DIR)/build-tools/make/common.mk

.PHONY: formal test clean

formal: DOCKER_WORKDIR := /workspace/apps/eth10b/formal
formal: $(STAMP_EDA)
	@mkdir -p build/formal
	$(DOCKER_EDA) sby -f eth10b_tx.sby -d ../build/formal/eth10b_tx

test: formal

clean:
	rm -rf build
