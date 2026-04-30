#!/usr/bin/make -f
#[[
  XiYuan Mailbox 主 Makefile

  用于构建汐源邮箱的 C 扩展模块
]]

#==============================================================================
# 配置
#==============================================================================

# 目录
TOP_DIR := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
PROJECT_DIR := $(abspath $(TOP_DIR)/..)
EXT_DIR := $(PROJECT_DIR)/ext
BUILD_DIR := $(EXT_DIR)/build
SRC_DIR := $(EXT_DIR)/src
INCLUDE_DIR := $(EXT_DIR)/include

# 编译器
CC := gcc
AR := ar
RANLIB := ranlib

# 编译选项
CFLAGS := -O2 -Wall -fPIC -I$(INCLUDE_DIR) -I/usr/local/include
CFLAGS += -DLUA_USE_LINUX
LDFLAGS := -shared

# 调试模式
DEBUG := 0
ifeq ($(DEBUG),1)
    CFLAGS := -g -O0 -Wall -fPIC -I$(INCLUDE_DIR) -I/usr/local/include -DDEBUG
endif

# 安装目录
PREFIX ?= /usr/local
INSTALL_LIB := $(PREFIX)/lib/lua/5.5
INSTALL_INC := $(PREFIX)/include/xiyuan
INSTALL_BIN := $(PREFIX)/bin

# 模块列表
MODULES := socket tls thread dns json regex fs

#==============================================================================
# 目标
#==============================================================================

.PHONY: all clean install uninstall

all: build

#==============================================================================
# 构建规则
#==============================================================================

build:
	@echo "========================================="
	@echo "  汐源邮箱 - 编译 C 扩展"
	@echo "========================================="
	@mkdir -p $(BUILD_DIR)
	@for mod in $(MODULES); do \
		echo "  编译: libxiyuan_$$mod.so"; \
		$(CC) $(CFLAGS) $(LDFLAGS) \
			$(SRC_DIR)/xiyuan_$$mod.c \
			-o $(BUILD_DIR)/xiyuan_$$mod.so \
			-lssl -lcrypto -lz -lpthread -ldl \
			|| exit 1; \
	done
	@echo ""
	@echo "  编译完成: $(BUILD_DIR)/"
	@echo "========================================="

#==============================================================================
# 清理
#==============================================================================

clean:
	@echo "  清理编译文件..."
	@rm -rf $(BUILD_DIR)
	@find $(SRC_DIR) -name "*.o" -delete
	@echo "  清理完成"

#==============================================================================
# 安装
#==============================================================================

install:
	@echo "========================================="
	@echo "  汐源邮箱 - 安装"
	@echo "========================================="
	@mkdir -p $(INSTALL_LIB) $(INSTALL_INC)
	@for mod in $(MODULES); do \
		echo "  安装: libxiyuan_$$mod.so"; \
		install -m 755 $(BUILD_DIR)/xiyuan_$$mod.so $(INSTALL_LIB)/; \
	done
	@echo ""
	@echo "  安装头文件..."
	@install -m 644 $(INCLUDE_DIR)/*.h $(INSTALL_INC)/
	@echo ""
	@echo "  安装完成!"
	@echo "  库目录: $(INSTALL_LIB)"
	@echo "  头文件: $(INSTALL_INC)"
	@echo "========================================="

#==============================================================================
# 卸载
#==============================================================================

uninstall:
	@echo "  卸载汐源邮箱 C 扩展..."
	@for mod in $(MODULES); do \
		rm -f $(INSTALL_LIB)/xiyuan_$$mod.so; \
	done
	@rm -rf $(INSTALL_INC)
	@echo "  卸载完成"

#==============================================================================
# 测试
#==============================================================================

test: build
	@echo "========================================="
	@echo "  汐源邮箱 - 测试"
	@echo "========================================="
	@for mod in $(MODULES); do \
		if [ -f $(BUILD_DIR)/xiyuan_$$mod.so ]; then \
			echo "  测试: $$mod"; \
			ldd $(BUILD_DIR)/xiyuan_$$mod.so | grep -q "not found" && \
				(echo "  错误: $$mod 缺少依赖"; exit 1) || \
				echo "    OK"; \
		fi; \
	done
	@echo "  所有测试通过!"
	@echo "========================================="

#==============================================================================
# 跨平台编译
#==============================================================================

# ARM (32-bit)
build-arm:
	@mkdir -p $(BUILD_DIR)
	@CC=arm-linux-gnueabihf-gcc \
		$(MAKE) build

# ARM64
build-arm64:
	@mkdir -p $(BUILD_DIR)
	@CC=aarch64-linux-gnu-gcc \
		$(MAKE) build

# Windows (MinGW)
build-win:
	@mkdir -p $(BUILD_DIR)
	@CC=x86_64-w64-mingw32-gcc \
		LDFLAGS="-shared -lws2_32 -lcrypt32" \
		$(MAKE) build

# iOS (交叉编译需要 Xcode)
build-ios:
	@echo "iOS 编译需要 Xcode 和 iOS SDK"
	@exit 1

#==============================================================================
# 帮助
#==============================================================================

help:
	@echo "汐源邮箱 Makefile"
	@echo ""
	@echo "用法:"
	@echo "  make [目标]"
	@echo ""
	@echo "目标:"
	@echo "  all       编译所有模块 (默认)"
	@echo "  build     编译所有模块"
	@echo "  clean     清理编译文件"
	@echo "  install   安装到系统"
	@echo "  uninstall 卸载"
	@echo "  test      运行测试"
	@echo ""
	@echo "  build-arm    交叉编译 ARM (32-bit)"
	@echo "  build-arm64  交叉编译 ARM64"
	@echo "  build-win    交叉编译 Windows"
	@echo ""
	@echo "变量:"
	@echo "  PREFIX=$(PREFIX)  安装目录"
	@echo "  DEBUG=$(DEBUG)    调试模式"
	@echo ""
