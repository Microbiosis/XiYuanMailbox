# XiYuan Mailbox Windows 使用指南

**版本**: v3.3.0 "Tide"
**最后更新**: 2026-05-02
**适用系统**: Windows 10 / Windows 11

---

## 目录

1. [快速开始](#1-快速开始)
2. [系统要求](#2-系统要求)
3. [安装 Lua 运行环境](#3-安装-lua-运行环境)
4. [下载与安装](#4-下载与安装)
5. [运行方式](#5-运行方式)
6. [Windows 平台特性](#6-windows-平台特性)
7. [路径规范](#7-路径规范)
8. [常见问题](#8-常见问题)

---

## 1. 快速开始

### 方式一：使用启动脚本（推荐）

项目根目录已提供 `run.bat` 批处理脚本：

```batch
# 进入项目目录
cd XiYuanMailbox

# 双击 run.bat 或在命令行运行
run.bat
```

### 方式二：命令行启动

```batch
# 1. 进入项目目录
cd XiYuanMailbox

# 2. 设置 Lua 路径
set LUA_PATH=src\?.lua;src\?\init.lua;

# 3. 启动 TUI 界面
lua src\xiyan.lua --tui

# 4. 或启动 CLI 界面
lua src\xiyan.lua --cli
```

### 方式三：PowerShell 启动

```powershell
# PowerShell 中运行
.\run.ps1

# 指定模式
.\run.ps1 --tui
.\run.ps1 --gui
.\run.ps1 --cli
```

---

## 2. 系统要求

### 最低要求

| 项目 | 要求 |
|------|------|
| 操作系统 | Windows 10 (1809+) 或 Windows 11 |
| 内存 | 4 GB RAM |
| 磁盘空间 | 100 MB 可用空间 |
| 依赖 | Lua 5.5.0 |

### 推荐配置

| 项目 | 推荐 |
|------|------|
| 操作系统 | Windows 11 |
| 内存 | 8 GB RAM |
| 磁盘空间 | 500 MB 可用空间 |

---

## 3. 安装 Lua 运行环境

### 3.1 下载 Lua 5.5

访问以下任一地址下载：

- **官方**: https://sourceforge.net/projects/luabinaries/files/
- **推荐下载**: `lua-5.5.0_Win64_bin.zip` (64位) 或 `lua-5.5.0_Win32_bin.zip` (32位)

### 3.2 安装步骤

#### 方式一：手动安装

```batch
# 1. 创建安装目录
mkdir C:\Lua

# 2. 解压 ZIP 到 C:\Lua

# 3. 添加到 PATH（需要管理员权限）
setx PATH "%PATH%;C:\Lua" /M

# 4. 重新打开命令行窗口

# 5. 验证安装
lua -v
```

#### 方式二：使用 Scoop

```powershell
# 安装 Scoop（如果未安装）
iwr -useb get.scoop.sh | iex

# 安装 Lua
scoop install lua
```

#### 方式三：使用 Chocolatey

```powershell
# 安装 Chocolatey（如果未安装）
Set-ExecutionPolicy Bypass -Scope Process -Force
iex ((New-Object System.Net.WebClient).DownloadString('https://chocolatey.org/install.ps1'))

# 安装 Lua
choco install lua -y
```

### 3.3 验证安装

```batch
C:\> lua -v
Lua 5.5.0  Copyright (C) 1994-2024 Lua.org, PUC-Rio
```

---

## 4. 下载与安装

### 4.1 下载项目

```batch
# 使用 Git 克隆
git clone https://github.com/xiyuan-mailbox/xiyuan-mailbox.git

# 或下载 ZIP 包并解压
```

### 4.2 目录结构（Windows）

```
XiYuanMailbox\
├── src\                    # 源码
│   ├── xiyan.lua          # 主入口文件
│   └── xiyan\             # 核心模块
├── config\                 # 配置文件
├── tests\                  # 测试用例 (30 文件, 1469 测试)
├── docs\                   # 文档
├── plugins\                # 插件目录
├── assets\                # 资源文件
├── locales\               # 语言文件
├── run.bat                # Windows 启动脚本
├── run.ps1                # PowerShell 启动脚本
├── test.bat               # Windows 测试脚本
└── data\                  # 数据目录（运行时创建）
```

---

## 5. 运行方式

### 5.1 启动脚本

项目根目录提供以下脚本：

| 脚本 | 说明 |
|------|------|
| `run.bat` | Windows 批处理启动脚本 |
| `run.ps1` | PowerShell 启动脚本 |
| `test.bat` | Windows 测试脚本 |

### 5.2 界面模式

| 模式 | 命令 | 说明 |
|------|------|------|
| TUI | `run.bat --tui` | 终端用户界面（默认） |
| CLI | `run.bat --cli` | 命令行交互模式 |
| GUI | `run.bat --gui` | 图形用户界面 |

### 5.3 命令行参数

入口文件：`src\xiyan.lua`

| 参数 | 说明 | 示例 |
|------|------|------|
| `--tui` | 终端界面 | `lua src\xiyan.lua --tui` |
| `--cli` | 命令行模式 | `lua src\xiyan.lua --cli` |
| `--gui` | 图形界面 | `lua src\xiyan.lua --gui` |
| `--help` | 显示帮助 | `lua src\xiyan.lua --help` |

---

## 6. Windows 平台特性

### 6.1 平台检测

```lua
local XiYuanPlatform = require("xiyan.platform.XiYuanPlatform")
local platform = XiYuanPlatform.new()

if platform:get_platform() == "windows" then
    print("Running on Windows")
end
```

### 6.2 Windows 桌面通知

```lua
local XiYuanNotify = require("xiyan.ui.XiYuanNotify")
local notify = XiYuanNotify.new("windows")

notify:send({
    title = "新邮件",
    body = "您有 3 封未读邮件"
})
```

### 6.3 系统集成

| 功能 | 说明 |
|------|------|
| Windows Toast 通知 | 使用 Windows 原生通知中心 |
| 注册表操作 | 读取/写入 Windows 注册表 |
| PowerShell 执行 | 运行 PowerShell 命令 |
| 快捷方式 | 创建桌面快捷方式 |

---

## 7. 路径规范

### 7.1 项目内路径

项目内部使用 Unix 风格路径（`/`），会自动转换：

```lua
local XiYuanPaths = require("xiyan.core.XiYuanPaths")

-- 自动转换为 Windows 路径
local config = XiYuanPaths.join("C:\\Users", "xiyuan", "config")
```

### 7.2 用户数据目录

| 变量 | Windows 路径 |
|------|--------------|
| `%APPDATA%` | `C:\Users\<user>\AppData\Roaming` |
| `%LOCALAPPDATA%` | `C:\Users\<user>\AppData\Local` |
| `%TEMP%` | `C:\Users\<user>\AppData\Local\Temp` |

---

## 8. 常见问题

### Q1: 提示 "lua: not found"

**原因**: Lua 未安装或未添加到 PATH

**解决**:
```batch
# 检查 Lua 是否安装
where lua

# 如果未找到，下载并安装 Lua
# https://sourceforge.net/projects/luabinaries/
```

### Q2: 提示 "module not found"

**原因**: LUA_PATH 未设置

**解决**:
```batch
# 方法一：使用项目提供的脚本
run.bat

# 方法二：手动设置
set LUA_PATH=src\?.lua;src\?\init.lua;
lua src\xiyan.lua
```

### Q3: 通知不显示

**原因**: Windows 通知被禁用

**解决**:
1. 打开 Windows 设置 → 通知
2. 启用应用程序通知
3. 允许 XiYuan Mailbox 发送通知

### Q4: 中文显示乱码

**原因**: 控制台编码问题

**解决**:
```batch
# 先设置 UTF-8 编码
chcp 65001

# 然后启动
run.bat
```

### Q5: 权限不足

**原因**: 需要管理员权限

**解决**:
```batch
# 右键命令行 → 以管理员身份运行
# 然后执行
run.bat
```

### Q6: 网络连接失败

**原因**: 防火墙拦截

**解决**:
```batch
# 允许 Lua 通过防火墙
netsh advfirewall firewall add rule name="Lua" dir=in action=allow program="C:\Lua\lua.exe"
```

---

## 附录：故障排查清单

启动前请确认：

- [ ] Lua 5.5 已安装 (`lua -v` 能执行)
- [ ] Lua 已添加到 PATH
- [ ] 当前目录是项目根目录
- [ ] 使用 `run.bat` 或设置 `LUA_PATH` 后运行

---

## 附录：联系支持

- **项目主页**: https://github.com/xiyuan-mailbox/xiyuan-mailbox
- **问题反馈**: https://github.com/xiyuan-mailbox/xiyuan-mailbox/issues

---

*此文档由 XiYuan Mailbox 团队维护*
