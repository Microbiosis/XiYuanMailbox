#!/usr/bin/make -f
#
# XiYuan Mailbox Makefile
#
# Build C extensions for XiYuan Mailbox
#

#==============================================================================
# Configuration
#==============================================================================

# Directories
TOP_DIR := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
PROJECT_DIR := $(abspath $(TOP_DIR)/..)
EXT_DIR := $(PROJECT_DIR)/ext
BUILD_DIR := $(EXT_DIR)/build
SRC_DIR := $(EXT_DIR)/src
INCLUDE_DIR := $(EXT_DIR)/include

# Compiler
CC := gcc
AR := ar
RANLIB := ranlib

# Compiler flags
CFLAGS := -O2 -Wall -fPIC -I$(INCLUDE_DIR) -I/usr/local/include
CFLAGS += -DLUA_USE_LINUX
LDFLAGS := -shared

# Debug mode
DEBUG := 0
ifeq ($(DEBUG),1)
    CFLAGS := -g -O0 -Wall -fPIC -I$(INCLUDE_DIR) -I/usr/local/include -DDEBUG
endif

# Installation directories
PREFIX ?= /usr/local
INSTALL_LIB := $(PREFIX)/lib/lua/5.5
INSTALL_INC := $(PREFIX)/include/xiyuan
INSTALL_BIN := $(PREFIX)/bin

# Module list
MODULES := socket tls thread dns json regex fs

#==============================================================================
# Targets
#==============================================================================

.PHONY: all clean install uninstall

all: all_modules

#==============================================================================
# Build rules
#==============================================================================

all_modules:
	@echo "========================================="
	@echo "  XiYuan Mailbox - Building C Extensions"
	@echo "========================================="
	@mkdir -p $(BUILD_DIR)
	@for mod in $(MODULES); do \
		echo "  Building: libxiyuan_$$mod.so"; \
		$(CC) $(CFLAGS) $(LDFLAGS) \
			$(SRC_DIR)/xiyuan_$$mod.c \
			-o $(BUILD_DIR)/xiyuan_$$mod.so \
			-lssl -lcrypto -lz -lpthread -ldl \
			|| exit 1; \
	done
	@echo ""
	@echo "  Build complete: $(BUILD_DIR)/"
	@echo "========================================="

#==============================================================================
# Clean
#==============================================================================

clean:
	@echo "  Cleaning build files..."
	@rm -rf $(BUILD_DIR)
	@find $(SRC_DIR) -name "*.o" -delete
	@echo "  Clean complete"

#==============================================================================
# Install
#==============================================================================

install:
	@echo "========================================="
	@echo "  XiYuan Mailbox - Installing"
	@echo "========================================="
	@mkdir -p $(INSTALL_LIB) $(INSTALL_INC)
	@for mod in $(MODULES); do \
		echo "  Installing: libxiyuan_$$mod.so"; \
		install -m 755 $(BUILD_DIR)/xiyuan_$$mod.so $(INSTALL_LIB)/; \
	done
	@echo ""
	@echo "  Installing header files..."
	@install -m 644 $(INCLUDE_DIR)/*.h $(INSTALL_INC)/
	@echo ""
	@echo "  Installation complete!"
	@echo "========================================="

uninstall:
	@echo "========================================="
	@echo "  XiYuan Mailbox - Uninstalling"
	@echo "========================================="
	@for mod in $(MODULES); do \
		echo "  Removing: libxiyuan_$$mod.so"; \
		rm -f $(INSTALL_LIB)/libxiyuan_$$mod.so; \
	done
	@echo ""
	@echo "  Removing header files..."
	@rm -rf $(INSTALL_INC)
	@echo ""
	@echo "  Uninstall complete!"
	@echo "========================================="

#==============================================================================
# Test
#==============================================================================

test: build
	@echo "========================================="
	@echo "  XiYuan Mailbox - Testing C Extensions"
	@echo "========================================="
	@for mod in $(MODULES); do \
		if [ -f $(BUILD_DIR)/libxiyuan_$$mod.so ]; then \
			echo "  [OK] libxiyuan_$$mod.so"; \
		else \
			echo "  [FAIL] libxiyuan_$$mod.so"; \
		fi \
	done
	@echo ""
	@echo "  Test complete!"
	@echo "========================================="
