# buffer

> 最后核对：2026-12-12（依据：`rust/src/buffer.rs`、`rust/src/string.rs`）

> 动态缓冲区（替代 C 的 xiyuan_buffer_t）

## 文件

`rust/src/buffer.rs` (109 行)

## 核心结构

```rust
pub struct Buffer { inner: String }       // 字符串构建缓冲区
pub struct ByteBuffer { inner: Vec<u8> }  // 字节缓冲区（网络 I/O）
```

## 方法

### Buffer (字符串)

| 方法 | 功能 |
|------|------|
| new(capacity) | 创建缓冲区（容量下限 256） |
| append(data) | 追加字符串 |
| append_char(c) | 追加字符 |
| append_bytes(data) | 追加 UTF-8 字节（非合法 UTF-8 则忽略） |
| as_str() | 获取引用 |
| into_string() | 消耗返回 String |
| clear() | 清空 |
| len() | 当前字节长度 |
| is_empty() | 是否为空 |
| capacity() | 容量 |

### ByteBuffer (字节)

| 方法 | 功能 |
|------|------|
| new(capacity) | 创建缓冲区（容量下限 256） |
| extend(data) | 追加字节切片 |
| as_bytes() | 获取引用 |
| len() | 当前长度 |
| is_empty() | 是否为空 |
| clear() | 清空 |

## 关联

- `rust/src/string.rs` — 唯一调用方（`strjoin` 用 `Buffer` 拼接字符串）
