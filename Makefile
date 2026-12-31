CC = ppc-amigaos-gcc
STRIP = ppc-amigaos-strip
# -MMD -MP emits .d files alongside each .o so editing a header forces
# the right TUs to recompile on the next make (avoids stale-object bugs
# when struct layouts change in headers).
CFLAGS_COMMON = -Wall -D__AMIGAOS4__ -U__USE_INLINE__ -I./include -fno-tree-loop-distribute-patterns -MMD -MP
# -fdata-sections is deliberately absent: combined with the release link's
# --gc-sections it gave the $VER: string in main.c its own unreferenced
# section, which the linker then collected -- shipped binaries carried no
# version string and AmigaOS `Version` reported nothing.  Function-level
# GC is kept; only per-data-object sections are given up.
CFLAGS = $(CFLAGS_COMMON) -O2 -ffunction-sections
CFLAGS_DEBUG = $(CFLAGS_COMMON) -O2 -DDEBUG
LDFLAGS = -nostartfiles -nodefaultlibs -lgcc
LDFLAGS_RELEASE = $(LDFLAGS) -Wl,--gc-sections

BUILD_DIR = build
OBJ_DIR = $(BUILD_DIR)/obj
OBJ_DIR_DBG = $(BUILD_DIR)/obj-debug
TARGET = $(BUILD_DIR)/Virtio9PFS-handler
TARGET_DEBUG = $(BUILD_DIR)/Virtio9PFS-handler.debug
TEST_TARGET = $(BUILD_DIR)/test_9p

SRC = src/main.c \
      src/fuse_ops.c \
      src/p9_client.c \
      src/p9_marshal.c \
      src/fid_pool.c \
      src/pci/pci_discovery.c \
      src/pci/pci_modern_detect.c \
      src/virtio/virtio_init.c \
      src/virtio/virtqueue.c \
      src/virtio/virtio_irq.c

OBJ = $(patsubst src/%.c, $(OBJ_DIR)/%.o, $(SRC))
OBJ_DEBUG = $(patsubst src/%.c, $(OBJ_DIR_DBG)/%.o, $(SRC))

# WSL2 shared folder (mapped into QEMU as virtfs + USB FAT drive)
SHARED_DIR = $(HOME)/shared

all: $(TARGET)

debug: $(TARGET_DEBUG)

$(TARGET): $(OBJ)
	$(CC) $(OBJ) -o $(TARGET) $(LDFLAGS_RELEASE)
	$(STRIP) --strip-unneeded $(TARGET)

$(TARGET_DEBUG): $(OBJ_DEBUG)
	$(CC) $(OBJ_DEBUG) -o $(TARGET_DEBUG) $(LDFLAGS)

# Release objects
$(OBJ_DIR)/%.o: src/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

# Debug objects
$(OBJ_DIR_DBG)/%.o: src/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS_DEBUG) -c $< -o $@

test: $(TEST_TARGET)

$(TEST_TARGET): test/test_9p.c
	@mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) test/test_9p.c -o $(TEST_TARGET) -lauto

# Host-native unit test for p9_marshal bounds.  Builds with the host
# compiler (gcc), NOT the PPC cross-compiler -- runs as a normal
# Linux/Windows binary.  Used by tools/qemu-regression/robustness Tier 15.2.
HOST_CC ?= gcc
TEST_NATIVE_TARGET = $(BUILD_DIR)/test_p9_marshal_native

test-native: $(TEST_NATIVE_TARGET)

$(TEST_NATIVE_TARGET): test/test_p9_marshal.c test/exec/types.h src/p9_marshal.c include/p9_protocol.h
	@mkdir -p $(BUILD_DIR)
	$(HOST_CC) -Wall -O2 -I test -I include test/test_p9_marshal.c -o $@

# Distribution --------------------------------------------------------------
# `make dist`     — collect the files of a release under build/Virtio9PFS/
#                   (handler + DOSDriver + docs, and the debug build
#                   and test program for our own use).
#
# The released archive is an installer made with Alpaca
# (https://github.com/derfsss/alpaca) from these files.
DIST_DIR = $(BUILD_DIR)/Virtio9PFS

dist: all debug test
	rm -rf $(DIST_DIR)
	mkdir -p $(DIST_DIR)
	cp $(TARGET) $(DIST_DIR)/Virtio9PFS-handler
	cp DOSDriver/SHARED $(DIST_DIR)/SHARED
	cp $(TARGET_DEBUG) $(DIST_DIR)/Virtio9PFS-handler.debug
	cp $(TEST_TARGET) $(DIST_DIR)/test_9p
	cp README.txt $(DIST_DIR)/README
	cp CHANGELOG.md $(DIST_DIR)/CHANGELOG
	@echo "=== Files of the release ==="
	@find $(DIST_DIR) -type f | sort

clean:
	rm -rf $(BUILD_DIR)

# Dev convenience: copy the build products into the QEMU shared folder
# (mapped into the guest as virtfs).  Machine-specific — override
# SHARED_DIR as needed.
install: all debug test
	cp $(TARGET) $(SHARED_DIR)/Virtio9PFS-handler
	cp $(TARGET_DEBUG) $(SHARED_DIR)/Virtio9PFS-handler.debug
	cp DOSDriver/SHARED $(SHARED_DIR)/SHARED.DOSDriver
	cp $(TEST_TARGET) $(SHARED_DIR)/test_9p

help:
	@echo "Virtio9PFS-handler build system"
	@echo ""
	@echo "  make all       - release handler (default)"
	@echo "  make debug     - debug handler (DPRINTF active)"
	@echo "  make test      - AmigaOS test program"
	@echo "  make dist      - collect the release files in $(DIST_DIR)/"
	@echo "  make install   - copy builds to \$$(SHARED_DIR) (dev only)"
	@echo "  make clean     - remove $(BUILD_DIR)/"

.PHONY: all debug clean install test dist help

# Pull in auto-generated header dependency files (-MMD -MP).  '-' suppresses
# 'no such file' on first build before any .d exists.
-include $(OBJ:.o=.d) $(OBJ_DEBUG:.o=.d)
