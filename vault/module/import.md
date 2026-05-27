# import

> CSV/VCF/ICS 数据导入

## 文件

`import/mod.rs`

## 核心结构

```rust
struct Contact { name, email, phone, organization, title, birthday, notes }
struct CalendarEvent { uid, summary, dtstart, dtend, description, location, rrule }
```

## Lua API

```lua
ext.import.import_csv(content)         → [Contact]
ext.import.import_vcf(content)         → [Contact]
ext.import.import_ics(content)         → [CalendarEvent]
ext.import.detect_format(content)      → "csv"/"vcf"/"ics"/"unknown"
```

## 关联

无外部模块依赖（self-contained）
