# platform

> 最后核对：2026-12-12（依据：`rust/src/platform/` 全部源文件）

> 跨平台抽象层 (零 shell 命令, 纯 Rust stdlib)

## 文件

- `rust/src/platform/mod.rs` — 模块入口，声明 6 个子模块 (9 行)
- `rust/src/platform/fs.rs` — 文件系统操作 (10 函数)
- `rust/src/platform/path.rs` — 路径处理 (7 函数)
- `rust/src/platform/dirs.rs` — 系统目录 (6 函数)
- `rust/src/platform/system.rs` — 系统信息 (16 函数)
- `rust/src/platform/desktop.rs` — 桌面集成 (3 函数)
- `rust/src/platform/env.rs` — 环境变量 (2 函数)

## Rust API

纯 Rust 模块，无 Lua 绑定。仓库内没有 `api_platform_*` 桥接函数，未通过 flutter_rust_bridge 暴露给 Flutter；全库仅 `rust/src/api/storage.rs` 引用其中 1 处。

### 子模块

| 子模块 | 功能 |
|--------|------|
| fs | 文件系统操作 (fs_exists, fs_is_dir, fs_is_file, fs_mkdir, secure_mkdir, fs_remove, fs_list_dir, fs_file_size, fs_file_mtime, fs_cwd) |
| path | 路径处理 (path_normalize, path_join, path_dirname, path_basename, path_extension, path_sep, path_eol) |
| dirs | 系统目录 (home_dir, data_dir, config_dir, cache_dir, temp_dir, log_dir) |
| system | 系统信息 (os_name, arch, is_64bit, arch_family, arch_bits, target_triple, cpu_count, total_memory, username, hostname, pid, os_version, identifier, display_name, terminal_size, locale) |
| desktop | 桌面集成 (open_url, open_file_manager, open_terminal) |
| env | 环境变量 (env_get, env_set) |

## 关联

无外部模块依赖（self-contained，仅用 std）
