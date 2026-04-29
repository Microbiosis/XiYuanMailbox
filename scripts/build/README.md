# 汐源邮箱 - 跨平台编译指南

## 概述

项目使用跨平台架构设计：
- **Lua 源码**：完全跨平台，直接可用
- **C 源码**：需要针对平台编译

## 编译脚本

```
scripts/build/
├── build.lua       # 统一编译入口（Lua）
├── build_unix.sh  # Unix/Linux/macOS 编译
└── build_windows.bat # Windows 编译
```

## 快速开始

### Linux/macOS

```bash
# 编译所有库
lua scripts/build/build.lua all

# 或直接用 shell
bash scripts/build/build_unix.sh all
```

### Windows

```batch
scripts\build\build_windows.bat
```

## 编译命令

| 命令 | 说明 |
|------|------|
| `all` | 编译所有库 |
| `socket` | 只编译 LuaSocket |
| `ssl` | 只编译 LuaSec |
| `lfs` | 只编译 LuaFileSystem |
| `download` | 只下载源码 |
| `clean` | 清理编译产物 |

## 依赖

### Linux/macOS

- GCC/Clang 编译器
- Lua 5.5 开发库
- OpenSSL 开发库

安装依赖：

```bash
# Ubuntu/Debian
sudo apt install build-essential lua5.5 liblua5.5-dev libssl-dev

# macOS
brew install lua openssl
```

### Windows

- Visual Studio Build Tools
- Lua 5.5
- OpenSSL SDK

## 编译产物

| 文件 | 平台 | 说明 |
|------|------|------|
| `lfs.so` | Linux | LuaFileSystem |
| `lfs.dll` | Windows | LuaFileSystem |
| `socket/core.so` | Linux | LuaSocket 核心 |
| `socket/core.dll` | Windows | LuaSocket 核心 |
| `ssl.so` | Linux | LuaSec |
| `ssl.dll` | Windows | LuaSec |

## 纯 Lua 回退

如果编译失败，项目提供纯 Lua 回退：

| 库 | 回退状态 |
|------|----------|
| LuaFileSystem | ✓ 可用 |
| MIME | ✓ 可用 |
| LuaSocket | ❌ 需要编译 |
| LuaSec | ❌ 需要编译 |

运行时会自动检测并使用可用的实现。

## 常见问题

### Q: 编译失败，提示找不到 lua.h

```bash
# Ubuntu/Debian
sudo apt install liblua5.5-dev

# macOS
brew install lua
```

### Q: 编译失败，提示找不到 ssl.h

```bash
# Ubuntu/Debian
sudo apt install libssl-dev

# macOS
brew install openssl
```

### Q: Windows 上编译失败

1. 确认已安装 Visual Studio Build Tools
2. 确认已安装 Lua 5.5
3. 以管理员身份运行命令提示符
