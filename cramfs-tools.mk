# Copyright (c) 2026 Analog Devices, Inc.
# SPDX-License-Identifier: BSD-3-Clause

################################################################################
# cramfs-tools: mkcramfs/cramfsck for repacking the A32 rootfs
# (lib/target/alif/.../linux/mkrootfs.sh in the framework)
#
# Needs glibc headers, so it is built on Linux only.
################################################################################
.PHONY: cramfs-tools-build

cramfs-tools-build:
ifeq ($(shell uname -s),Linux)
	$(MAKE) -C "$(CRAMFS_TOOLS_DIR)"
else
	@echo "cramfs-tools skipped: it needs glibc headers (host is $(shell uname -s))."
endif
