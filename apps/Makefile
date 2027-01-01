ROOT_DIR := $(abspath ..)
include $(ROOT_DIR)/build-tools/make/common.mk

APPS := $(patsubst %/Makefile,%,$(wildcard */Makefile))

.PHONY: test clean

test:
	@for a in $(APPS); do $(MAKE) -C $$a test; done

clean:
	@for a in $(APPS); do $(MAKE) -C $$a clean; done
