# export

> 最后核对：2026-12-12（依据：`rust/src/export/mod.rs`、`rust/src/api/export.rs`）

> 邮件数据导出

## 文件

`rust/src/export/mod.rs` (282 行)

## 函数

| 函数 | 功能 |
|------|------|
| export_mails_csv(mails) | 导出邮件为 CSV |
| export_mails_html(mails) | 导出邮件为 HTML |
| export_mails_json(mails) | 导出邮件为 JSON |
| export_contacts_vcf(contacts) | 导出联系人为 vCard |
| export_contacts_csv(contacts) | 导出联系人为 CSV |
| export_contacts_json(contacts) | 导出联系人为 JSON |
| csv_escape(s) / html_escape(s) | 字段转义 |

## Rust API (纯 Rust)

通过 flutter_rust_bridge 暴露给 Flutter（`rust/src/api/export.rs`：`api_export_mails_csv` / `api_export_mails_html` / `api_export_mails_json` / `api_export_contacts_vcf` / `api_export_contacts_csv` / `api_export_contacts_json`）。Lua API (`ext.export.*`) 已移除。

## 关联

- `rust/src/storage/` — 数据来源（`Mail` / `Contact` 结构）
