# log

> 日志系统 (tracing + 文件轮转 + ANSI 色彩)

## 文件

`log/mod.rs` (455 行)

## Rust API

Lua 绑定已移除，当前为纯 Rust 模块，通过 flutter_rust_bridge 暴露给 Flutter。

### 初始化参数

| 参数 | 类型 | 说明 |
|------|------|------|
| level | &str | 日志级别 (TRACE/DEBUG/INFO/WARN/ERROR/FATAL) |
| file | &str | 日志文件路径 |
| max_size | u64 | 最大文件大小 (字节) |
| max_files | u32 | 最大轮转文件数 |
| color | bool | 终端 ANSI 色彩 |

### 级别常量

| 常量 | 值 |
|------|-----|
| TRACE | 0 |
| DEBUG | 1 |
| INFO | 2 |
| WARN | 3 |
| ERROR | 4 |
| FATAL | 5 |

## 关联

无外部模块依赖（self-contained）
