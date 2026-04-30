#!/bin/bash
#[[
  build_ext.sh - 编译 C/C++ 扩展

  编译汐源邮箱的 C/C++ 扩展模块
]]

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
EXT_DIR="$PROJECT_DIR/ext"
BUILD_DIR="$EXT_DIR/build"
SRC_DIR="$EXT_DIR/src"
INCLUDE_DIR="$EXT_DIR/include"

# 编译选项
CFLAGS="-O2 -Wall -fPIC -I$INCLUDE_DIR"
LDFLAGS="-shared"

# 平台特定选项
OS="$(uname -s)"
if [ "$OS" == "Darwin" ]; then
    LDFLAGS="$LDFLAGS -undefined dynamic_lookup"
    EXTENSION=".so"
elif [ "$OS" == "Linux" ]; then
    EXTENSION=".so"
else
    EXTENSION=".dll"
fi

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

# 显示帮助
show_help() {
    cat << EOF
用法: $0 [选项]

选项:
    -h, --help      显示帮助
    -c, --clean     清理编译文件
    -d, --debug     调试模式编译
    -t, --test      仅编译测试模块
    -a, --all       编译所有模块
    -v, --verbose   详细输出

示例:
    $0              编译所有模块
    $0 --debug      调试模式编译
    $0 --clean      清理编译文件
EOF
}

# 清理
clean() {
    log_info "清理编译文件..."
    rm -rf "$BUILD_DIR"
    find "$SRC_DIR" -name "*.o" -delete
    log_info "清理完成"
}

# 编译单个文件
compile_file() {
    local src="$1"
    local output="$2"

    mkdir -p "$(dirname "$output")"

    log_info "编译: $src -> $output"

    if [ "$VERBOSE" == "true" ]; then
        gcc $CFLAGS -c "$src" -o "$output"
    else
        gcc $CFLAGS -c "$src" -o "$output" 2>/dev/null
    fi

    if [ $? -ne 0 ]; then
        log_error "编译失败: $src"
        return 1
    fi
}

# 链接模块
link_module() {
    local name="$1"
    shift
    local objects=("$@")

    local output="$BUILD_DIR/$name$EXTENSION"

    log_info "链接: $name -> $output"

    mkdir -p "$BUILD_DIR"
    gcc $LDFLAGS "${objects[@]}" -o "$output"

    if [ $? -ne 0 ]; then
        log_error "链接失败: $name"
        return 1
    fi
}

# 编译 zlib 模块
build_zlib() {
    log_info "编译 zlib 模块..."

    local obj="$BUILD_DIR/zlib.o"
    compile_file "$SRC_DIR/zlib.c" "$obj" || return 1

    link_module "zlib" "$obj"
}

# 编译 crypto 模块
build_crypto() {
    log_info "编译 crypto 模块..."

    local obj="$BUILD_DIR/crypto.o"
    compile_file "$SRC_DIR/crypto.c" "$obj" || return 1

    link_module "crypto" "$obj"
}

# 编译 thread 模块
build_thread() {
    log_info "编译 thread 模块..."

    local obj="$BUILD_DIR/thread.o"
    compile_file "$SRC_DIR/thread.c" "$obj" || return 1

    link_module "thread" "$obj"
}

# 编译所有模块
build_all() {
    log_info "开始编译..."

    mkdir -p "$BUILD_DIR"

    # 编译各模块
    build_zlib
    build_crypto
    build_thread

    log_info "编译完成!"
    log_info "输出目录: $BUILD_DIR"
}

# 主函数
main() {
    CLEAN=false
    DEBUG=false
    TEST=false
    VERBOSE=false
    BUILD_TARGET="all"

    # 解析参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -c|--clean)
                CLEAN=true
                shift
                ;;
            -d|--debug)
                DEBUG=true
                CFLAGS="-g -Wall -fPIC -I$INCLUDE_DIR"
                shift
                ;;
            -t|--test)
                TEST=true
                shift
                ;;
            -a|--all)
                BUILD_TARGET="all"
                shift
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            *)
                log_error "未知选项: $1"
                show_help
                exit 1
                ;;
        esac
    done

    # 清理模式
    if [ "$CLEAN" == "true" ]; then
        clean
        exit 0
    fi

    # 检查源文件
    if [ ! -d "$SRC_DIR" ]; then
        log_error "源文件目录不存在: $SRC_DIR"
        exit 1
    fi

    # 编译
    case $BUILD_TARGET in
        all)
            build_all
            ;;
        zlib)
            build_zlib
            ;;
        crypto)
            build_crypto
            ;;
        thread)
            build_thread
            ;;
    esac
}

main "$@"
