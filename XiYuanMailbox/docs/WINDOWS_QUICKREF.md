# XiYuan Mailbox Windows Quick Reference

**Version**: v3.3.0 "Tide"

---

## Quick Start

```batch
cd XiYuanMailbox
run.bat
```

---

## Modes

```batch
run.bat --tui    (default, terminal UI)
run.bat --cli    (command line)
run.bat --gui    (graphical UI)
```

---

## Manual Start

```batch
set LUA_PATH=src\?.lua;src\?\init.lua;
lua src\xiyan.lua --tui
```

---

## Test

```batch
test.bat
```

---

## Common Errors

| Error | Solution |
|-------|----------|
| `lua: not found` | Install Lua 5.5 |
| `module not found` | Set LUA_PATH |
| Garbled text | `chcp 65001` |

---

## Entry Points

- `src\xiyan.lua` - Main entry
- `tests\run.lua` - Test

---

See [WINDOWS.md](WINDOWS.md) for details.
