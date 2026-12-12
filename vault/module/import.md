# import

> 最后核对：2026-12-12（依据：`rust/src/import/mod.rs`）

> CSV/VCF/ICS 数据导入

## 文件

`rust/src/import/mod.rs` (404 行)

## 核心结构

```rust
struct Contact { name, email, phone, organization, title, url, note, birthday, address }
struct CalendarEvent { summary, dtstart, dtend, location, description, uid, status, organizer, rrule }
```

## 函数

| 函数 | 功能 |
|------|------|
| import_csv(data) | 解析 CSV → 行数组 |
| import_vcf(data) | 解析 vCard → 联系人数组 |
| import_ics(data) | 解析 iCalendar → 事件数组 |
| import_detect_format(data) | 自动识别数据格式 |

## Rust API

```rust
// Lua 绑定已移除，当前为纯 Rust 模块
// 未通过 flutter_rust_bridge 暴露（Dart 侧无对应绑定）
```

## 关联

无外部模块依赖（self-contained）
