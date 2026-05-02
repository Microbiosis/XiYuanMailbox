# XiYuan Mailbox Windows Guide

**Version**: v3.3.0 "Tide"
**Last Updated**: 2026-05-02
**OS**: Windows 10 / Windows 11

---

## Quick Start

### Method 1: Use Startup Script (Recommended)

```batch
cd XiYuanMailbox
run.bat
```

### Method 2: Command Line

```batch
cd XiYuanMailbox

set LUA_PATH=src\?.lua;src\?\init.lua;

lua src\xiyan.lua --tui
```

---

## System Requirements

| Item | Requirement |
|------|-------------|
| OS | Windows 10 (1809+) or Windows 11 |
| RAM | 4 GB |
| Disk | 100 MB free |
| Dependency | Lua 5.5.0 |

---

## Install Lua

### Download

https://sourceforge.net/projects/luabinaries/files/

Download `lua-5.5.0_Win64_bin.zip` (64-bit) or `lua-5.5.0_Win32_bin.zip` (32-bit)

### Install

```batch
REM 1. Create directory
mkdir C:\Lua

REM 2. Extract ZIP to C:\Lua

REM 3. Add to PATH (admin cmd)
setx PATH "%PATH%;C:\Lua" /M

REM 4. Open new cmd window

REM 5. Verify
lua -v
```

### Verify

```batch
C:\> lua -v
Lua 5.5.0  Copyright (C) 1994-2024 Lua.org, PUC-Rio
```

---

## Directory Structure

```
XiYuanMailbox\
|-- src\
|   |-- xiyan.lua          (main entry)
|   \-- xiyan\             (modules)
|-- tests\
|-- config\
|-- docs\
|-- plugins\
|-- run.bat               (startup script)
|-- run.ps1               (PowerShell script)
\-- test.bat              (test script)
```

---

## Run Modes

| Mode | Command |
|------|---------|
| TUI | `run.bat --tui` |
| CLI | `run.bat --cli` |
| GUI | `run.bat --gui` |

### Manual

```batch
set LUA_PATH=src\?.lua;src\?\init.lua;
lua src\xiyan.lua --tui
```

---

## Common Issues

### Q1: "lua: not found"

Lua not installed or not in PATH.

**Solution**: Download and install Lua 5.5

### Q2: "module not found"

LUA_PATH not set.

**Solution**:
```batch
run.bat
```

### Q3: Chinese text garbled

Console encoding issue.

**Solution**:
```batch
chcp 65001
run.bat
```

---

## Entry Point

| File | Description |
|------|-------------|
| `src\xiyan.lua` | Main entry |
| `src\xiyan\init.lua` | App module |
| `tests\run.lua` | Test entry |

---

## Links

- Project: https://github.com/xiyuan-mailbox/xiyuan-mailbox
- Issues: https://github.com/xiyuan-mailbox/xiyuan-mailbox/issues
