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

### 1.1 支持的 Windows 版本

- Windows 10 (1809+)
- Windows 11
- Windows Server 2019+
- Windows Server 2022

### 1.2 所需工具

| 工具 | 用途 | 必需 |
|------|------|------|
| Lua 5.5.0 | 运行时 | 是 |
| Git | 版本控制 | 是 |
| 文本编辑器/IDE | 代码编辑 | 是 |
| PowerShell 5.1+ | 系统交互 | 是 |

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

### 2.2 安装 PowerShell 7（推荐）

Windows 10/11 自带 PowerShell 5.1，但推荐安装 PowerShell 7：

```powershell
# 使用 Chocolatey
choco install powershell-core -y

# 或使用 winget
winget install Microsoft.PowerShell
```

---

## 3. Lua 环境配置

### 3.1 LuaForWindows（推荐新手）

下载 LuaForWindows MSI 安装包：
https://github.com/rjpcomputing/luaforwindows/releases

自动安装 Lua 5.1 + 常用库

### 3.2 独立安装 Lua 5.5

#### 下载预编译二进制

1. 访问 https://sourceforge.net/projects/luabinaries/files/
2. 下载 `lua-5.5.0_Win64_bin.zip`
3. 解压到 `C:\Lua`

#### 配置环境变量

```powershell
# 添加到系统 PATH（管理员权限）
[Environment]::SetEnvironmentVariable(
    "Path",
    [Environment]::GetEnvironmentVariable("Path", "Machine") + ";C:\Lua",
    "Machine"
)
```

#### 验证安装

```powershell
lua -v
# Lua 5.5.0  Copyright (C) 1994-2024 Lua.org, PUC-Rio
```

### 3.3 Lua 库路径配置

Lua 默认不会搜索当前目录下的模块，需要配置：

```powershell
# 临时设置（当前会话）
$env:LUA_PATH = "C:\XiYuanMailbox\src\?.lua;C:\XiYuanMailbox\src\?\init.lua;;"

# 永久设置
[Environment]::SetEnvironmentVariable(
    "LUA_PATH",
    "C:\XiYuanMailbox\src\?.lua;C:\XiYuanMailbox\src\?\init.lua;;",
    "User"
)
```

---

## 4. IDE 配置

### 4.1 VS Code（推荐）

#### 安装扩展

1. **Lua** by sumneko
2. **Lua Refactor** by jimum
3. **EditorConfig** by EditorConfig

#### 配置 `settings.json`

```json
{
    "lua.workspace.library": [
        "C:/XiYuanMailbox/src"
    ],
    "lua.workspace.userThirdParty": [
        "C:/Lua/5.5/?.lua"
    ],
    "files.encoding": "utf8",
    "files.eol": "\n",
    "editor.tabSize": 4,
    "editor.insertSpaces": true
}
```

#### 配置 `luarc.json`

```json
{
    "runtime.version": "Lua 5.5",
    "workspace.library": [
        "${workspaceFolder}/src"
    ]
}
```

### 4.2 IntelliJ IDEA / PyCharm + EmmyLua

1. 安装 EmmyLua 插件
2. 配置 Lua SDK：`File → Project Structure → SDKs → Add → Lua`
3. 添加项目库：`Project Structure → Modules → Dependencies → Add → Library`

### 4.3 Sublime Text

1. 安装 **Lua** 语法包
2. 安装 **Luarocks** 包管理器
3. 安装 **SublimeLinter-luacheck**

---

## 5. 项目配置

### 5.1 克隆项目

```powershell
git clone https://github.com/xiyuan-mailbox/xiyuan-mailbox.git
cd xiYuanMailbox
```

### 5.2 Windows 批处理脚本

创建 `env.bat` 配置文件：

```batch
@echo off
setlocal

REM 设置项目根目录
set PROJECT_ROOT=%~dp0

REM 设置 Lua 路径
set LUA_PATH=%PROJECT_ROOT%src\?.lua;%PROJECT_ROOT%src\?\init.lua;;
set LUA_CPATH=

REM 设置工作目录
cd /d %PROJECT_ROOT%

REM 启动参数
if "%1"=="" (
    echo Usage: env.bat [command]
    echo   lua     - Start Lua interpreter
    echo   test    - Run tests
    echo   tui     - Start TUI
    echo   gui     - Start GUI
    exit /b 1
)

if "%1"=="lua" (
    lua -e "package.path = '%LUA_PATH%' .. package.path"
) else if "%1"=="test" (
    lua tests\run.lua
) else if "%1"=="tui" (
    lua src\xiyan\init.lua --ui=tui
) else if "%1"=="gui" (
    lua src\xiyan\init.lua --ui=gui
)

endlocal
```

### 5.3 PowerShell 启动脚本

创建 `start.ps1`：

```powershell
#!/usr/bin/env pwsh

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot

# 设置路径
$env:LUA_PATH = Join-Path $ProjectRoot "src\?.lua;$ProjectRoot\src\?\init.lua;;"

# 启动 TUI
param(
    [Parameter(Position=0)]
    [ValidateSet("tui", "gui", "cli", "test")]
    [string]$Mode = "tui"
)

Write-Host "XiYuan Mailbox v3.3.0 - Windows Development" -ForegroundColor Cyan
Write-Host "LUA_PATH: $($env:LUA_PATH)" -ForegroundColor DarkGray

switch ($Mode) {
    "tui" {
        lua (Join-Path $ProjectRoot "src\xiyan\init.lua") --ui=tui
    }
    "gui" {
        lua (Join-Path $ProjectRoot "src\xiyan\init.lua") --ui=gui
    }
    "cli" {
        lua (Join-Path $ProjectRoot "src\xiyan\init.lua") --ui=cli
    }
    "test" {
        lua (Join-Path $ProjectRoot "tests\run.lua")
    }
}
```

### 5.4 Makefile Windows 兼容

Windows 不原生支持 Makefile，可以使用：

#### 选项一：安装 make

```powershell
choco install make
```

#### 选项二：使用 psake（PowerShell 构建）

创建 `build.ps1`：

```powershell
# psake build script
task Test {
    Write-Host "Running tests..." -ForegroundColor Green
    lua tests/run.lua
}

task Lint {
    Write-Host "Running linter..." -ForegroundColor Green
    # lua -e "require('luacheck').lint('src')"
}

task Default -Depends Test
```

---

## 6. 测试环境

### 6.1 运行单元测试

```powershell
# 使用批处理
env.bat test

# 或直接运行
lua -e "package.path = 'src/?.lua;' .. package.path" tests/run.lua

# PowerShell
./start.ps1 -Mode test
```

### 6.2 Windows 测试兼容

项目已针对 Windows 做以下适配：

| 功能 | Windows 处理 |
|------|-------------|
| 路径分隔符 | 自动转换 `\` |
| 行尾符 | 自动处理 `\r\n` |
| 临时目录 | `%TEMP%` |
| 用户目录 | `%APPDATA%` |

### 6.3 测试配置

创建 `tests/config.lua.windows`：

```lua
return {
    -- 测试配置
    test_dir = "tests",
    data_dir = "tests\\data",
    temp_dir = os.getenv("TEMP") .. "\\xiyuan_test",
    
    -- Windows 特定
    skip_on_windows = {},  -- 需要跳过的测试
    windows_only = {},     -- 仅 Windows 运行
}
```

---

## 7. 调试

### 7.1 命令行调试

```lua
-- 在代码中添加调试输出
print("DEBUG: variable = " .. tostring(variable))

-- 使用日志
local XiYuanLog = require("xiyan.core.XiYuanLog")
XiYuanLog.debug("Debug message")
```

### 7.2 VS Code 调试

创建 `.vscode/launch.json`：

```json
{
    "version": "0.2.0",
    "configurations": [
        {
            "type": "lua",
            "request": "launch",
            "name": "Debug XiYuan TUI",
            "program": "${workspaceFolder}/src/xiyan/init.lua",
            "args": ["--ui=tui", "--debug"],
            "cwd": "${workspaceFolder}",
            "env": {
                "LUA_PATH": "${workspaceFolder}/src/?.lua;${workspaceFolder}/src/?/init.lua;;"
            }
        },
        {
            "type": "lua",
            "request": "launch",
            "name": "Debug Unit Tests",
            "program": "${workspaceFolder}/tests/run.lua",
            "cwd": "${workspaceFolder}",
            "env": {
                "LUA_PATH": "${workspaceFolder}/src/?.lua;${workspaceFolder}/src/?/init.lua;;"
            }
        }
    ]
}
```

### 7.3 常见调试命令

```powershell
# 详细模式启动
lua src\xiyan\init.lua --ui=tui --verbose

# 调试模式
lua src\xiyan\init.lua --ui=tui --debug

# 模块跟踪
lua -e "package.path = 'src/?.lua;' .. package.path" -e "require('xiyan.core.XiYuanPaths')"

# 检查加载路径
lua -e "print(package.path)"
```

---

## 8. 常见问题

### Q1: `lua.exe` 无法找到

**解决**：确保 Lua 安装并添加到 PATH

```powershell
where.exe lua
# 或
Get-Command lua
```

### Q2: 模块加载失败

**原因**：LUA_PATH 未正确设置

**解决**：
```powershell
$env:LUA_PATH = "C:\XiYuanMailbox\src\?.lua;C:\XiYuanMailbox\src\?\init.lua;;"
lua -e "print(package.path)"
```

### Q3: 中文乱码

**解决**：设置控制台编码

```powershell
chcp 65001
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
```

### Q4: 路径错误

**原因**：Windows 路径与 Unix 不同

**解决**：使用项目内置的路径模块
```lua
local XiYuanPaths = require("xiyan.core.XiYuanPaths")
local config = XiYuanPaths.config_dir()
```

### Q5: Git 行尾符问题

**解决**：
```bash
git config core.autocrlf true
```

---

## 附录：Windows 开发检查清单

- [ ] Lua 5.5 已安装并可用
- [ ] PATH 环境变量包含 Lua
- [ ] LUA_PATH 环境变量配置正确
- [ ] Git 已安装
- [ ] 项目已克隆
- [ ] 测试可以运行
- [ ] IDE 已配置完成
- [ ] 中文显示正常

---

*此文档由 XiYuan Mailbox 团队维护*
