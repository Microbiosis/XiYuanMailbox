#!/bin/bash
#[[
  setup.sh - 汐源邮箱安装脚本

  安装汐源邮箱的依赖项和配置
]]

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# 目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# 配置
LUA_VERSION="5.5"
MIN_LUA_VERSION="5.4"
LUAJIT_VERSION="2.1"

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# 显示帮助
show_help() {
    cat << EOF
用法: $0 [选项]

选项:
    -h, --help          显示帮助
    -i, --install      安装依赖（默认）
    -u, --uninstall    卸载
    -c, --config       仅配置
    -d, --dev          开发模式安装
    -f, --force        强制安装
    --skip-deps        跳过依赖检查
    --skip-ext         跳过扩展编译
    --lua=PATH         指定 Lua 路径
    --prefix=PATH      安装前缀

示例:
    $0                  # 安装所有依赖
    $0 --dev           # 开发模式安装
    $0 --skip-ext      # 跳过 C 扩展
EOF
}

# 检测操作系统
detect_os() {
    OS="$(uname -s)"
    case "$OS" in
        Linux*)
            if [ -f /etc/debian_version ]; then
                PKG_MANAGER="apt-get"
            elif [ -f /etc/redhat-release ]; then
                PKG_MANAGER="yum"
            elif [ -f /etc/arch-release ]; then
                PKG_MANAGER="pacman"
            else
                PKG_MANAGER="unknown"
            fi
            ;;
        Darwin*)
            PKG_MANAGER="brew"
            ;;
        MINGW*|CYGWIN*|MSYS*)
            PKG_MANAGER="choco"
            ;;
        *)
            PKG_MANAGER="unknown"
            ;;
    esac
}

# 检测 Lua
detect_lua() {
    log_info "检测 Lua 环境..."

    # 检查 lua 命令
    if command -v lua &> /dev/null; then
        LUA_CMD="lua"
        LUA_VERSION_DETECTED=$(lua -e "print(_VERSION)" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+')
        log_info "发现 Lua: $(which lua) ($LUA_VERSION_DETECTED)"
    elif command -v luajit &> /dev/null; then
        LUA_CMD="luajit"
        LUA_VERSION_DETECTED=$(luajit -e "print(jit.version)" 2>/dev/null)
        log_info "发现 LuaJIT: $(which luajit) ($LUA_VERSION_DETECTED)"
    else
        log_warn "未发现 Lua，将尝试安装..."
        LUA_CMD=""
    fi
}

# 安装系统依赖 (Debian/Ubuntu)
install_deps_apt() {
    log_info "安装系统依赖..."

    sudo apt-get update

    sudo apt-get install -y \
        lua5.4 \
        liblua5.4-dev \
        lua5.4-dev \
        libssl-dev \
        build-essential \
        git \
        curl \
        unzip \
        pkg-config
}

# 安装系统依赖 (macOS)
install_deps_macos() {
    log_info "安装系统依赖 (macOS)..."

    if command -v brew &> /dev/null; then
        brew install \
            lua@5.4 \
            openssl@3 \
            pkg-config
    else
        log_error "Homebrew 未安装，请先安装: https://brew.sh"
        exit 1
    fi
}

# 安装 LuaRocks
install_luarocks() {
    log_info "安装 LuaRocks..."

    if command -v luarocks &> /dev/null; then
        log_info "LuaRocks 已安装: $(which luarocks)"
        return
    fi

    local temp_dir="/tmp/luarocks_install_$$"
    mkdir -p "$temp_dir"

    cd "$temp_dir"
    curl -R -O https://luarocks.github.io/luarocks/releases/luarocks-3.9.2.tar.gz
    tar zxf luarocks-3.9.2.tar.gz
    cd luarocks-3.9.2

    ./configure --with-lua=/usr/local --with-lua-include=/usr/local/include/lua5.4
    make
    sudo make install

    cd "$SCRIPT_DIR"
    rm -rf "$temp_dir"

    log_info "LuaRocks 安装完成"
}

# 安装 Lua 依赖
install_lua_deps() {
    log_info "安装 Lua 依赖..."

    local deps=(
        "luasocket"
        "luafilesystem"
        "luasec"
        "lua-cjson"
        "luv"
    )

    for dep in "${deps[@]}"; do
        log_info "安装 $dep..."

        if command -v luarocks &> /dev/null; then
            luarocks install "$dep" 2>/dev/null || log_warn "$dep 安装失败，跳过"
        else
            log_warn "LuaRocks 未安装，跳过 $dep"
        fi
    done
}

# 创建目录结构
create_dirs() {
    log_info "创建目录结构..."

    local dirs=(
        "$HOME/.xiyuan"
        "$HOME/.xiyuan/cache"
        "$HOME/.xiyuan/logs"
        "$HOME/.xiyuan/data"
        "$HOME/.xiyuan/search_index"
        "$HOME/.xiyuan/tmp"
    )

    for dir in "${dirs[@]}"; do
        if [ ! -d "$dir" ]; then
            mkdir -p "$dir"
            log_info "创建: $dir"
        fi
    done
}

# 创建配置
create_config() {
    log_info "创建配置文件..."

    local config_dir="$HOME/.xiyuan"
    local config_file="$config_dir/config.toml"

    if [ ! -f "$config_file" ]; then
        if [ -f "$PROJECT_DIR/config/xiyuan.toml" ]; then
            cp "$PROJECT_DIR/config/xiyuan.toml" "$config_file"
            log_info "复制配置文件: $config_file"
        else
            log_warn "配置文件模板不存在"
        fi
    fi

    local account_file="$config_dir/account.toml"
    if [ ! -f "$account_file" ]; then
        if [ -f "$PROJECT_DIR/config/account.example.toml" ]; then
            cp "$PROJECT_DIR/config/account.example.toml" "$account_file"
            log_info "创建账户配置: $account_file"
            log_warn "请编辑 $account_file 填入您的账户信息"
        fi
    fi
}

# 编译 C 扩展
build_extensions() {
    log_info "编译 C 扩展..."

    if [ -f "$SCRIPT_DIR/build_ext.sh" ]; then
        chmod +x "$SCRIPT_DIR/build_ext.sh"
        "$SCRIPT_DIR/build_ext.sh" || log_warn "C 扩展编译失败，部分功能可能不可用"
    else
        log_warn "编译脚本不存在，跳过 C 扩展"
    fi
}

# 开发模式安装
install_dev() {
    log_info "开发模式安装..."

    install_deps
    create_dirs
    create_config
    build_extensions

    log_info "创建符号链接..."
    if [ ! -L "$HOME/bin/xiyuan" ]; then
        mkdir -p "$HOME/bin"
        ln -sf "$PROJECT_DIR/src/init.lua" "$HOME/bin/xiyuan"
        log_info "创建命令: ~/.bin/xiyuan"
    fi

    log_info "开发模式安装完成!"
}

# 卸载
uninstall() {
    log_warn "开始卸载..."

    # 停止服务
    if pgrep -f "xiyuan" > /dev/null; then
        log_info "停止汐源邮箱服务..."
        pkill -f "xiyuan" || true
    fi

    # 询问确认
    read -p "是否删除配置文件? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf "$HOME/.xiyuan"
        log_info "删除配置目录"
    fi

    log_info "卸载完成"
}

# 主函数
main() {
    INSTALL=true
    DEV_MODE=false
    CONFIG_ONLY=false
    SKIP_DEPS=false
    SKIP_EXT=false
    FORCE=false

    # 解析参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -i|--install)
                INSTALL=true
                shift
                ;;
            -u|--uninstall)
                uninstall
                exit 0
                ;;
            -c|--config)
                CONFIG_ONLY=true
                shift
                ;;
            -d|--dev)
                DEV_MODE=true
                shift
                ;;
            -f|--force)
                FORCE=true
                shift
                ;;
            --skip-deps)
                SKIP_DEPS=true
                shift
                ;;
            --skip-ext)
                SKIP_EXT=true
                shift
                ;;
            --lua=*)
                LUA_PATH="${1#*=}"
                shift
                ;;
            --prefix=*)
                PREFIX="${1#*=}"
                shift
                ;;
            *)
                log_error "未知选项: $1"
                show_help
                exit 1
                ;;
        esac
    done

    # 检测环境
    detect_os
    detect_lua

    # 配置模式
    if [ "$CONFIG_ONLY" == "true" ]; then
        create_dirs
        create_config
        log_info "配置完成"
        exit 0
    fi

    # 安装依赖
    if [ "$SKIP_DEPS" == "false" ]; then
        case "$PKG_MANAGER" in
            apt-get)
                install_deps_apt
                ;;
            brew)
                install_deps_macos
                ;;
            *)
                log_warn "不支持的包管理器: $PKG_MANAGER"
                log_info "请手动安装以下依赖:"
                log_info "  - Lua 5.4+"
                log_info "  - OpenSSL 开发库"
                log_info "  - GCC/Clang 编译器"
                ;;
        esac

        install_luarocks
        install_lua_deps
    fi

    # 编译扩展
    if [ "$SKIP_EXT" == "false" ]; then
        build_extensions
    fi

    # 开发模式
    if [ "$DEV_MODE" == "true" ]; then
        install_dev
    else
        create_dirs
        create_config
    fi

    log_info "========================================="
    log_info "汐源邮箱安装完成!"
    log_info "========================================="
    log_info ""
    log_info "下一步:"
    log_info "  1. 编辑 ~/.xiyuan/account.toml 填入账户信息"
    log_info "  2. 运行 lua src/init.lua 启动汐源邮箱"
    log_info ""
}

main "$@"
