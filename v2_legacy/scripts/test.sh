#!/bin/bash
#[[
  test.sh - 汐源邮箱测试脚本

  运行汐源邮箱的单元测试和集成测试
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
TEST_DIR="$PROJECT_DIR/tests"

# 配置
LUA_CMD="${LUA_CMD:-lua}"
COVERAGE=false
VERBOSE=false
STOP_ON_ERROR=false

# 统计
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0
SKIPPED_TESTS=0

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

log_test() {
    echo -e "${BLUE}[TEST]${NC} $1"
}

log_pass() {
    echo -e "${GREEN}[PASS]${NC} $1"
}

log_fail() {
    echo -e "${RED}[FAIL]${NC} $1"
}

log_skip() {
    echo -e "${YELLOW}[SKIP]${NC} $1"
}

# 显示帮助
show_help() {
    cat << EOF
用法: $0 [选项]

选项:
    -h, --help          显示帮助
    -a, --all           运行所有测试（默认）
    -u, --unit          仅运行单元测试
    -i, --integration   仅运行集成测试
    -c, --coverage      生成覆盖率报告
    -v, --verbose       详细输出
    -s, --stop          遇到错误停止
    -f, --filter=PAT    按模式过滤测试
    -m, --module=NAME   仅测试指定模块

示例:
    $0                  # 运行所有测试
    $0 --unit          # 仅单元测试
    $0 --coverage      # 带覆盖率报告
    $0 --filter=crypto # 运行包含 crypto 的测试
EOF
}

# 测试运行器
run_test_file() {
    local test_file="$1"
    local module_name=$(basename "$test_file" .lua)

    log_test "运行: $module_name"

    TOTAL_TESTS=$((TOTAL_TESTS + 1))

    # 创建临时测试环境
    local tmp_env="/tmp/xiyuan_test_$$"
    mkdir -p "$tmp_env"

    # 运行测试
    if [ "$VERBOSE" == "true" ]; then
        if LUA_PATH="$PROJECT_DIR/src/?.lua;$PROJECT_DIR/src/?/init.lua;$TEST_DIR/?.lua;;" \
           LUA_CPATH="$PROJECT_DIR/ext/build/?.so;;" \
           $LUA_CMD "$test_file" 2>&1; then
            PASSED_TESTS=$((PASSED_TESTS + 1))
            log_pass "$module_name"
        else
            FAILED_TESTS=$((FAILED_TESTS + 1))
            log_fail "$module_name"
            if [ "$STOP_ON_ERROR" == "true" ]; then
                rm -rf "$tmp_env"
                exit 1
            fi
        fi
    else
        if LUA_PATH="$PROJECT_DIR/src/?.lua;$PROJECT_DIR/src/?/init.lua;$TEST_DIR/?.lua;;" \
           LUA_CPATH="$PROJECT_DIR/ext/build/?.so;;" \
           $LUA_CMD "$test_file" > /tmp/test_output_$$.log 2>&1; then
            PASSED_TESTS=$((PASSED_TESTS + 1))
            log_pass "$module_name"
        else
            FAILED_TESTS=$((FAILED_TESTS + 1))
            log_fail "$module_name (见 /tmp/test_output_$$.log)"
            if [ "$VERBOSE" == "true" ]; then
                cat /tmp/test_output_$$.log
            fi
            if [ "$STOP_ON_ERROR" == "true" ]; then
                rm -rf "$tmp_env"
                exit 1
            fi
        fi
    fi

    rm -rf "$tmp_env"
}

# 运行单元测试
run_unit_tests() {
    log_info "运行单元测试..."

    local unit_dir="$TEST_DIR/unit"

    if [ ! -d "$unit_dir" ]; then
        log_warn "单元测试目录不存在: $unit_dir"
        return
    fi

    # 查找所有测试文件
    for test_file in "$unit_dir"/**/*.lua; do
        if [ -f "$test_file" ]; then
            run_test_file "$test_file"
        fi
    done
}

# 运行集成测试
run_integration_tests() {
    log_info "运行集成测试..."

    local integration_dir="$TEST_DIR/integration"

    if [ ! -d "$integration_dir" ]; then
        log_warn "集成测试目录不存在: $integration_dir"
        return
    fi

    for test_file in "$integration_dir"/**/*.lua; do
        if [ -f "$test_file" ]; then
            run_test_file "$test_file"
        fi
    done
}

# 运行性能测试
run_benchmark_tests() {
    log_info "运行性能测试..."

    local benchmark_dir="$TEST_DIR/benchmark"

    if [ ! -d "$benchmark_dir" ]; then
        log_warn "性能测试目录不存在: $benchmark_dir"
        return
    fi

    for test_file in "$benchmark_dir"/**/*.lua; do
        if [ -f "$test_file" ]; then
            log_test "性能测试: $(basename "$test_file" .lua)"
            TOTAL_TESTS=$((TOTAL_TESTS + 1))

            LUA_PATH="$PROJECT_DIR/src/?.lua;$PROJECT_DIR/src/?/init.lua;$TEST_DIR/?.lua;;" \
            LUA_CPATH="$PROJECT_DIR/ext/build/?.so;;" \
            $LUA_CMD "$test_file"
        fi
    done
}

# 运行指定模块测试
run_module_test() {
    local module="$1"

    log_info "测试模块: $module"

    # 查找模块对应的测试文件
    local test_file="$TEST_DIR/unit/$(echo "$module" | tr '.' '/').lua"

    if [ -f "$test_file" ]; then
        run_test_file "$test_file"
    else
        log_warn "测试文件不存在: $test_file"
    fi
}

# 生成覆盖率报告
generate_coverage() {
    log_info "生成覆盖率报告..."

    # 检查 lua-coverage 工具
    if ! command -v luacov &> /dev/null; then
        log_warn "luacov 未安装，跳过覆盖率报告"
        return
    fi

    local config_file="$TEST_DIR/.luacov"
    if [ ! -f "$config_file" ]; then
        cat > "$config_file" << EOF
return {
    statsfile = "coverage.stats",
    reportfile = "coverage.report",
    include = { "$PROJECT_DIR/src/.*" },
    exclude = { "$PROJECT_DIR/src/test/.*" },
}
EOF
    fi

    LUA_PATH="$PROJECT_DIR/src/?.lua;$PROJECT_DIR/src/?/init.lua;;" \
    LUA_CPATH="$PROJECT_DIR/ext/build/?.so;;" \
    luacov "$config_file"

    log_info "覆盖率报告: coverage.report"
}

# 显示摘要
show_summary() {
    echo ""
    log_info "========================================="
    log_info "测试完成"
    log_info "========================================="
    log_info "总数: $TOTAL_TESTS"
    log_info "通过: $PASSED_TESTS"
    log_info "失败: $FAILED_TESTS"
    log_info "跳过: $SKIPPED_TESTS"
    echo ""

    if [ $FAILED_TESTS -gt 0 ]; then
        log_error "有 $FAILED_TESTS 个测试失败"
        return 1
    else
        log_pass "所有测试通过!"
        return 0
    fi
}

# 主函数
main() {
    TEST_TYPE="all"
    MODULE=""
    FILTER=""

    # 解析参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -a|--all)
                TEST_TYPE="all"
                shift
                ;;
            -u|--unit)
                TEST_TYPE="unit"
                shift
                ;;
            -i|--integration)
                TEST_TYPE="integration"
                shift
                ;;
            -b|--benchmark)
                TEST_TYPE="benchmark"
                shift
                ;;
            -c|--coverage)
                COVERAGE=true
                shift
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -s|--stop)
                STOP_ON_ERROR=true
                shift
                ;;
            -f|--filter)
                FILTER="${2#*=}"
                shift 2
                ;;
            -m|--module)
                MODULE="${2#*=}"
                shift 2
                ;;
            *)
                log_error "未知选项: $1"
                show_help
                exit 1
                ;;
        esac
    done

    # 检查测试目录
    if [ ! -d "$TEST_DIR" ]; then
        log_error "测试目录不存在: $TEST_DIR"
        exit 1
    fi

    # 检查 Lua
    if ! command -v $LUA_CMD &> /dev/null; then
        log_error "Lua 未安装或不可用: $LUA_CMD"
        exit 1
    fi

    # 运行测试
    case "$TEST_TYPE" in
        all)
            run_unit_tests
            run_integration_tests
            run_benchmark_tests
            ;;
        unit)
            run_unit_tests
            ;;
        integration)
            run_integration_tests
            ;;
        benchmark)
            run_benchmark_tests
            ;;
    esac

    # 覆盖率报告
    if [ "$COVERAGE" == "true" ]; then
        generate_coverage
    fi

    show_summary
}

main "$@"
