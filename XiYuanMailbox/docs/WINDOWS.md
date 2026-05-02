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

### 方式一：命令行启动（推荐）

```batch
# 1. 进入项目目录
cd XiYuanMailbox

# 2. 启动 TUI 界面
lua src\xiyan\init.lua --ui=tui

# 3. 或启动 CLI 界面
lua src\xiyan\init.lua --ui=cli
```

### 方式二：PowerShell 启动

```powershell
# 启动 TUI
lua .\src\xiyan\init.lua --ui=tui

# 启动带配置的
lua .\src\xiyan\init.lua --ui=gui --config=.\config\default.lua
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

访问 Lua 官方下载页面：https://luaforge.net/projects/lua/

推荐下载预编译版本：
- **lua-5.5.0_Win64_bin.zip** (64位)
- **lua-5.5.0_Win32_bin.zip** (32位)

### 3.2 安装步骤

#### 方式一：手动安装

```batch
# 1. 创建安装目录
mkdir C:\Lua

# 2. 解压到 C:\Lua
# 3. 添加到 PATH
setx PATH "%PATH%;C:\Lua" /M

# 4. 验证安装
lua -v
```

#### 方式二：使用 PowerShell + Scoop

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
│   └── xiyan\              # 主模块
├── config\                  # 配置文件
├── tests\                   # 测试用例
├── docs\                    # 文档
├── plugins\                 # 插件目录
├── assets\                 # 资源文件
├── locales\                # 语言文件
└── data\                   # 数据目录（运行时创建）
```

### 4.3 配置环境变量（可选）

创建批处理文件 `run.bat`：

```batch
@echo off
cd /d "%~dp0"
set LUA_PATH=src\?.lua;src\?\init.lua;;
lua src\xiyan\init.lua %*
pause
```

---

## 5. 运行方式

### 5.1 终端用户界面 (TUI)

```batch
lua src\xiyan\init.lua --ui=tui
```

**功能**:
- 彩色终端界面
- 键盘导航
- 邮件列表、阅读、撰写

### 5.2 命令行界面 (CLI)

```batch
lua src\xiyan\init.lua --ui=cli
```

**功能**:
- 命令行交互
- 脚本自动化
- 批处理操作

### 5.3 图形界面 (GUI)

```batch
lua src\xiyan\init.lua --ui=gui
```

**功能**:
- Windows 桌面通知
- 主题定制
- 拖拽操作

### 5.4 命令行参数

| 参数 | 说明 | 示例 |
|------|------|------|
| `--ui=<type>` | 指定界面类型 | `--ui=tui` |
| `--config=<path>` | 指定配置文件 | `--config=config\my.lua` |
| `--account=<name>` | 指定账户 | `--account=gmail` |
| `--debug` | 调试模式 | `--debug` |
| `--verbose` | 详细输出 | `--verbose` |

---

## 6. Windows 平台特性

XiYuan Mailbox 在 Windows 上提供以下平台特定功能：

### 6.1 自动检测

程序启动时自动检测 Windows 版本：

```lua
local XiYuanPlatform = require("xiyan.platform.XiYuanPlatform")
local platform = XiYuanPlatform.new()

if platform:get_platform() == "windows" then
    print("Running on Windows")
end
```

### 6.2 Windows 桌面通知

使用 Windows 原生通知中心：

```lua
local XiYuanNotify = require("xiyan.ui.XiYuanNotify")
local notify = XiYuanNotify.new("windows")

notify:send({
    title = "新邮件",
    body = "您有 3 封未读邮件",
    icon = "mail"
})
```

### 6.3 系统集成

| 功能 | Windows API | 说明 |
|------|-------------|------|
| 通知 | Windows Toast | 原生通知中心 |
| 文件关联 | Shell | 关联 .eml 文件 |
| 快捷方式 | COM | 创建桌面快捷方式 |
| 注册表 | reg.exe | 应用设置存储 |

### 6.4 PowerShell 集成

```lua
local platform = require("xiyan.platform.XiYuanPlatform")
local windows = platform:get_windows_impl()

-- 执行 PowerShell 命令
local success, output = windows:powershell("Get-Process | Select-Object -First 5")

-- 读取注册表
local value = windows:reg_read("HKCU\\Software\\XiYuan", "Version")

-- 创建快捷方式
windows:create_shortcut(
    "C:\\Program Files\\XiYuan\\xiyuan.exe",
    "C:\\Users\\Public\\Desktop\\XiYuan.lnk",
    { description = "汐源邮箱" }
)
```

---

## 7. 路径规范

### 7.1 路径分隔符

Windows 使用 `\` 作为路径分隔符，项目会自动处理：

```lua
local XiYuanPaths = require("xiyan.core.XiYuanPaths")

-- 自动转换为 Windows 路径
local config = XiYuanPaths.join("C:\\Users", "xiyuan", "config")
-- 结果: C:\Users\xiyuan\config
```

### 7.2 特殊目录

| 变量 | Windows 路径 |
|------|--------------|
| `%APPDATA%` | `C:\Users\<user>\AppData\Roaming` |
| `%LOCALAPPDATA%` | `C:\Users\<user>\AppData\Local` |
| `%TEMP%` | `C:\Users\<user>\AppData\Local\Temp` |

### 7.3 配置文件位置

Windows 上配置文件位于：

```
%APPDATA%\XiYuanMailbox\
├── config.lua           # 主配置
├── accounts.lua         # 账户配置
├── cache\               # 缓存
├── logs\                # 日志
└── plugins\             # 用户插件
```

---

## 8. 常见问题

### Q1: 提示 "lua: not found"

**原因**: Lua 未安装或未添加到 PATH

**解决**:
```batch
# 检查 Lua 是否安装
where lua

# 如果未找到，手动添加
setx PATH "%PATH%;C:\Lua" /M
```

### Q2: 提示 "module not found"

**原因**: LUA_PATH 未设置

**解决**:
```batch
# 设置 LUA_PATH
set LUA_PATH=src\?.lua;src\?\init.lua;;

# 或在代码中设置
set LUA_PATH=src\?.lua;C:\Lua\lua\?.lua;;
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
# 设置控制台编码为 UTF-8
chcp 65001

# 然后启动
lua src\xiyan\init.lua
```

或在 PowerShell 中：
```powershell
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
lua .\src\xiyan\init.lua
```

### Q5: 权限不足

**原因**: 需要管理员权限（注册表写入等）

**解决**:
```batch
# 以管理员身份运行
runas /user:Administrator "lua src\xiyan\init.lua"

# 或右键 PowerShell → 以管理员身份运行
```

### Q6: 启动缓慢

**原因**: 首次运行需要初始化

**解决**:
```batch
# 预编译缓存
lua src\xiyan\init.lua --build-cache

# 或跳过初始化检查
lua src\xiyan\init.lua --fast-start
```

### Q7: 网络连接失败

**原因**: 防火墙或代理设置

**解决**:
```batch
# 允许 Lua 通过防火墙
netsh advfirewall firewall add rule name="Lua" dir=in action=allow program="C:\Lua\lua.exe"
```

---

## 附录 A：Windows 快捷方式

### 创建桌面快捷方式

```powershell
# 使用 PowerShell 创建快捷方式
$WshShell = New-Object -ComObject WScript.Shell
$Shortcut = $WshShell.CreateShortcut("$env:USERPROFILE\Desktop\XiYuan Mailbox.lnk")
$Shortcut.TargetPath = "C:\Lua\lua.exe"
$Shortcut.Arguments = "C:\XiYuanMailbox\src\xiyan\init.lua --ui=gui"
$Shortcut.WorkingDirectory = "C:\XiYuanMailbox"
$Shortcut.Description = "汐源邮箱"
$Shortcut.Save()
```

### 添加到开始菜单

```batch
copy "XiYuanMailbox.lnk" "%APPDATA%\Microsoft\Windows\Start Menu\Programs\"
```

---

## 附录 B：卸载

```batch
# 1. 删除安装目录
rmdir /s /q C:\XiYuanMailbox

# 2. 删除用户数据（可选）
rmdir /s /q "%APPDATA%\XiYuanMailbox"

# 3. 删除桌面快捷方式
del "%USERPROFILE%\Desktop\XiYuan Mailbox.lnk"
```

---

## 附录 C：联系支持

- **项目主页**: https://github.com/xiyuan-mailbox/xiyuan-mailbox
- **问题反馈**: https://github.com/xiyuan-mailbox/xiyuan-mailbox/issues
- **邮件列表**: support@xiyuan-mailbox.example.com

---

*此文档由 XiYuan Mailbox 团队维护*
