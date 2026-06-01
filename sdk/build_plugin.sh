#!/bin/bash
# build_plugin.sh — 汐源邮箱 MoonBit 插件构建脚本
#
# 用法: bash build_plugin.sh [项目目录]
# 产物: <项目目录>/_build/wasm/debug/build/<包名>.wasm（已补导出 memory）
#
# 前置条件:
#   - MoonBit 工具链 (moon) 已安装
#   - wasm-tools 已安装 (cargo install wasm-tools)

set -e

PROJECT_DIR="${1:-.}"
MOON="${MOON_HOME:-$HOME/.moon}/bin/moon"

if ! command -v "$MOON" &>/dev/null; then
  echo "错误: moon 未找到。请安装 MoonBit 工具链。"
  exit 1
fi

if ! command -v wasm-tools &>/dev/null; then
  echo "错误: wasm-tools 未找到。运行: cargo install wasm-tools"
  exit 1
fi

echo "=== 1. 编译 MoonBit 插件 (target: wasm) ==="
cd "$PROJECT_DIR"
"$MOON" build --target wasm

# 查找编译产物
WASM_FILE=$(find _build -name "*.wasm" -path "*/wasm/debug/*" | head -1)
if [ -z "$WASM_FILE" ]; then
  echo "错误: 未找到 .wasm 产物"
  exit 1
fi
echo "原始: $WASM_FILE ($(wc -c < "$WASM_FILE") bytes)"

echo ""
echo "=== 2. 补导出 memory（宿主需要读写插件线性内存）==="
WAT_FILE="_build/patched.wat"
wasm-tools print "$WASM_FILE" > "$WAT_FILE"

# 在 plugin_main export 后插入 memory export
sed -i '/export "plugin_main"/a\  (export "memory" (memory $moonbit.memory))' "$WAT_FILE"

wasm-tools parse "$WAT_FILE" -o "$WASM_FILE"
rm -f "$WAT_FILE"
echo "修补: $WASM_FILE ($(wc -c < "$WASM_FILE") bytes)"

echo ""
echo "=== 构建完成 ==="
echo "产物: $WASM_FILE"
echo ""
echo "导出:"
wasm-tools dump "$WASM_FILE" 2>&1 | grep "export Export"
