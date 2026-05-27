# buffer

> 动态缓冲区（替代 C 的 xiyuan_buffer_t）

## 文件

`buffer.rs` (109 行)

## 核心结构

```rust
pub struct Buffer { inner: String }       // 字符串构建缓冲区
pub struct ByteBuffer { inner: Vec<u8> }  // 字节缓冲区（网络 I/O）
```

## 方法

### Buffer (字符串)

| 方法 | 功能 |
|------|------|
| new(capacity) | 创建缓冲区（最小 256） |
| append(data) | 追加字符串 |
| append_char(c) | 追加字符 |
| append_bytes(data) | 追加 UTF-8 字节 |
| as_str() | 获取引用 |
| into_string() | 消耗返回 String |
| clear() | 清空 |

### ByteBuffer (字节)

| 方法 | 功能 |
|------|------|
| new(capacity) | 创建缓冲区 |
| extend(data) | 追加字节切片 |
| as_bytes() | 获取引用 |
| clear() | 清空 |

## 关联

- [[mime]] — MIME 编解码使用
- [[socket]] — 网络 I/O 使用
