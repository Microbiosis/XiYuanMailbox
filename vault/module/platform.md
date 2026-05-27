# platform

> 跨平台抽象层

## 文件

- `mod.rs` — register(lua)
- `fs.rs` — 文件系统操作
- `path.rs` — 路径处理
- `dirs.rs` — 系统目录
- `system.rs` — 系统信息
- `desktop.rs` — 桌面集成
- `env.rs` — 环境变量

## Lua API

```lua
-- ext.platform.fs
ext.platform.fs.exists(path)     → bool
ext.platform.fs.is_dir(path)     → bool
ext.platform.fs.is_file(path)    → bool
ext.platform.fs.mkdir(path)      → true
ext.platform.fs.remove(path)     → true

-- ext.platform.path
ext.platform.path.normalize(p)   → string
ext.platform.path.join(a, b)     → string

-- ext.platform.dirs
ext.platform.dirs.home_dir()     → string
ext.platform.dirs.data_dir()     → string

-- ext.platform.system
ext.platform.system.os_name()    → "windows"/"macos"/"linux"
ext.platform.system.arch()       → "x86_64"/"aarch64"

-- ext.platform.desktop
ext.platform.desktop.open_url(url)        → true
ext.platform.desktop.open_file_manager(p) → true

-- ext.platform.env
ext.platform.env.get(key)        → string?
ext.platform.env.set(key, val)   → true
```

## 关联

无外部模块依赖（self-contained）
