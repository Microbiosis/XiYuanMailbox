# XiYuan Mailbox Windows Development Setup

**Version**: v3.3.0 "Tide"

---

## Entry Points

| File | Description |
|------|-------------|
| `src\xiyan.lua` | Main entry |
| `src\xiyan\init.lua` | App module |
| `tests\run.lua` | Test entry |

---

## Install Git

```powershell
choco install git
```

---

## Install Lua

### Download

https://sourceforge.net/projects/luabinaries/files/

Download `lua-5.5.0_Win64_bin.zip`

### Install

```batch
mkdir C:\Lua
REM Extract ZIP to C:\Lua
setx PATH "%PATH%;C:\Lua" /M
```

### Verify

```batch
lua -v
```

---

## IDE Setup

### VS Code

Install extensions:
- Lua (sumneko)
- EditorConfig

---

## Project Config

### Startup Scripts

| Script | Description |
|--------|-------------|
| `run.bat` | Windows startup |
| `run.ps1` | PowerShell startup |
| `test.bat` | Run tests |

### Manual Run

```batch
set LUA_PATH=src\?.lua;src\?\init.lua;
lua src\xiyan.lua --tui
```

---

## Debug

```batch
lua src\xiyan.lua --help
```

---

## Common Issues

### Q1: lua not found

```powershell
where.exe lua
```

### Q2: Module not found

```batch
set LUA_PATH=src\?.lua;src\?\init.lua;
```

### Q3: Garbled text

```batch
chcp 65001
```

---

## Links

- Docs: [WINDOWS.md](WINDOWS.md)
- Quick Ref: [WINDOWS_QUICKREF.md](WINDOWS_QUICKREF.md)
