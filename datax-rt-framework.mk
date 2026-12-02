# Copyright (c) 2026 Analog Devices, Inc.
# SPDX-License-Identifier: BSD-3-Clause

################################################################################
# Environment for the tools
#
# No shell activation is needed. Nothing should be exported (see the TEMPORARY export below). The paths are Make variables from
# sdk.yml; DXRT_ENV hands them, and the tool PATH, to the one command that needs them. Put
# $(DXRT_ENV) after `env` in front of the command.
################################################################################
dxrt_empty :=
dxrt_space := $(dxrt_empty) $(dxrt_empty)

DATAX_RT_FRAMEWORK_WORKSPACE ?= $(WORKSPACE)
ALIF_APSS_IMAGES             ?= $(ALIF_APSS_DIR)
ALIF_APSS_SYSROOT            ?= $(ALIF_APSS_DIR)/sysroot

DXRT_ENV_VARS := DATAX_RT_FRAMEWORK_ROOT \
                 DATAX_RT_FRAMEWORK_WORKSPACE \
                 DXRT_VENV \
                 DATAX_RT_PACKAGE_ALIF_ROOT \
                 DATAX_RT_PACKAGE_PATH \
                 ZEPHYR_WORKSPACE \
                 ZEPHYR_BASE \
                 ZEPHYR_SDK_DIR \
                 ZEPHYR_SDK_INSTALL_DIR \
                 MAXIM_LIBRARIES \
                 ARM_NONE_EABI_DIR \
                 DXRT_LLVM_BIN \
                 JLINK_DIR \
                 ALIF_SETOOLS_DIR \
                 ALIF_APSS_IMAGES \
                 ALIF_APSS_SYSROOT \
                 CRAMFS_TOOLS_DIR

# Colon-separated lists, one entry per line.
DXRT_PATH_DIRS := $(DXRT_VENV)/bin \
                  $(ARM_NONE_EABI_DIR)/bin \
                  $(DXRT_LLVM_BIN) \
                  $(JLINK_DIR) \
                  $(DATAX_RT_FRAMEWORK_ROOT)/scripts

DXRT_CMAKE_PREFIX_DIRS := $(DATAX_RT_FRAMEWORK_ROOT)/cmake \
                          $(WORKSPACE)/cmake-packages

dxrt_colon_list = $(subst $(dxrt_space),:,$(strip $(1)))

DXRT_CMAKE_PATH = $(call dxrt_colon_list,$(DXRT_CMAKE_PREFIX_DIRS))
DXRT_NPROC = $$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)

# Non-empty when DXRT_EXAMPLE was given on the command line or in the environment.
DXRT_EXAMPLE_GIVEN := $(if $(filter-out undefined default file,$(origin DXRT_EXAMPLE)),yes)

DXRT_ENV = $(foreach v,$(DXRT_ENV_VARS),'$(v)=$($(v))') \
           "PATH=$(call dxrt_colon_list,$(DXRT_PATH_DIRS)):$$PATH" \
           "CMAKE_PREFIX_PATH=$(DXRT_CMAKE_PATH)$${CMAKE_PREFIX_PATH:+:$$CMAKE_PREFIX_PATH}" \
           "CMAKE_BUILD_PARALLEL_LEVEL=$${CMAKE_BUILD_PARALLEL_LEVEL:-$(DXRT_NPROC)}"

# TEMPORARY: export the same environment, so that example targets run directly
# (make e8_mic, make iio_demo-build, ...) also see it. Their cim.mk files call
# cmake without `env $(DXRT_ENV)`.
#
# We would like to avoid `export`. It works like a global variable in C: every
# recipe now sees these names, and they can shadow variables of other
# components when datax-rt-framework is used together with them. The goal is
# still to pass the values only to the command that needs them, with
# $(DXRT_ENV). Remove these exports when the cim.mk files do that.
export $(DXRT_ENV_VARS)
# Sub-makes read this file again; prepend only once.
dxrt_path_prefix := $(call dxrt_colon_list,$(DXRT_PATH_DIRS))
export PATH := $(strip \
    $(if $(findstring $(dxrt_path_prefix):,$(PATH)),\
         $(PATH),\
         $(dxrt_path_prefix):$(PATH)))
export CMAKE_PREFIX_PATH := $(strip \
    $(if $(findstring $(DXRT_CMAKE_PATH),$(CMAKE_PREFIX_PATH)),\
         $(CMAKE_PREFIX_PATH),\
         $(DXRT_CMAKE_PATH)$(if $(CMAKE_PREFIX_PATH),:$(CMAKE_PREFIX_PATH))))
export CMAKE_BUILD_PARALLEL_LEVEL ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)

################################################################################
# Examples and packages
#
# Framework examples (examples/*) and workspace apps (apps/*) are always part
# of the SDK build. Explicit DATAX_RT_PACKAGE_PATH roots expose package
# examples to the workspace. Examples select their own build dependencies
# through DXRT_REQUIRED_PACKAGE_IDS.
################################################################################
DXRT_SDK_PACKAGE_DIRS := $(sort $(subst :,$(dxrt_space),$(DATAX_RT_PACKAGE_PATH)))

$(foreach dir,$(DXRT_SDK_PACKAGE_DIRS),$(if $(wildcard $(dir)/dxrt-package.yaml \
    $(dir)/targets/. $(dir)/modules/CMakeLists.txt),,\
    $(error DATAX_RT_PACKAGE_PATH entry '$(dir)' is not a package root)))

# The framework checkout is linked or cloned into the workspace after `cim
# init`.
ifeq ($(wildcard $(DATAX_RT_FRAMEWORK_DIR)),)
$(warning Framework checkout not found at $(DATAX_RT_FRAMEWORK_DIR). To build your own checkout, \
    link it: ln -s /path/to/datax-rt-framework $(DATAX_RT_FRAMEWORK_DIR))
endif

################################################################################
# Output folder
#
# The framework's cim.mk files write to $(DATAX_RT_FRAMEWORK_ROOT)/build with
# fixed paths. We do not change the framework, so $(DATAX_RT_FRAMEWORK_ROOT)/build
# becomes a link to $(DXRT_BUILD_DIR) under $(OUTPUT_DIR). All build artifacts
# then end up in one folder in the workspace, as in the other targets.
#
# This runs when Make reads this file, because examples can be built directly
# (make e8_mic) without going through a target of ours. An existing real
# build folder is moved to the output folder once. The link is added to the
# checkout's .git/info/exclude (local, not a commit), because the framework's
# .gitignore pattern `build*/` does not match a link.
################################################################################
OUTPUT_DIR ?= $(WORKSPACE)/out
DXRT_BUILD_DIR ?= $(OUTPUT_DIR)/datax-rt-framework
DXRT_BUILD_LINK := $(DATAX_RT_FRAMEWORK_ROOT)/build

ifneq ($(wildcard $(DATAX_RT_FRAMEWORK_ROOT)/.),)
dxrt_link_error := $(shell \
    mkdir -p "$(OUTPUT_DIR)" || exit 1; \
    if [ -d "$(DXRT_BUILD_LINK)" ] && [ ! -L "$(DXRT_BUILD_LINK)" ]; then \
        if [ -e "$(DXRT_BUILD_DIR)" ]; then \
            echo "both $(DXRT_BUILD_LINK) and $(DXRT_BUILD_DIR) exist"; exit 0; \
        fi; \
        mv "$(DXRT_BUILD_LINK)" "$(DXRT_BUILD_DIR)" || exit 1; \
    fi; \
    mkdir -p "$(DXRT_BUILD_DIR)" || exit 1; \
    [ "$$(readlink "$(DXRT_BUILD_LINK)")" = "$(DXRT_BUILD_DIR)" ] || \
        ln -sfn "$(DXRT_BUILD_DIR)" "$(DXRT_BUILD_LINK)"; \
    if [ -d "$(DATAX_RT_FRAMEWORK_ROOT)/.git/info" ] && \
       ! grep -qx "/build" "$(DATAX_RT_FRAMEWORK_ROOT)/.git/info/exclude" 2>/dev/null; then \
        echo "/build" >> "$(DATAX_RT_FRAMEWORK_ROOT)/.git/info/exclude"; \
    fi \
    2>&1)
$(if $(dxrt_link_error),$(error Cannot link the build folder: $(dxrt_link_error)))
endif

# The example directories whose cim.mk files are included, in the order they
# are listed. The external-package tutorial container is excluded; its nested
# package is enabled explicitly through DATAX_RT_PACKAGE_PATH, not as a
# framework example.
DXRT_SDK_FRAMEWORK_EXAMPLE_DIRS := $(filter-out %/external_package/,$(wildcard \
    $(DATAX_RT_FRAMEWORK_DIR)/examples/*/))

DXRT_SDK_EXAMPLE_DIRS := $(sort $(DXRT_SDK_FRAMEWORK_EXAMPLE_DIRS) $(wildcard apps/*/)) \
    $(foreach dir,$(DXRT_SDK_PACKAGE_DIRS),$(sort $(wildcard $(dir)/examples/*/)))

DXRT_SDK_EXAMPLE_DIRS := $(patsubst %/,%,$(DXRT_SDK_EXAMPLE_DIRS))
DXRT_SDK_EXAMPLES := $(notdir $(DXRT_SDK_EXAMPLE_DIRS))

# The example named on the command line or in the environment, otherwise all of them.
DXRT_EXAMPLES := $(if $(DXRT_EXAMPLE_GIVEN),$(DXRT_EXAMPLE),$(DXRT_SDK_EXAMPLES))

include $(wildcard $(addsuffix /cim.mk,$(DXRT_SDK_PACKAGE_DIRS)))
include $(wildcard $(addsuffix /cim.mk,$(DXRT_SDK_EXAMPLE_DIRS)))

.PHONY: sdk-run datax-rt-framework-build datax-rt-framework-clean datax-rt-framework-test \
        datax-rt-framework-flash datax-rt-framework-run datax-rt-framework-help \
        datax-rt-framework-west-config datax-rt-framework-west-sync \
        datax-rt-framework-zephyr-pip-deps

# DXRT_TARGET is deliberately not defaulted here: build-wide recipes such as
# sdk-build, sdk-clean and sdk-help run without a target. An example that needs
# one fails when its recipe uses it (see examples/*/cim.mk).

# Shared helpers for examples' cim.mk files.

# Usage: $(call HAS_CMAKE_TARGET,<cmake-invocation>,<preset>,<target-name>)
HAS_CMAKE_TARGET = $(1) --build --preset "$(2)" --target help 2>/dev/null | grep -qw $(3)

# Usage: $(call HAS_BIN,<path>)
HAS_BIN = [ -f "$(1)" ]

################################################################################
# Makefile targets
################################################################################
sdk-run:
	@env $(DXRT_ENV) $(MAKE) --no-print-directory datax-rt-framework-run

# mkrootfs.sh needs mkcramfs, built by cramfs-tools.mk. Only when the cramfs-tools
# git is in the workspace.
DXRT_CRAMFS_BUILD := $(if $(wildcard $(CRAMFS_TOOLS_DIR)),cramfs-tools-build)

# One sub-make per phase. -k keeps building the other examples after a failure.
datax-rt-framework-build: $(DXRT_CRAMFS_BUILD)
	@env $(DXRT_ENV) $(MAKE) -k --no-print-directory $(addsuffix -build,$(DXRT_EXAMPLES))

datax-rt-framework-clean:
	@$(if $(DXRT_EXAMPLE_GIVEN),\
	  env $(DXRT_ENV) $(MAKE) --no-print-directory $(DXRT_EXAMPLE)-clean,\
	  rm -rf "$(DXRT_BUILD_DIR)")

datax-rt-framework-test:
	cd "$(DATAX_RT_FRAMEWORK_ROOT)" && env $(DXRT_ENV) cmake --workflow --preset tests-linux

datax-rt-framework-flash:
	@env $(DXRT_ENV) $(MAKE) --no-print-directory $(DXRT_EXAMPLE)-flash

datax-rt-framework-run:
	@env $(DXRT_ENV) $(MAKE) --no-print-directory $(DXRT_EXAMPLE)-run

datax-rt-framework-help:
	@echo "Workspace:"
	@echo "  make sdk-envsetup      provision the complete workspace"
	@echo ""
	@echo "Current example: DXRT_EXAMPLE=$(DXRT_EXAMPLE)"
	@echo "  make sdk-build         build DXRT_EXAMPLE, or ALL examples/apps if" \
	      "DXRT_EXAMPLE is not overridden"
	@echo "  make sdk-clean         clean DXRT_EXAMPLE, or the entire build directory if" \
	      "DXRT_EXAMPLE is not overridden"
	@echo "  make sdk-test          run the host unit and integration tests (cmake" \
	      "--workflow --preset tests-linux)"
	@echo "  make sdk-run           build, prepare, and flash/run DXRT_EXAMPLE (always a" \
	      "single example)"
	@echo "  make sdk-flash         flash DXRT_EXAMPLE   (embedded examples only; always a" \
	      "single example)"
	@echo "  make sdk-help          show this, or DXRT_EXAMPLE=<name> for its own -help"
	@echo ""
	@echo "Override the default with DXRT_EXAMPLE=<name>. build/clean fall back to acting on ALL"
	@echo "examples/apps when not overridden; run/flash always act on a single example."
	@echo ""
	@echo "Multi-board examples act on every board unless you pick one: make sdk-build" \
	      "DXRT_EXAMPLE=<name> DXRT_TARGET=<board/soc/subsystem>"
	@echo "DXRT_TARGET has no default; an example that needs one reports its supported values."
	@echo ""
	@echo "Or drive one directly: make <name> / <name>-build / <name>-run / <name>-flash /" \
	      "<name>-clean / <name>-help"
	@echo ""
	@echo "Package roots: $(if $(DXRT_SDK_PACKAGE_DIRS),$(DXRT_SDK_PACKAGE_DIRS),none)"
	@echo "Available examples and apps:"
	@$(foreach name,$(DXRT_SDK_EXAMPLES),echo "    $(name)";)
	@if [ -n "$(DXRT_EXAMPLE_GIVEN)" ]; then \
	  echo ""; \
	  echo "--------------------------------------------------------------------------------"; \
	  echo ""; \
	  env $(DXRT_ENV) $(MAKE) --no-print-directory $(DXRT_EXAMPLE)-help; \
	fi

################################################################################
# West workspace
#
# West lives under zephyr-ws and uses the framework checkout through a symlink.
# Invoked from sdk.yml's install: steps through $(MAKE), because the lines of a
# `commands:` block run in separate shells.
################################################################################
DXRT_WEST_BIN ?= $(DXRT_VENV)/bin/west
ZEPHYR_WORKSPACE ?= $(WORKSPACE)/zephyr-ws

# Run from the workspace and ignore any inherited ZEPHYR_BASE or west
# configuration. The venv comes first on PATH because west looks up the venv's
# cmake there and sdk-envsetup runs before
# the workspace is activated.
DXRT_WEST = cd "$(ZEPHYR_WORKSPACE)" && \
            env -u ZEPHYR_BASE \
                PATH="$(DXRT_VENV)/bin:$$PATH" \
                WEST_CONFIG_LOCAL="$(ZEPHYR_WORKSPACE)/.west/config" \
                "$(DXRT_WEST_BIN)"

# Written by hand instead of `west init -l`, which resolves a symlinked
# (injected) checkout and would create .west next to its target. An existing
# workspace is never switched to another manifest, so the flavor cannot change
# silently.
datax-rt-framework-west-config:
	@test -f "$(DATAX_RT_FRAMEWORK_DIR)/$(DXRT_WEST_MANIFEST_FILE)" || { \
	  echo "ERROR: west manifest not found:" \
	       "$(DATAX_RT_FRAMEWORK_DIR)/$(DXRT_WEST_MANIFEST_FILE)" >&2; exit 1; }
	@test ! -e "$(WORKSPACE)/.west" || { \
	  echo "ERROR: root-level .west found;" \
	       "create a new CIM workspace for the zephyr-ws layout." >&2; exit 1; }
	@mkdir -p "$(ZEPHYR_WORKSPACE)"
	@if [ -e "$(ZEPHYR_WORKSPACE)/datax-rt-framework" ] || \
	   [ -L "$(ZEPHYR_WORKSPACE)/datax-rt-framework" ]; then \
	  test -L "$(ZEPHYR_WORKSPACE)/datax-rt-framework" && \
	  test "$(ZEPHYR_WORKSPACE)/datax-rt-framework" -ef "$(DATAX_RT_FRAMEWORK_DIR)" || { \
	    echo "ERROR: $(ZEPHYR_WORKSPACE)/datax-rt-framework" \
	         "is not a symlink to the active checkout." >&2; exit 1; }; \
	else \
	  ln -s "$(DATAX_RT_FRAMEWORK_DIR)" "$(ZEPHYR_WORKSPACE)/datax-rt-framework"; \
	fi
	@if [ -f "$(ZEPHYR_WORKSPACE)/.west/config" ]; then \
	  grep -qx "path = datax-rt-framework" "$(ZEPHYR_WORKSPACE)/.west/config" && \
	  grep -qx "file = $(DXRT_WEST_MANIFEST_FILE)" "$(ZEPHYR_WORKSPACE)/.west/config" || { \
	    echo "ERROR: $(ZEPHYR_WORKSPACE)/.west selects a different west manifest;" \
	         "refusing to switch." >&2; exit 1; }; \
	else \
	  mkdir -p "$(ZEPHYR_WORKSPACE)/.west" && \
	  printf '[manifest]\npath = datax-rt-framework\nfile = %s\n\n[update]\nnarrow = true\n' \
	    "$(DXRT_WEST_MANIFEST_FILE)" > "$(ZEPHYR_WORKSPACE)/.west/config"; \
	fi

# CIM keeps the mirror location in its workspace marker and exposes no variable
# for it. With -no-mirror the marker still lists a default mirror_path, so
# no_mirror has to be checked as well.
datax-rt-framework-west-sync: datax-rt-framework-west-config
	@marker() { sed -n "s/^$$1:[[:space:]]*//p" "$(WORKSPACE)/.workspace" 2>/dev/null | \
	            head -n 1 | tr -d "\"'"; }; \
	mirror="$$(marker mirror_path)"; \
	if [ "$$(marker no_mirror)" != true ] && [ -n "$$mirror" ]; then \
	  cache="--auto-cache $$mirror/west"; \
	else \
	  cache=""; echo "No CIM mirror configured; west clones from the remotes."; \
	fi; \
	$(DXRT_WEST) update --narrow --fetch-opt=--depth=1 $$cache

# Zephyr's requirements only exist once west-sync has fetched Zephyr.
datax-rt-framework-zephyr-pip-deps:
	@$(DXRT_WEST) packages pip --install && $(DXRT_WEST) zephyr-export
