# XiYuan Mailbox C Extension Makefile
#
# 汐源邮箱 - 潮汐之源，连接无限
#
# 支持多架构编译:
#   make                    # 自动检测当前架构
#   make ARCH=arm64         # ARM 64-bit (AArch64)
#   make ARCH=arm32         # ARM 32-bit (ARMv7)
#   make ARCH=riscv64       # RISC-V 64-bit
#   make ARCH=x86           # x86 32-bit
#   make CROSS_COMPILE=aarch64-linux-gnu-  # 交叉编译

# Compiler
CC ?= gcc
CXX ?= g++
AR ?= ar

# Architecture selection
ARCH ?= $(shell uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/;s/armv7l/arm32/;s/riscv64/riscv64/')
CROSS_COMPILE ?=

# Architecture-specific flags
ifeq ($(ARCH),arm64)
    CFLAGS_ARCH := -march=armv8-a
else ifeq ($(ARCH),arm32)
    CFLAGS_ARCH := -march=armv7-a -mfpu=neon
else ifeq ($(ARCH),riscv64)
    CFLAGS_ARCH := -march=rv64gc
else ifeq ($(ARCH),x86)
    CFLAGS_ARCH := -m32
endif

# Flags
CFLAGS := -Wall -Wextra -O2 -fPIC $(CFLAGS_ARCH)
CFLAGS += -I$(LUA_INCLUDE_DIR)
CFLAGS += -I.

# Libraries
LDFLAGS := -shared
LDFLAGS += -L$(LUA_LIB_DIR) -llua

# Targets
TARGETS := xiyuan_json.so xiyuan_socket.so xiyuan_hash.so xiyuan_tls.so

# Directories
BUILD_DIR := build
SRC_DIR := .

# Source files
JSON_SRC := $(SRC_DIR)/xiyuan_json.c
SOCKET_SRC := $(SRC_DIR)/xiyuan_socket.c
HASH_SRC := $(SRC_DIR)/xiyuan_hash.c
TLS_SRC := $(SRC_DIR)/xiyuan_tls.c

# Object files
JSON_OBJ := $(BUILD_DIR)/xiyuan_json.o
SOCKET_OBJ := $(BUILD_DIR)/xiyuan_socket.o
HASH_OBJ := $(BUILD_DIR)/xiyuan_hash.o
TLS_OBJ := $(BUILD_DIR)/xiyuan_tls.o

# Common objects
COMMON_OBJ := $(BUILD_DIR)/xiyuan.o

# Default target
.PHONY: all clean json socket hash tls test install

all: $(TARGETS)

# Create build directory
$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# Compile common library
$(COMMON_OBJ): $(SRC_DIR)/xiyuan.c $(SRC_DIR)/xiyuan.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

# xiyuan_json module
$(JSON_OBJ): $(JSON_SRC) $(COMMON_OBJ)
	$(CC) $(CFLAGS) -c $< -o $@

xiyuan_json.so: $(JSON_OBJ) $(COMMON_OBJ)
	$(CC) $(LDFLAGS) $^ -o $@

json: xiyuan_json.so

# xiyuan_socket module
$(SOCKET_OBJ): $(SOCKET_SRC) $(COMMON_OBJ) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

xiyuan_socket.so: $(SOCKET_OBJ) $(COMMON_OBJ)
	$(CC) $(LDFLAGS) $^ -o $@

socket: xiyuan_socket.so

# xiyuan_hash module
$(HASH_OBJ): $(HASH_SRC) $(COMMON_OBJ) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

xiyuan_hash.so: $(HASH_OBJ) $(COMMON_OBJ)
	$(CC) $(LDFLAGS) $^ -o $@

hash: xiyuan_hash.so

# xiyuan_tls module
$(TLS_OBJ): $(TLS_SRC) $(COMMON_OBJ) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

xiyuan_tls.so: $(TLS_OBJ) $(COMMON_OBJ)
	$(CC) $(LDFLAGS) $^ -o $@

tls: xiyuan_tls.so

# Clean
clean:
	rm -rf $(BUILD_DIR) *.so

# Test
test:
	@echo "Running tests..."
	@for test in $(wildcard test/*.lua); do \
		echo "Testing $$test..."; \
		lua $$test || exit 1; \
	done

# Install
install: $(TARGETS)
	install -d $(DESTDIR)$(LUA_CPATH)
	install -m 755 *.so $(DESTDIR)$(LUA_CPATH)

# Detect Lua paths
$(eval LUA_VERSION := $(shell lua -v 2>&1 | grep -oP '\d\.\d'))
$(eval LUA_INCLUDE_DIR := $(shell lua -e 'print(package.path:gsub("[^/]*$", ""))' 2>/dev/null || echo "/usr/include/lua5.4"))
$(eval LUA_LIB_DIR := $(shell lua -e 'print(package.cpath:gsub("[^/]*$", ""))' 2>/dev/null || echo "/usr/lib"))

# Debug build
debug: CFLAGS += -g -O0 -DDEBUG
debug: clean all

# Release build
release: CFLAGS += -DNDEBUG -O3
release: clean all
