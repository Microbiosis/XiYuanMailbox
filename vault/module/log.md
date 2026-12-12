# log

> 最后核对：2026-12-12（依据：`rust/src/log/mod.rs`）

> 日志系统 (tracing + 文件轮转 + ANSI 色彩)

## 文件

`rust/src/log/mod.rs` (310 行)

## Rust API

Lua 绑定已移除，当前为纯 Rust 模块。`rust/src/api/` 无对应桥接接口（Dart 侧无日志绑定）。

### 初始化参数

| 参数 | 类型 | 说明 |
|------|------|------|
| level | `LogLevel` | 日志级别 (TRACE/DEBUG/INFO/WARN/ERROR/FATAL) |
| file_path | `Option<String>` | 日志文件路径 |
| max_size | `Option<u64>` | 最大文件大小 (字节) |
| max_files | `Option<u32>` | 最大轮转文件数 |

其余接口：`logger_set_level(level)`、`logger_get_level()`、`logger_log(level, message)`、`logger_close()`。

### 级别常量

| 常量 | 值 |
|------|-----|
| TRACE | 0 |
| DEBUG | 1 |
| INFO | 2 |
| WARN | 3 |
| ERROR | 4 |
| FATAL | 5 |

内部 `Level` 枚举另带 ANSI 颜色码（`Level::color()`）。

## 全局状态

`OnceLock<Mutex<Logger>>`

## 关联

无外部模块依赖（self-contained）
