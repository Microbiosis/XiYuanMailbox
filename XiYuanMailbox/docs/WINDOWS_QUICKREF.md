# XiYuan Mailbox Windows 快速参考

**版本**: v3.3.0 "Tide"
**适用系统**: Windows 10 / Windows 11

---

## 常用命令速查

### 启动命令

| 命令 | 说明 |
|------|------|
| `lua src\init.lua --ui=tui` | 启动 TUI 界面 |
| `lua src\init.lua --ui=cli` | 启动 CLI 界面 |
| `lua src\init.lua --ui=gui` | 启动 GUI 界面 |
| `lua src\init.lua --ui=tui --debug` | 调试模式启动 |

### 批处理脚本

创建 `run.bat`：

```batch
@echo off
cd /d "%~dp0"
set LUA_PATH=src\?.lua;src\?\init.lua;;
lua src\xiyan\init.lua %*
pause
```

创建 `test.bat`：

```batch
@echo off
cd /d "%~dp0"
set LUA_PATH=src\?.lua;src\?\init.lua;;
lua tests\run.lua
pause
```

---

## 快捷操作

### PowerShell 快速启动

```powershell
# TUI
lua .\src\xiyan\init.lua --ui=tui

# 带编码
chcp 65001; lua .\src\xiyan\init.lua --ui=tui
```

### 一键配置 LUA_PATH

```powershell
# 临时
$env:LUA_PATH = ".\src\?.lua;.\src\?\init.lua;;"

# 永久
[Environment]::SetEnvironmentVariable("LUA_PATH", ".\src\?.lua;.\src\?\init.lua;;", "User")
```

---

## 常见错误与解决

| 错误 | 原因 | 解决 |
|------|------|------|
| `lua: not found` | Lua 未安装 | 安装 Lua 5.5 |
| `module not found` | LUA_PATH 未设置 | 设置环境变量 |
| `中文乱码` | 编码问题 | `chcp 65001` |
| `权限不足` | 需要管理员 | 以管理员运行 |
| `网络超时` | 防火墙拦截 | 放行 Lua |

---

## 目录速查

| 用途 | Windows 路径 |
|------|--------------|
| 配置 | `%APPDATA%\XiYuanMailbox` |
| 缓存 | `%LOCALAPPDATA%\XiYuanMailbox\cache` |
| 日志 | `%APPDATA%\XiYuanMailbox\logs` |
| 临时 | `%TEMP%` |

---

## 版本信息

- 项目版本：v3.3.0 "Tide"
- Lua 版本：5.5.0
- 代码行数：69,734
- 源码文件：127

---

*简化版参考，更多信息见 [WINDOWS.md](WINDOWS.md)*
