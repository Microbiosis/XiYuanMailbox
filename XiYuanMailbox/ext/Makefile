# XiYuan Mailbox C Extension Makefile
#
# 汐源邮箱 - 潮汐之源，连接无限
#

# Compiler
CC ?= gcc
CXX ?= g++
AR ?= ar

# Flags
CFLAGS := -Wall -Wextra -O2 -fPIC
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
