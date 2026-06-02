// export/mod.rs — 多格式数据导出
//
// 邮件导出：CSV / HTML / JSON
// 联系人导出：vCard (VCF)

use crate::storage::{Contact, Mail};

// ═══════════════════════════════════════════════════════════
// 辅助函数
// ═══════════════════════════════════════════════════════════

pub fn csv_escape(s: &str) -> String {
    if s.contains(',') || s.contains('"') || s.contains('\n') {
        format!("\"{}\"", s.replace('"', "\"\""))
    } else {
        s.to_string()
    }
}

pub fn html_escape(s: &str) -> String {
    s.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
}

// ═══════════════════════════════════════════════════════════
// 邮件导出
// ═══════════════════════════════════════════════════════════

/// 导出邮件为 CSV
pub fn export_mails_csv(mails: &[Mail]) -> String {
    let mut out = String::with_capacity(mails.len() * 200);
    out.push_str("ID,Message-ID,From,To,CC,Subject,Date,Read,Starred,Tags\n");
    for m in mails {
        out.push_str(&format!(
            "{},{},{},{},{},{},{},{},{},{}\n",
            csv_escape(&m.id),
            csv_escape(&m.message_id),
            csv_escape(&m.from_field),
            csv_escape(&m.to_field),
            csv_escape(&m.cc_field),
            csv_escape(&m.subject_field),
            csv_escape(&m.date),
            m.is_read,
            m.is_starred,
            csv_escape(&m.tags.join(";")),
        ));
    }
    out
}

/// 导出邮件为 HTML 表格
pub fn export_mails_html(mails: &[Mail]) -> String {
    let mut out = String::with_capacity(mails.len() * 300);
    out.push_str("<!DOCTYPE html><html><head><meta charset=\"utf-8\">");
    out.push_str("<title>汐源邮箱 — 邮件导出</title>");
    out.push_str("<style>body{font-family:system-ui;max-width:1200px;margin:0 auto;padding:20px}");
    out.push_str("table{border-collapse:collapse;width:100%}th,td{border:1px solid #ddd;padding:8px;text-align:left}");
    out.push_str(
        "th{background:#f5f5f5}tr:nth-child(even){background:#fafafa}</style></head><body>",
    );
    out.push_str("<h1>邮件导出</h1>");
    out.push_str(&format!("<p>共 {} 封邮件</p>", mails.len()));
    out.push_str("<table><thead><tr>");
    out.push_str(
        "<th>日期</th><th>发件人</th><th>收件人</th><th>主题</th><th>已读</th><th>星标</th>",
    );
    out.push_str("</tr></thead><tbody>");
    for m in mails {
        out.push_str("<tr>");
        out.push_str(&format!("<td>{}</td>", html_escape(&m.date)));
        out.push_str(&format!("<td>{}</td>", html_escape(&m.from_field)));
        out.push_str(&format!("<td>{}</td>", html_escape(&m.to_field)));
        out.push_str(&format!("<td>{}</td>", html_escape(&m.subject_field)));
        out.push_str(&format!("<td>{}</td>", if m.is_read { "✓" } else { "" }));
        out.push_str(&format!("<td>{}</td>", if m.is_starred { "★" } else { "" }));
        out.push_str("</tr>");
    }
    out.push_str("</tbody></table></body></html>");
    out
}

/// 导出邮件为 JSON
pub fn export_mails_json(mails: &[Mail]) -> Result<String, String> {
    let arr: Vec<serde_json::Value> = mails.iter().map(mail_to_json).collect();
    serde_json::to_string_pretty(&arr).map_err(|e| format!("json: {e}"))
}

fn mail_to_json(m: &Mail) -> serde_json::Value {
    let mut obj = serde_json::Map::new();
    obj.insert("id".into(), m.id.clone().into());
    obj.insert("message_id".into(), m.message_id.clone().into());
    obj.insert("from".into(), m.from_field.clone().into());
    obj.insert("to".into(), m.to_field.clone().into());
    obj.insert("cc".into(), m.cc_field.clone().into());
    obj.insert("subject".into(), m.subject_field.clone().into());
    obj.insert("body_text".into(), m.body_text.clone().into());
    obj.insert("date".into(), m.date.clone().into());
    obj.insert("is_read".into(), m.is_read.into());
    obj.insert("is_starred".into(), m.is_starred.into());
    obj.insert("tags".into(), m.tags.clone().into());
    obj.insert(
        "attachments".into(),
        m.attachments
            .iter()
            .map(|a| {
                let mut o = serde_json::Map::new();
                o.insert("filename".into(), a.filename.clone().into());
                o.insert("mime_type".into(), a.mime_type.clone().into());
                o.insert("size".into(), a.size.into());
                serde_json::Value::Object(o)
            })
            .collect::<Vec<_>>()
            .into(),
    );
    serde_json::Value::Object(obj)
}

// ═══════════════════════════════════════════════════════════
// 联系人导出
// ═══════════════════════════════════════════════════════════

/// 导出联系人为 vCard (VCF)
pub fn export_contacts_vcf(contacts: &[Contact]) -> String {
    let mut out = String::with_capacity(contacts.len() * 200);
    for c in contacts {
        out.push_str("BEGIN:VCARD\r\n");
        out.push_str("VERSION:3.0\r\n");
        out.push_str(&format!("FN:{}\r\n", c.name));
        out.push_str(&format!("N:{}\r\n", vcard_n(&c.name)));
        out.push_str(&format!("EMAIL:{}\r\n", c.email));
        if let Some(ref phone) = c.phone {
            out.push_str(&format!("TEL:{}\r\n", phone));
        }
        if let Some(ref group) = c.group_name {
            out.push_str(&format!("CATEGORIES:{}\r\n", group));
        }
        out.push_str(&format!("UID:{}\r\n", c.id));
        out.push_str("END:VCARD\r\n");
    }
    out
}

/// 生成 vCard N 字段（姓;名;;）从显示名
fn vcard_n(display_name: &str) -> String {
    let parts: Vec<&str> = display_name.splitn(2, ' ').collect();
    if parts.len() == 2 {
        format!("{};{};;", parts[1], parts[0])
    } else {
        format!("{};;;", display_name)
    }
}

/// 导出联系人为 JSON
pub fn export_contacts_json(contacts: &[Contact]) -> Result<String, String> {
    let arr: Vec<serde_json::Value> = contacts
        .iter()
        .map(|c| {
            let mut obj = serde_json::Map::new();
            obj.insert("id".into(), c.id.clone().into());
            obj.insert("name".into(), c.name.clone().into());
            obj.insert("email".into(), c.email.clone().into());
            obj.insert("phone".into(), c.phone.clone().into());
            obj.insert("group_name".into(), c.group_name.clone().into());
            serde_json::Value::Object(obj)
        })
        .collect();
    serde_json::to_string_pretty(&arr).map_err(|e| format!("json: {e}"))
}

/// 导出联系人为 CSV
pub fn export_contacts_csv(contacts: &[Contact]) -> String {
    let mut out = String::with_capacity(contacts.len() * 100);
    out.push_str("ID,Name,Email,Phone,Group\n");
    for c in contacts {
        out.push_str(&format!(
            "{},{},{},{},{}\n",
            csv_escape(&c.id),
            csv_escape(&c.name),
            csv_escape(&c.email),
            csv_escape(c.phone.as_deref().unwrap_or("")),
            csv_escape(c.group_name.as_deref().unwrap_or("")),
        ));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn test_mail(id: &str) -> Mail {
        Mail {
            id: id.into(),
            from_field: "test@example.com".into(),
            to_field: "user@example.com".into(),
            subject_field: "Hello".into(),
            date: "2026-01-01".into(),
            ..Mail::default()
        }
    }

    #[test]
    fn test_csv_escape() {
        assert_eq!(csv_escape("hello"), "hello");
        assert_eq!(csv_escape("a,b"), "\"a,b\"");
        assert_eq!(csv_escape("a\"b"), "\"a\"\"b\"");
    }

    #[test]
    fn test_html_escape() {
        assert_eq!(html_escape("<b>"), "&lt;b&gt;");
        assert_eq!(html_escape("a&b"), "a&amp;b");
    }

    #[test]
    fn test_export_mails_csv() {
        let mails = vec![test_mail("1"), test_mail("2")];
        let csv = export_mails_csv(&mails);
        assert!(csv.contains("ID,Message-ID"));
        assert!(csv.contains("test@example.com"));
        let lines: Vec<&str> = csv.trim().lines().collect();
        assert_eq!(lines.len(), 3); // header + 2 rows
    }

    #[test]
    fn test_export_mails_html() {
        let mails = vec![test_mail("1")];
        let html = export_mails_html(&mails);
        assert!(html.contains("<!DOCTYPE html>"));
        assert!(html.contains("test@example.com"));
        assert!(html.contains("共 1 封邮件"));
    }

    #[test]
    fn test_export_mails_json() {
        let mails = vec![test_mail("1")];
        let json = export_mails_json(&mails).unwrap();
        assert!(json.contains("\"from\""));
        assert!(json.contains("test@example.com"));
    }

    #[test]
    fn test_export_contacts_vcf() {
        let contacts = vec![Contact {
            id: "c1".into(),
            name: "张三".into(),
            email: "zhang@example.com".into(),
            phone: Some("13800138000".into()),
            group_name: Some("工作".into()),
            avatar_url: None,
        }];
        let vcf = export_contacts_vcf(&contacts);
        assert!(vcf.contains("BEGIN:VCARD"));
        assert!(vcf.contains("FN:张三"));
        assert!(vcf.contains("EMAIL:zhang@example.com"));
        assert!(vcf.contains("TEL:13800138000"));
        assert!(vcf.contains("END:VCARD"));
    }

    #[test]
    fn test_export_contacts_csv() {
        let contacts = vec![Contact {
            id: "c1".into(),
            name: "Test".into(),
            email: "t@e.com".into(),
            phone: None,
            group_name: None,
            avatar_url: None,
        }];
        let csv = export_contacts_csv(&contacts);
        assert!(csv.contains("ID,Name,Email"));
        assert!(csv.contains("t@e.com"));
    }

    #[test]
    fn test_vcard_n() {
        assert_eq!(vcard_n("张 三"), "三;张;;");
        assert_eq!(vcard_n("Alice"), "Alice;;;");
    }
}
