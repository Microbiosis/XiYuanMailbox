#!/bin/bash
# build_plugin.sh — 构建汐源邮箱 MoonBit 插件
#
# 用法: bash build_plugin.sh
# 在插件项目目录下运行。
#
# 产物:
#   _build/plugin.wasm   — 已补导出 memory，可直接安装
#   plugin.toml          — 插件清单（需手动编辑权限等）
#
# 前置条件:
#   - MoonBit 工具链 (moon) 已安装
#   - wasm-tools 已安装 (cargo install wasm-tools)

set -e

MOON="${MOON_HOME:-$HOME/.moon}/bin/moon"

if ! command -v "$MOON" &>/dev/null; then
  echo "错误: moon 未找到。安装: https://www.moonbitlang.com/download"
  exit 1
fi

if ! command -v wasm-tools &>/dev/null; then
  echo "错误: wasm-tools 未找到。安装: cargo install wasm-tools"
  exit 1
fi

# 读取包名
PKG_NAME=$(python3 -c "import json; print(json.load(open('moon.pkg.json'))['name'])" 2>/dev/null || basename "$(pwd)")

echo "=== 1. moon build --target wasm ==="
"$MOON" build --target wasm

WASM_FILE="_build/wasm/debug/build/${PKG_NAME}.wasm"
if [ ! -f "$WASM_FILE" ]; then
  echo "错误: 编译产物不存在: $WASM_FILE"
  exit 1
fi
echo "   原始: $WASM_FILE ($(wc -c < "$WASM_FILE") bytes)"

echo ""
echo "=== 2. 补导出 memory ==="
WAT_FILE="_build/patched.wat"
wasm-tools print "$WASM_FILE" > "$WAT_FILE"
sed -i '/export "plugin_main"/a\  (export "memory" (memory $moonbit.memory))' "$WAT_FILE"
wasm-tools parse "$WAT_FILE" -o "_build/plugin.wasm"
rm -f "$WAT_FILE"
echo "   产物: _build/plugin.wasm ($(wc -c < "_build/plugin.wasm") bytes)"

echo ""
echo "=== 3. 验证导出 ==="
wasm-tools dump "_build/plugin.wasm" 2>&1 | grep "export Export"

echo ""
echo "=== 构建完成 ==="
echo ""
echo "安装方法:"
echo "  将以下文件复制到汐源邮箱的 plugins/<插件名>/ 目录:"
echo "    _build/plugin.wasm  →  plugin.wasm"
echo "    plugin.toml         →  plugin.toml"
