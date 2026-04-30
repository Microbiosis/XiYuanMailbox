# ============================================================
# 汐源邮箱 C/C++ 扩展 Makefile
# ============================================================
#
# 「汐之渊深，源之流长」—— 汐源邮箱，让每一封邮件都找到归宿
#
# 用法:
#   make           - 编译所有模块
#   make clean     - 清理构建产物
#   make install   - 安装到系统目录
#   make test      - 运行测试
#   make doc       - 生成文档
#

# ============================================================
# 项目配置
# ============================================================

PROJECT_NAME   := xiyuan
PROJECT_VER    := 2.0.0
PROJECT_DESC   := XiYuan Mailbox Native Extensions

# 源码目录
SRC_DIR        := src
INC_DIR        := include

# 构建目录
BUILD_DIR      := build
OBJ_DIR        := $(BUILD_DIR)/obj
BIN_DIR        := $(BUILD_DIR)/lib
LIB_DIR        := lib

# 临时目录
TMP_DIR        := tmp

# ============================================================
# 编译器配置
# ============================================================

CC             := gcc
CXX            := g++
AR             := ar

# 编译选项
CFLAGS         := -Wall -Wextra -Wpedantic -std=c11 -O2 -DNDEBUG
CXXFLAGS       := -Wall -Wextra -Wpedantic -std=c++17 -O2 -DNDEBUG

# 调试选项
DEBUG_CFLAGS   := -Wall -Wextra -Wpedantic -std=c11 -g -O0 -DDEBUG -D_DEBUG
DEBUG_CXXFLAGS := -Wall -Wextra -Wpedantic -std=c++17 -g -O0 -DDEBUG -D_DEBUG

# 优化选项
OPTFLAGS       := -ffast-math -funroll-loops

# 警告处理
WFLAGS         := -Wno-unused-parameter -Wno-unused-function

# Lua 头文件路径 (可以覆盖)
LUA_INCDIR     ?= /usr/include/lua5.4
LUA_INCDIR     ?= /usr/include/lua5.3
LUA_INCDIR     ?= /usr/include/lua5.2
LUA_INCDIR     ?= /usr/include/lua5.1
LUA_INCDIR     ?= $(shell pkg-config --cflags-only-I lua 2>/dev/null | sed 's/-I//')

# OpenSSL (可选)
OPENSSL_INCDIR ?=
OPENSSL_LIBDIR ?=
OPENSSL_LIBS   := -lssl -lcrypto

# 系统检测
UNAME_S        := $(shell uname -s)
UNAME_M        := $(shell uname -m)

# ============================================================
# 平台特定配置
# ============================================================

ifeq ($(UNAME_S),Darwin)
    PLATFORM      := macos
    SHLIB_EXT     := so
    SHLIB_FLAGS   := -bundle -undefined dynamic_lookup
    OS_LDFLAGS    :=
    LUA_LIB       := -llua
    # macOS 上使用 Homebrew 的 OpenSSL
    ifeq ($(shell which brew 2>/dev/null),)
        OPENSSL_INCDIR ?= /usr/local/opt/openssl/include
        OPENSSL_LIBDIR ?= /usr/local/opt/openssl/lib
    endif
else ifeq ($(UNAME_S),Linux)
    PLATFORM      := linux
    SHLIB_EXT     := so
    SHLIB_FLAGS   := -shared -fPIC
    OS_LDFLAGS    := -ldl -lpthread
    LUA_LIB       := -llua
else ifeq ($(findstring MINGW,$(UNAME_S)),MINGW)
    PLATFORM      := windows
    SHLIB_EXT     := dll
    SHLIB_FLAGS   := -shared
    OS_LDFLAGS    := -lws2_32
    LUA_LIB       := -llua54 -llua53 -llua52 -llua51
else
    PLATFORM      := unknown
    SHLIB_EXT     := so
    SHLIB_FLAGS   := -shared -fPIC
    OS_LDFLAGS    := -ldl -lpthread
    LUA_LIB       := -llua
endif

# ============================================================
# 包含路径
# ============================================================

INCLUDES       := -I$(INC_DIR)
INCLUDES       += -I$(LUA_INCDIR)
ifneq ($(OPENSSL_INCDIR),)
    INCLUDES     += -I$(OPENSSL_INCDIR)
endif

# ============================================================
# 源文件列表
# ============================================================

# 核心模块
CORE_SRC       := $(SRC_DIR)/xiyuan.c

# 网络模块
NET_SRC        := $(SRC_DIR)/xiyuan_socket.c

# JSON 模块
JSON_SRC       := $(SRC_DIR)/xiyuan_json.c

# 正则模块
REGEX_SRC      := $(SRC_DIR)/xiyuan_regex.c

# 文件系统模块
FS_SRC         := $(SRC_DIR)/xiyuan_fs.c

# TLS 模块
TLS_SRC        := $(SRC_DIR)/xiyuan_tls.c

# 所有模块
ALL_SRC        := $(CORE_SRC) $(NET_SRC) $(JSON_SRC) $(REGEX_SRC) $(FS_SRC) $(TLS_SRC)

# ============================================================
# 目标文件
# ============================================================

# 对象文件
CORE_OBJ        := $(OBJ_DIR)/xiyuan.o
NET_OBJ         := $(OBJ_DIR)/xiyuan_socket.o
JSON_OBJ        := $(OBJ_DIR)/xiyuan_json.o
REGEX_OBJ       := $(OBJ_DIR)/xiyuan_regex.o
FS_OBJ          := $(OBJ_DIR)/xiyuan_fs.o
TLS_OBJ         := $(OBJ_DIR)/xiyuan_tls.o

ALL_OBJ         := $(CORE_OBJ) $(NET_OBJ) $(JSON_OBJ) $(REGEX_OBJ) $(FS_OBJ) $(TLS_OBJ)

# 库文件
LIB_OUTPUT      := $(BIN_DIR)/libxiyuan.$(SHLIB_EXT)

# 测试程序
TEST_BIN        := $(BIN_DIR)/xiyuan_test

# ============================================================
# 依赖文件
# ============================================================

DEPS            := $(ALL_OBJ:.o=.d)

# ============================================================
# 构建规则
# ============================================================

.PHONY: all clean install uninstall test debug doc info modules

# 默认目标：构建所有模块
all: info modules

# 显示信息
info:
	@echo "========================================"
	@echo "  XiYuan Mailbox C/C++ Extensions"
	@echo "  Version: $(PROJECT_VER)"
	@echo "  Platform: $(PLATFORM)"
	@echo "  Lua Include: $(LUA_INCDIR)"
	@echo "========================================"
	@echo "  Modules:"
	@echo "    - xiyuan (core)"
	@echo "    - xiyuan_socket (networking)"
	@echo "    - xiyuan_json (json)"
	@echo "    - xiyuan_regex (regex)"
	@echo "    - xiyuan_fs (filesystem)"
	@echo "    - xiyuan_tls (tls/ssl)"
	@echo "========================================"

# 创建目录
$(OBJ_DIR) $(BIN_DIR) $(LIB_DIR):
	@mkdir -p $@

# 模块名称
modules: info
	@echo ""
	@echo "Building modules..."

# 构建核心模块
$(OBJ_DIR)/xiyuan.o: $(SRC_DIR)/xiyuan.c $(INC_DIR)/xiyuan.h | $(OBJ_DIR)
	@echo "  CC $<"
	@$(CC) $(CFLAGS) $(INCLUDES) $(WFLAGS) -c $< -o $@ -MD

# 构建网络模块
$(OBJ_DIR)/xiyuan_socket.o: $(SRC_DIR)/xiyuan_socket.c $(INC_DIR)/xiyuan_socket.h $(INC_DIR)/xiyuan.h | $(OBJ_DIR)
	@echo "  CC $<"
	@$(CC) $(CFLAGS) $(INCLUDES) $(WFLAGS) -c $< -o $@ -MD

# 构建 JSON 模块
$(OBJ_DIR)/xiyuan_json.o: $(SRC_DIR)/xiyuan_json.c $(INC_DIR)/xiyuan_json.h $(INC_DIR)/xiyuan.h | $(OBJ_DIR)
	@echo "  CC $<"
	@$(CC) $(CFLAGS) $(INCLUDES) $(WFLAGS) -c $< -o $@ -MD

# 构建正则模块
$(OBJ_DIR)/xiyuan_regex.o: $(SRC_DIR)/xiyuan_regex.c $(INC_DIR)/xiyuan_regex.h $(INC_DIR)/xiyuan.h | $(OBJ_DIR)
	@echo "  CC $<"
	@$(CC) $(CFLAGS) $(INCLUDES) $(WFLAGS) -c $< -o $@ -MD

# 构建文件系统模块
$(OBJ_DIR)/xiyuan_fs.o: $(SRC_DIR)/xiyuan_fs.c $(INC_DIR)/xiyuan_fs.h $(INC_DIR)/xiyuan.h | $(OBJ_DIR)
	@echo "  CC $<"
	@$(CC) $(CFLAGS) $(INCLUDES) $(WFLAGS) -c $< -o $@ -MD

# 构建 TLS 模块
$(OBJ_DIR)/xiyuan_tls.o: $(SRC_DIR)/xiyuan_tls.c $(INC_DIR)/xiyuan_tls.h $(INC_DIR)/xiyuan.h | $(OBJ_DIR)
	@echo "  CC $<"
	@$(CC) $(CFLAGS) $(INCLUDES) $(WFLAGS) $(OPENSSL_CFLAGS) -c $< -o $@ -MD

# 链接为共享库
$(LIB_OUTPUT): $(ALL_OBJ) | $(BIN_DIR)
	@echo "  LD $@"
	@$(CC) $(SHLIB_FLAGS) $(ALL_OBJ) $(OS_LDFLAGS) $(OPENSSL_LIBS) -o $@
	@echo ""
	@echo "  Built: $@"

# 链接单个模块
$(BIN_DIR)/libxiyuan_socket.$(SHLIB_EXT): $(CORE_OBJ) $(NET_OBJ) | $(BIN_DIR)
	@$(CC) $(SHLIB_FLAGS) $^ $(OS_LDFLAGS) -o $@

$(BIN_DIR)/libxiyuan_json.$(SHLIB_EXT): $(CORE_OBJ) $(JSON_OBJ) | $(BIN_DIR)
	@$(CC) $(SHLIB_FLAGS) $^ $(OS_LDFLAGS) -o $@

$(BIN_DIR)/libxiyuan_regex.$(SHLIB_EXT): $(CORE_OBJ) $(REGEX_OBJ) | $(BIN_DIR)
	@$(CC) $(SHLIB_FLAGS) $^ $(OS_LDFLAGS) -o $@

$(BIN_DIR)/libxiyuan_fs.$(SHLIB_EXT): $(CORE_OBJ) $(FS_OBJ) | $(BIN_DIR)
	@$(CC) $(SHLIB_FLAGS) $^ $(OS_LDFLAGS) -o $@

$(BIN_DIR)/libxiyuan_tls.$(SHLIB_EXT): $(CORE_OBJ) $(TLS_OBJ) | $(BIN_DIR)
	@$(CC) $(SHLIB_FLAGS) $^ $(OS_LDFLAGS) $(OPENSSL_LIBS) -o $@

# 清理
clean:
	@echo "Cleaning..."
	@rm -rf $(BUILD_DIR)
	@rm -rf $(LIB_DIR)
	@echo "  Done."

# 安装
install: $(LIB_OUTPUT)
	@echo "Installing..."
	@mkdir -p $(DESTDIR)$(PREFIX)/lib/xiyuan
	@mkdir -p $(DESTDIR)$(PREFIX)/include/xiyuan
	@mkdir -p $(DESTDIR)$(PREFIX)/share/xiyuan
	@cp $(LIB_OUTPUT) $(DESTDIR)$(PREFIX)/lib/xiyuan/
	@cp $(INC_DIR)/*.h $(DESTDIR)$(PREFIX)/include/xiyuan/
	@echo "  Installed to $(DESTDIR)$(PREFIX)"
	@echo "  Remember to add to LUA_CPATH: $(DESTDIR)$(PREFIX)/lib/?.$(SHLIB_EXT)"

# 卸载
uninstall:
	@echo "Uninstalling..."
	@rm -rf $(DESTDIR)$(PREFIX)/lib/xiyuan
	@rm -rf $(DESTDIR)$(PREFIX)/include/xiyuan
	@rm -rf $(DESTDIR)$(PREFIX)/share/xiyuan
	@echo "  Done."

# 测试
test: $(LIB_OUTPUT)
	@echo "Running tests..."
	@echo "  (Tests not yet implemented)"

# 调试构建
debug:
	@$(MAKE) all CFLAGS="$(DEBUG_CFLAGS)" CXXFLAGS="$(DEBUG_CXXFLAGS)"

# 文档
doc:
	@echo "Generating documentation..."
	@mkdir -p doc
	@echo "  (Documentation generation not yet implemented)"

# 包含依赖
-include $(DEPS)
