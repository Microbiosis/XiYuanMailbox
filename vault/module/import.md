# import

> CSV/VCF/ICS 数据导入

## 文件

`import/mod.rs` (562 行)

## 核心结构

```rust
struct Contact { name, email, phone, organization, title, url, note, birthday, address }
struct CalendarEvent { summary, dtstart, dtend, location, description, uid, status, organizer, rrule }
```

## Lua API

```lua
ext.import.import_csv(content)             → [Contact]
ext.import.import_vcf(content)             → [Contact]
ext.import.import_ics(content)             → [CalendarEvent]
ext.import.detect_format(content)          → "csv"/"vcf"/"ics"/"unknown"
ext.import.import(data, format?)           → [Contact] | [CalendarEvent] (自动检测)
ext.import.import_from_file(path, format?) → [Contact] | [CalendarEvent]
```

## 关联

无外部模块依赖（self-contained）
