# import

> CSV/VCF/ICS 数据导入

## 文件

`import/mod.rs` (562 行)

## 核心结构

```rust
struct Contact { name, email, phone, organization, title, url, note, birthday, address }
struct CalendarEvent { summary, dtstart, dtend, location, description, uid, status, organizer, rrule }
```

## Rust API

```rust
// Lua 绑定已移除，当前为纯 Rust 模块
// 通过 flutter_rust_bridge 暴露给 Flutter
```

## 关联

无外部模块依赖（self-contained）
