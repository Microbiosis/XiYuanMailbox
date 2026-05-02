# XiYuan Mailbox Windows 开发环境配置指南

**版本**: v3.3.0 "Tide"
**最后更新**: 2026-05-02
**适用系统**: Windows 10 / Windows 11

---

## 目录

1. [概述](#1-概述)
2. [开发工具安装](#2-开发工具安装)
3. [Lua 环境配置](#3-lua-环境配置)
4. [IDE 配置](#4-ide-配置)
5. [项目配置](#5-项目配置)
6. [测试环境](#6-测试环境)
7. [调试](#7-调试)

---

## 1. 概述

本指南帮助开发者在 Windows 环境中配置 XiYuan Mailbox 开发环境。

### 1.1 项目入口

| 文件 | 说明 |
|------|------|
| `src\xiyan.lua` | 主入口文件 |
| `src\xiyan\init.lua` | 应用主模块 |
| `tests\run.lua` | 测试入口 |

### 1.2 支持的 Windows 版本

- Windows 10 (1809+)
- Windows 11
- Windows Server 2019+

### 1.3 所需工具

| 工具 | 用途 | 必需 |
|------|------|------|
| Lua 5.5.0 | 运行时 | 是 |
| Git | 版本控制 | 是 |
| 文本编辑器/IDE | 代码编辑 | 是 |

---

## 2. 开发工具安装

### 2.1 安装 Git

#### 方式一：下载安装包

https://git-scm.com/download/win

#### 方式二：使用 Chocolatey

```powershell
choco install git -y
```

#### 方式三：使用 Scoop

```powershell
scoop install git
```

---

## 3. Lua 环境配置

### 3.1 下载 Lua

https://sourceforge.net/projects/luabinaries/files/

下载 `lua-5.5.0_Win64_bin.zip` (64位) 或 `lua-5.5.0_Win32_bin.zip` (32位)

### 3.2 安装 Lua

```batch
# 1. 创建目录
mkdir C:\Lua

# 2. 解压 ZIP 文件内容到 C:\Lua

# 3. 添加到 PATH（需要管理员权限的命令行）
setx PATH "%PATH%;C:\Lua" /M

# 4. 重新打开命令行窗口

# 5. 验证
lua -v
```

### 3.3 验证安装

```batch
C:\> lua -v
Lua 5.5.0  Copyright (C) 1994-2024 Lua.org, PUC-Rio
```

---

## 4. IDE 配置

### 4.1 VS Code（推荐）

#### 安装扩展

1. **Lua** by sumneko
2. **EditorConfig** by EditorConfig

#### 配置 `settings.json`

```json
{
    "lua.workspace.library": [
        "C:/XiYuanMailbox/src"
    ],
    "files.encoding": "utf8",
    "editor.tabSize": 4
}
```

### 4.2 项目启动配置

创建 `.vscode/launch.json`：

```json
{
    "version": "0.2.0",
    "configurations": [
        {
            "type": "lua",
            "request": "launch",
            "name": "Debug XiYuan TUI",
            "program": "${workspaceFolder}/src/xiyan.lua",
            "args": ["--tui"],
            "cwd": "${workspaceFolder}",
            "env": {
                "LUA_PATH": "${workspaceFolder}/src/?.lua;${workspaceFolder}/src/?/init.lua;;"
            }
        },
        {
            "type": "lua",
            "request": "launch",
            "name": "Debug Tests",
            "program": "${workspaceFolder}/tests/run.lua",
            "cwd": "${workspaceFolder}",
            "env": {
                "LUA_PATH": "${workspaceFolder}/src/?.lua;${workspaceFolder}/src/?/init.lua;;"
            }
        }
    ]
}
```

---

## 5. 项目配置

### 5.1 克隆项目

```batch
git clone https://github.com/xiyuan-mailbox/xiyuan-mailbox.git
cd xiYuanMailbox
```

### 5.2 启动脚本

项目已提供以下脚本：

| 脚本 | 说明 |
|------|------|
| `run.bat` | Windows 启动脚本 |
| `run.ps1` | PowerShell 启动脚本 |
| `test.bat` | 测试脚本 |

### 5.3 手动运行

```batch
# 设置 Lua 路径
set LUA_PATH=src\?.lua;src\?\init.lua;

# 运行主程序
lua src\xiyan.lua --tui

# 运行测试
lua tests\run.lua
```

---

## 6. 测试环境

### 6.1 运行测试

```batch
# 使用脚本
test.bat

# 或手动运行
set LUA_PATH=src\?.lua;src\?\init.lua;
lua tests\run.lua
```

### 6.2 项目统计

| 指标 | 数值 |
|------|------|
| 源码文件 | 127 |
| 代码行数 | 69,734 |
| 测试用例 | 1469 |
| 测试文件 | 30 |

---

## 7. 调试

### 7.1 命令行调试

```lua
-- 在代码中添加调试输出
print("DEBUG: variable = " .. tostring(variable))
```

### 7.2 使用日志

```lua
local Log = require("xiyan.core.XiYuanLog")
Log:debug("Debug message")
```

### 7.3 常见调试命令

```batch
# 检查 Lua 路径
lua -e "print(package.path)"

# 检查模块加载
lua -e "package.path='src/?.lua;src/?/init.lua;'..package.path; require('xiyan')"

# 详细模式
lua src\xiyan.lua --help
```

---

## 8. 常见问题

### Q1: `lua.exe` 无法找到

**解决**：确保 Lua 安装并添加到 PATH

```powershell
where.exe lua
```

### Q2: 模块加载失败

**原因**：LUA_PATH 未正确设置

**解决**：
```batch
set LUA_PATH=src\?.lua;src\?\init.lua;
```

### Q3: 中文乱码

**解决**：
```batch
chcp 65001
```

---

*此文档由 XiYuan Mailbox 团队维护*
