#!/bin/bash
# create_plugin.sh — 创建新的汐源邮箱 MoonBit 插件项目
#
# 用法: bash sdk/create_plugin.sh <插件名> <插件ID>
# 示例: bash sdk/create_plugin.sh mail-stats com.example.mail-stats
#
# 前置条件: MoonBit 工具链 + wasm-tools 已安装

set -e

SDK_DIR="$(cd "$(dirname "$0")" && pwd)"
NAME="${1:?用法: $0 <插件名> <插件ID>}"
ID="${2:?请提供插件 ID，如 com.example.mail-stats}"

# 校验插件名（MoonBit 只允许字母数字下划线）
if ! echo "$NAME" | grep -qE '^[a-zA-Z_][a-zA-Z0-9_]*$'; then
  echo "错误: 插件名只能包含字母、数字、下划线，且不能以数字开头"
  echo "  正确: mail_stats, my_plugin"
  echo "  错误: mail-stats, 123plugin"
  exit 1
fi

PLUGIN_DIR="plugins/$NAME"

if [ -d "$PLUGIN_DIR" ]; then
  echo "错误: $PLUGIN_DIR 已存在"
  exit 1
fi

echo "=== 创建插件项目: $NAME ($ID) ==="

# 1. 复制 SDK 源码
mkdir -p "$PLUGIN_DIR"
cp "$SDK_DIR/host.mbt" "$PLUGIN_DIR/"
cp "$SDK_DIR/protocol.mbt" "$PLUGIN_DIR/"
cp "$SDK_DIR/sdk.mbt" "$PLUGIN_DIR/"
cp "$SDK_DIR/build_plugin.sh" "$PLUGIN_DIR/"

# 2. 从模板生成项目文件（替换占位符）
sed "s/__PLUGIN_NAME__/$NAME/g" "$SDK_DIR/template/moon.mod" > "$PLUGIN_DIR/moon.mod"
sed "s/__PLUGIN_NAME__/$NAME/g" "$SDK_DIR/template/moon.pkg.json" > "$PLUGIN_DIR/moon.pkg.json"
sed "s/__PLUGIN_ID__/$ID/g; s/__PLUGIN_NAME__/$NAME/g" "$SDK_DIR/template/plugin.toml" > "$PLUGIN_DIR/plugin.toml"
cp "$SDK_DIR/template/main.mbt" "$PLUGIN_DIR/main.mbt"

# 3. 生成 .gitignore
cat > "$PLUGIN_DIR/.gitignore" << 'EOF'
_build/
EOF

echo ""
echo "=== 创建完成 ==="
echo ""
echo "项目目录: $PLUGIN_DIR/"
echo ""
echo "文件说明:"
echo "  main.mbt       ← 编辑此文件实现插件逻辑"
echo "  plugin.toml    ← 插件元数据（权限、描述等）"
echo "  host.mbt       ← SDK: 宿主函数声明（不要修改）"
echo "  protocol.mbt   ← SDK: 内存协议（不要修改）"
echo "  sdk.mbt        ← SDK: 开发者 API（不要修改）"
echo ""
echo "下一步:"
echo "  1. 编辑 $PLUGIN_DIR/main.mbt"
echo "  2. 运行 bash $PLUGIN_DIR/build_plugin.sh"
echo "  3. 将 _build/ 中的 plugin.wasm + plugin.toml 复制到 plugins/ 目录安装"
