# Shared Make definitions for Karburator (make + docker only).
# Every container runs strictly as the invoking host user (--user UID:GID).
# Every bind-mount dir is created on the host before `docker run` so Docker
# never creates root-owned directories.
.SHELLFLAGS := -eu -c
.DELETE_ON_ERROR:

PDK            ?= ihp-sg13cmos5l
PDK_ROOT       ?= $(ROOT_DIR)/silicon/build/pdk
DUNE_CACHE     ?= $(ROOT_DIR)/silicon/build/dune
LIB_DIR        ?= $(ROOT_DIR)/silicon/lib
TT_SUPPORT_DIR ?= $(shell realpath $(ROOT_DIR)/tt 2>/dev/null || echo $(HOME)/git/tt-support-tools)

HOST_UID       := $(shell id -u)
HOST_GID       := $(shell id -g)
UID_GID        := $(HOST_UID):$(HOST_GID)

IMG_HARDCAML   ?= karburator-hardcaml:local
IMG_EDA        ?= karburator-eda:local
IMG_COCOTB     ?= karburator-cocotb:local

STAMP_HARDCAML := $(ROOT_DIR)/silicon/build/.img_hardcaml
STAMP_EDA      := $(ROOT_DIR)/silicon/build/.img_eda
STAMP_COCOTB   := $(ROOT_DIR)/silicon/build/.img_cocotb

$(STAMP_HARDCAML): $(ROOT_DIR)/build-tools/docker/hardcaml.Dockerfile
	@mkdir -p $(dir $@)
	docker build -t $(IMG_HARDCAML) -f $< $(ROOT_DIR)
	@touch $@

$(STAMP_EDA): $(ROOT_DIR)/build-tools/docker/eda.Dockerfile
	@mkdir -p $(dir $@)
	docker build -t $(IMG_EDA) -f $< $(ROOT_DIR)
	@touch $@

$(STAMP_COCOTB): $(ROOT_DIR)/build-tools/docker/cocotb.Dockerfile
	@mkdir -p $(dir $@)
	docker build -t $(IMG_COCOTB) -f $< $(ROOT_DIR)
	@touch $@

DOCKER_HARDCAML = mkdir -p $(DUNE_CACHE) && docker run --rm --user $(UID_GID) \
	-e HOME=/tmp \
	-e OPAMROOT=/home/opam/.opam \
	-e DUNE_BUILD_DIR=/cache/dune \
	-v $(ROOT_DIR):/workspace \
	-v $(DUNE_CACHE):/cache/dune \
	-w /workspace \
	$(IMG_HARDCAML)

DOCKER_WORKDIR ?= /workspace
DOCKER_EDA = mkdir -p $(PDK_ROOT) && docker run --rm --user $(UID_GID) \
	-e HOME=/tmp \
	-e PDK=$(PDK) \
	-e PDK_ROOT=$(PDK_ROOT) \
	-e PYTHONPATH=/workspace/build-tools/librelane \
	-v $(ROOT_DIR):/workspace \
	-v $(PDK_ROOT):$(PDK_ROOT) \
	-w $(DOCKER_WORKDIR) \
	$(IMG_EDA)

DOCKER_PRECHECK = mkdir -p $(PDK_ROOT) $(PRECHECK_OUT)/reports && docker run --rm --user $(UID_GID) \
	-e HOME=/tmp \
	-e PDK=$(PDK) \
	-e PDK_ROOT=$(PDK_ROOT) \
	-v $(ROOT_DIR):/workspace \
	-v $(PDK_ROOT):$(PDK_ROOT):ro \
	-v $(TT_SUPPORT_DIR):/tt:ro \
	-v $(PRECHECK_OUT)/reports:/tt/precheck/reports \
	-w /tt/precheck \
	$(IMG_EDA) python3 precheck.py

DOCKER_COCOTB = docker run --rm --user $(UID_GID) \
	-e HOME=/tmp \
	-v $(ROOT_DIR):/workspace \
	-w $(DOCKER_WORKDIR) \
	$(IMG_COCOTB)
