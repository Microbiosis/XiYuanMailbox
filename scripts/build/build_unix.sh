#!/bin/bash
#========================================
# 汐源邮箱 - 跨平台编译脚本
#========================================

set -e

echo "========================================"
echo "  汐源邮箱 - 编译动态库"
echo "========================================"
echo ""

# 检测操作系统
detect_os() {
    case "$(uname -s)" in
        Linux*)     echo "linux";;
        Darwin*)    echo "macos";;
        *)          echo "unknown";;
    esac
}

# 获取 Lua 版本
get_lua_version() {
    lua -v 2>&1 | grep -oE '[0-9]\.[0-9]+'
}

# 获取 Lua include 路径
get_lua_include() {
    lua -e "print((package.path:gsub('/[^/]+$', ''):gsub('/\\?', '')))" 2>/dev/null || \
    echo "/usr/include/lua5.5"
}

# 编译 LuaSocket
build_socket() {
    echo "[*] 编译 LuaSocket..."
    local src_dir="libs/socket_src"
    local out_dir="src/xiyuan/libs/socket"

    if [ ! -d "$src_dir" ]; then
        echo "    [!] 源码目录不存在: $src_dir"
        echo "    [!] 请先下载 LuaSocket 源码"
        return 1
    fi

    mkdir -p "$out_dir"

    # 编译 core
    gcc -O2 -fPIC -shared \
        -I"$(get_lua_include)" \
        -o "$out_dir/core.so" \
        "$src_dir/luasocket.c" \
        "$src_dir/auxiliar.c" \
        "$src_dir/buffer.c" \
        "$src_dir/except.c" \
        "$src_dir/inet.c" \
        "$src_dir/options.c" \
        "$src_dir/tcp.c" \
        "$src_dir/udp.c" \
        "$src_dir/timeout.c" \
        "$src_dir/io.c" \
        "$src_dir/select.c" \
        "$src_dir/mime.c"

    # 复制 Lua 文件
    cp "$src_dir/socket.lua" "$out_dir/"
    cp "$src_dir/url.lua" "$out_dir/"
    cp "$src_dir/http.lua" "$out_dir/"
    cp "$src_dir/ftp.lua" "$out_dir/"
    cp "$src_dir/smtp.lua" "$out_dir/"
    cp "$src_dir/ltn12.lua" "$out_dir/"

    echo "    [✓] LuaSocket 编译完成"
}

# 编译 LuaSec
build_ssl() {
    echo "[*] 编译 LuaSec..."
    local src_dir="libs/luasec_src"
    local out_file="src/xiyuan/libs/ssl.so"

    if [ ! -d "$src_dir" ]; then
        echo "    [!] 源码目录不存在: $src_dir"
        echo "    [!] 请先下载 LuaSec 源码"
        return 1
    fi

    gcc -O2 -fPIC -shared \
        -I"$(get_lua_include)" \
        -I/usr/include/openssl \
        -o "$out_file" \
        "$src_dir/options.c" \
        "$src_dir/x509.c" \
        "$src_dir/context.c" \
        "$src_dir/ssl.c" \
        "$src_dir/config.c" \
        "$src_dir/ec.c" \
        -lssl -lcrypto

    echo "    [✓] LuaSec 编译完成"
}

# 编译 LuaFileSystem
build_lfs() {
    echo "[*] 编译 LuaFileSystem..."
    local src_dir="libs/lfs_src"
    local out_file="src/xiyuan/libs/lfs.so"

    if [ ! -d "$src_dir" ]; then
        echo "    [!] 源码目录不存在: $src_dir"
        echo "    [!] 请使用纯 Lua 实现或下载 LuaFileSystem 源码"
        return 1
    fi

    gcc -O2 -fPIC -shared \
        -I"$(get_lua_include)" \
        -o "$out_file" \
        "$src_dir/lfs.c"

    echo "    [✓] LuaFileSystem 编译完成"
}

# 下载源码
download_sources() {
    echo "[*] 下载第三方库源码..."

    mkdir -p libs

    # LuaSocket
    if [ ! -d "libs/luasocket_src" ]; then
        echo "    [*] 下载 LuaSocket..."
        curl -sL https://lunarmodules.org/luasocket-3.1.0.tar.gz | tar xz -C libs
        mv libs/luasocket-* libs/luasocket_src
    fi

    # LuaSec
    if [ ! -d "libs/luasec_src" ]; then
        echo "    [*] 下载 LuaSec..."
        curl -sL https://lunarmodules.org/luasec-1.3.2.tar.gz | tar xz -C libs
        mv libs/luasec-* libs/luasec_src
    fi

    # LuaFileSystem
    if [ ! -d "libs/lfs_src" ]; then
        echo "    [*] 下载 LuaFileSystem..."
        curl -sL https://lunarmodules.org/luafilesystem-1.9.0.tar.gz | tar xz -C libs
        mv libs/luafilesystem-* libs/lfs_src
    fi

    echo "    [✓] 源码下载完成"
}

# 主函数
main() {
    local os=$(detect_os)

    echo "操作系统: $os"
    echo "Lua 版本: $(get_lua_version)"
    echo ""

    case "$1" in
        all)
            download_sources
            build_lfs
            build_socket
            build_ssl
            ;;
        socket)
            download_sources
            build_socket
            ;;
        ssl)
            download_sources
            build_ssl
            ;;
        lfs)
            download_sources
            build_lfs
            ;;
        download)
            download_sources
            ;;
        *)
            echo "用法: $0 {all|socket|ssl|lfs|download}"
            echo ""
            echo "  all       - 编译所有库"
            echo "  socket    - 只编译 LuaSocket"
            echo "  ssl       - 只编译 LuaSec"
            echo "  lfs       - 只编译 LuaFileSystem"
            echo "  download  - 只下载源码"
            exit 1
            ;;
    esac

    echo ""
    echo "========================================"
    echo "  编译完成！"
    echo "========================================"
}

main "$@"
