# platform

> 跨平台抽象层 (零 shell 命令, 纯 Rust stdlib)

## 文件

- `mod.rs` — 模块入口
- `fs.rs` — 文件系统操作 (9 函数)
- `path.rs` — 路径处理 (7 函数)
- `dirs.rs` — 系统目录 (6 函数)
- `system.rs` — 系统信息 (15 函数)
- `desktop.rs` — 桌面集成 (3 函数)
- `env.rs` — 环境变量

## Rust API

Lua 绑定已移除，当前为纯 Rust 模块，通过 flutter_rust_bridge 暴露给 Flutter。

### 子模块

| 子模块 | 功能 |
|--------|------|
| fs | 文件系统操作 (exists, is_dir, is_file, mkdir, remove, list_dir, file_size, file_mtime, cwd) |
| path | 路径处理 (normalize, join, dirname, basename, extension, sep, eol) |
| dirs | 系统目录 (home, data, config, cache, temp, log) |
| system | 系统信息 (os_name, arch, is_64bit, cpu_count, total_memory, username, hostname, pid 等) |
| desktop | 桌面集成 (open_url, open_file_manager, open_terminal) |
| env | 环境变量 (get, set) |

## 关联

无外部模块依赖（self-contained）
