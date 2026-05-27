# platform

> 跨平台抽象层 (零 shell 命令, 纯 Rust stdlib)

## 文件

- `mod.rs` — register(lua)
- `fs.rs` — 文件系统操作 (9 函数)
- `path.rs` — 路径处理 (7 函数)
- `dirs.rs` — 系统目录 (6 函数)
- `system.rs` — 系统信息 (15 函数)
- `desktop.rs` — 桌面集成 (3 函数)
- `env.rs` — 环境变量

## Lua API

```lua
-- ext.platform.fs
ext.platform.fs.exists(path)       → bool
ext.platform.fs.is_dir(path)       → bool
ext.platform.fs.is_file(path)      → bool
ext.platform.fs.mkdir(path)        → true
ext.platform.fs.remove(path)       → true
ext.platform.fs.list_dir(path)     → [string]
ext.platform.fs.file_size(path)    → int
ext.platform.fs.file_mtime(path)   → int (unix timestamp)
ext.platform.fs.cwd()              → string

-- ext.platform.path
ext.platform.path.normalize(path)  → string
ext.platform.path.join(a, b, ...)  → string
ext.platform.path.dirname(path)    → string
ext.platform.path.basename(path)   → string
ext.platform.path.extension(path)  → string
ext.platform.path.sep()            → string (/ or \)
ext.platform.path.eol()            → string (\n or \r\n)

-- ext.platform.dirs
ext.platform.dirs.home()           → string
ext.platform.dirs.data()           → string
ext.platform.dirs.config()         → string
ext.platform.dirs.cache()          → string
ext.platform.dirs.temp()           → string
ext.platform.dirs.log()            → string

-- ext.platform.system
ext.platform.system.os_name()      → "windows"/"macos"/"linux"/...
ext.platform.system.arch()         → "x86_64"/"aarch64"/...
ext.platform.system.is_64bit()     → bool
ext.platform.system.arch_family()  → "x86"/"arm"/"riscv"
ext.platform.system.arch_bits()    → int (32/64)
ext.platform.system.target_triple() → string
ext.platform.system.cpu_count()    → int
ext.platform.system.total_memory() → int (bytes)
ext.platform.system.username()     → string
ext.platform.system.hostname()     → string
ext.platform.system.pid()          → int
ext.platform.system.os_version()   → string
ext.platform.system.identifier()   → string
ext.platform.system.display_name() → string
ext.platform.system.terminal_size() → {cols, rows}
ext.platform.system.locale()       → string

-- ext.platform.desktop
ext.platform.desktop.open_url(url)          → true
ext.platform.desktop.open_file_manager(path) → true
ext.platform.desktop.open_terminal(cwd?)    → true

-- ext.platform.env
ext.platform.env.get(key)          → string?
ext.platform.env.set(key, val)     → true
```

## 关联

无外部模块依赖（self-contained）
