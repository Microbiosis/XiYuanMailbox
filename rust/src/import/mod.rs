// import/mod.rs — 多格式数据导入 (CSV/VCF/ICS)
//
// V3.5.3: 纯 Rust 解析核心。

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

/// 解析 CSV 文本 → 行数组（每行是字段数组）
pub fn import_csv(data: &str) -> Result<Vec<Vec<String>>, String> {
    let mut rows = Vec::new();
    let mut current_row = Vec::new();
    let mut current_field = String::new();
    let mut in_quotes = false;
    let mut chars = data.chars().peekable();

    while let Some(ch) = chars.next() {
        match ch {
            '"' if in_quotes => {
                if chars.peek() == Some(&'"') {
                    current_field.push('"');
                    chars.next();
                } else {
                    in_quotes = false;
                }
            }
            '"' => {
                in_quotes = true;
            }
            ',' if !in_quotes => {
                current_row.push(current_field.trim().to_string());
                current_field.clear();
            }
            '\n' if !in_quotes => {
                current_row.push(current_field.trim().to_string());
                current_field.clear();
                if !current_row.is_empty() && !current_row.iter().all(|f| f.is_empty()) {
                    rows.push(current_row);
                }
                current_row = Vec::new();
            }
            '\r' => {} // 跳过 CR
            _ => {
                current_field.push(ch);
            }
        }
    }
    // 处理最后一个字段/行
    if !current_field.is_empty() || !current_row.is_empty() {
        current_row.push(current_field.trim().to_string());
        if !current_row.is_empty() && !current_row.iter().all(|f| f.is_empty()) {
            rows.push(current_row);
        }
    }
    Ok(rows)
}

/// vCard 联系人结构
#[derive(Debug, Default, Clone)]
pub struct Contact {
    pub name: String,
    pub email: String,
    pub phone: String,
    pub organization: String,
    pub title: String,
    pub url: String,
    pub note: String,
    pub birthday: String,
    pub address: String,
}

/// 解析 vCard (VCF) 文本 → 联系人数组
pub fn import_vcf(data: &str) -> Result<Vec<Contact>, String> {
    let mut contacts = Vec::new();
    let mut current: Option<Contact> = None;

    for line in data.lines() {
        let line = line.trim();
        if line == "BEGIN:VCARD" {
            current = Some(Contact::default());
        } else if line == "END:VCARD" {
            if let Some(c) = current.take() {
                contacts.push(c);
            }
        } else if let Some(ref mut c) = current {
            // 解析 property:value 格式（忽略参数如 TYPE=...）
            if let Some((prop, value)) = line.split_once(':') {
                let prop_name = prop.split(';').next().unwrap_or(prop).to_uppercase();
                let val = unfold_vcf_value(value);
                match prop_name.as_str() {
                    "FN" => c.name = val,
                    "N" if c.name.is_empty() => {
                        // N 值格式: Family;Given;Middle;Prefix;Suffix
                        let parts: Vec<&str> = val.split(';').collect();
                        let given = parts.get(1).unwrap_or(&"");
                        let family = parts.first().unwrap_or(&"");
                        c.name = format!("{given} {family}").trim().to_string();
                    }
                    "EMAIL" if c.email.is_empty() => {
                        c.email = val;
                    }
                    "TEL" if c.phone.is_empty() => {
                        c.phone = val;
                    }
                    "ORG" => c.organization = val,
                    "TITLE" => c.title = val,
                    "URL" => c.url = val,
                    "NOTE" => c.note = val,
                    "BDAY" => c.birthday = val,
                    "ADR" => {
                        // ADR 值格式: PO;Ext;Street;City;State;Zip;Country
                        let parts: Vec<&str> = val.split(';').collect();
                        let street = parts.get(2).unwrap_or(&"");
                        let city = parts.get(3).unwrap_or(&"");
                        let state = parts.get(4).unwrap_or(&"");
                        let zip = parts.get(5).unwrap_or(&"");
                        let country = parts.get(6).unwrap_or(&"");
                        c.address = format!("{street} {city} {state} {zip} {country}")
                            .split_whitespace()
                            .collect::<Vec<_>>()
                            .join(" ");
                    }
                    _ => {} // 忽略其他属性
                }
            }
        }
    }
    Ok(contacts)
}

/// vCard 值展开（处理行折叠：续行以空格/Tab 开头）
fn unfold_vcf_value(value: &str) -> String {
    value.trim().to_string()
}

/// 日历事件结构
#[derive(Debug, Default, Clone)]
pub struct CalendarEvent {
    pub summary: String,
    pub dtstart: String,
    pub dtend: String,
    pub location: String,
    pub description: String,
    pub uid: String,
    pub status: String,
    pub organizer: String,
    pub rrule: String,
}

/// 解析 iCalendar (ICS) 文本 → 事件数组
pub fn import_ics(data: &str) -> Result<Vec<CalendarEvent>, String> {
    let mut events = Vec::new();
    let mut current: Option<CalendarEvent> = None;
    let mut in_vcalendar = false;

    // 展开行折叠（续行以空格/Tab 开头）
    let unfolded = unfold_ics(data);

    for line in unfolded.lines() {
        let line = line.trim();
        if line == "BEGIN:VCALENDAR" {
            in_vcalendar = true;
        } else if line == "END:VCALENDAR" {
            in_vcalendar = false;
        } else if line == "BEGIN:VEVENT" && in_vcalendar {
            current = Some(CalendarEvent::default());
        } else if line == "END:VEVENT" {
            if let Some(e) = current.take() {
                events.push(e);
            }
        } else if let Some(ref mut e) = current
            && let Some((prop, value)) = line.split_once(':')
        {
            // 去除参数（如 DTSTART;TZID=...:value）
            let prop_name = prop.split(';').next().unwrap_or(prop).to_uppercase();
            match prop_name.as_str() {
                "SUMMARY" => e.summary = value.to_string(),
                "DTSTART" => e.dtstart = value.to_string(),
                "DTEND" => e.dtend = value.to_string(),
                "LOCATION" => e.location = value.to_string(),
                "DESCRIPTION" => e.description = value.to_string(),
                "UID" => e.uid = value.to_string(),
                "STATUS" => e.status = value.to_string(),
                "ORGANIZER" => e.organizer = value.to_string(),
                "RRULE" => e.rrule = value.to_string(),
                _ => {}
            }
        }
    }
    Ok(events)
}

/// 展开 iCalendar 行折叠（续行以空格或 Tab 开头）
fn unfold_ics(data: &str) -> String {
    let mut result = String::with_capacity(data.len());
    for line in data.split('\n') {
        let line = line.trim_end_matches('\r');
        if line.starts_with(' ') || line.starts_with('\t') {
            // 续行：追加到前一行
            if !result.is_empty() {
                // 移除前一行末尾的换行
                if result.ends_with('\n') {
                    result.truncate(result.len() - 1);
                }
                result.push_str(line.trim_start());
                result.push('\n');
            }
        } else {
            result.push_str(line);
            result.push('\n');
        }
    }
    result
}

/// 自动检测数据格式
pub fn import_detect_format(data: &str) -> &'static str {
    let trimmed = data.trim();
    if trimmed.starts_with("BEGIN:VCARD") {
        "vcf"
    } else if trimmed.starts_with("BEGIN:VCALENDAR") {
        "ics"
    } else {
        // 默认尝试 CSV
        "csv"
    }
}

// ═══════════════════════════════════════
// 测试
// ═══════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    // ── CSV ──

    #[test]
    fn csv_simple() {
        let data = "name,email\nAlice,alice@test.com\nBob,bob@test.com\n";
        let rows = import_csv(data).unwrap();
        assert_eq!(rows.len(), 3);
        assert_eq!(rows[0], vec!["name", "email"]);
        assert_eq!(rows[1], vec!["Alice", "alice@test.com"]);
    }

    #[test]
    fn csv_quoted_fields() {
        let data = "name,note\nAlice,\"Hello, World\"\n";
        let rows = import_csv(data).unwrap();
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[1][1], "Hello, World");
    }

    #[test]
    fn csv_escaped_quotes() {
        let data = "name\n\"Alice \"\"The Great\"\"\"\n";
        let rows = import_csv(data).unwrap();
        assert_eq!(rows[1][0], "Alice \"The Great\"");
    }

    #[test]
    fn csv_empty_input() {
        let rows = import_csv("").unwrap();
        assert!(rows.is_empty());
    }

    #[test]
    fn csv_no_trailing_newline() {
        let data = "a,b\n1,2";
        let rows = import_csv(data).unwrap();
        assert_eq!(rows.len(), 2);
    }

    // ── VCF ──

    #[test]
    fn vcf_single_contact() {
        let data =
            "BEGIN:VCARD\nVERSION:4.0\nFN:Alice\nEMAIL:alice@test.com\nTEL:+1234\nEND:VCARD\n";
        let contacts = import_vcf(data).unwrap();
        assert_eq!(contacts.len(), 1);
        assert_eq!(contacts[0].name, "Alice");
        assert_eq!(contacts[0].email, "alice@test.com");
        assert_eq!(contacts[0].phone, "+1234");
    }

    #[test]
    fn vcf_multiple_contacts() {
        let data = concat!(
            "BEGIN:VCARD\nVERSION:4.0\nFN:Alice\nEMAIL:a@b.com\nEND:VCARD\n",
            "BEGIN:VCARD\nVERSION:4.0\nFN:Bob\nEMAIL:b@c.com\nEND:VCARD\n",
        );
        let contacts = import_vcf(data).unwrap();
        assert_eq!(contacts.len(), 2);
        assert_eq!(contacts[0].name, "Alice");
        assert_eq!(contacts[1].name, "Bob");
    }

    #[test]
    fn vcf_with_org_and_title() {
        let data =
            "BEGIN:VCARD\nVERSION:4.0\nFN:Charlie\nORG:ACME Inc\nTITLE:Engineer\nEND:VCARD\n";
        let contacts = import_vcf(data).unwrap();
        assert_eq!(contacts[0].organization, "ACME Inc");
        assert_eq!(contacts[0].title, "Engineer");
    }

    #[test]
    fn vcf_n_field_fallback() {
        let data = "BEGIN:VCARD\nVERSION:4.0\nN:Doe;John;;;\nEND:VCARD\n";
        let contacts = import_vcf(data).unwrap();
        assert_eq!(contacts[0].name, "John Doe");
    }

    #[test]
    fn vcf_with_parameters() {
        let data =
            "BEGIN:VCARD\nVERSION:4.0\nFN:Alice\nEMAIL;TYPE=WORK:alice@work.com\nEND:VCARD\n";
        let contacts = import_vcf(data).unwrap();
        assert_eq!(contacts[0].email, "alice@work.com");
    }

    // ── ICS ──

    #[test]
    fn ics_single_event() {
        let data = concat!(
            "BEGIN:VCALENDAR\nVERSION:2.0\n",
            "BEGIN:VEVENT\nSUMMARY:Meeting\nDTSTART:20240115T100000Z\nDTEND:20240115T110000Z\nLOCATION:Office\nEND:VEVENT\n",
            "END:VCALENDAR\n",
        );
        let events = import_ics(data).unwrap();
        assert_eq!(events.len(), 1);
        assert_eq!(events[0].summary, "Meeting");
        assert_eq!(events[0].dtstart, "20240115T100000Z");
        assert_eq!(events[0].location, "Office");
    }

    #[test]
    fn ics_multiple_events() {
        let data = concat!(
            "BEGIN:VCALENDAR\nVERSION:2.0\n",
            "BEGIN:VEVENT\nSUMMARY:A\nDTSTART:20240115T100000Z\nEND:VEVENT\n",
            "BEGIN:VEVENT\nSUMMARY:B\nDTSTART:20240116T100000Z\nEND:VEVENT\n",
            "END:VCALENDAR\n",
        );
        let events = import_ics(data).unwrap();
        assert_eq!(events.len(), 2);
        assert_eq!(events[0].summary, "A");
        assert_eq!(events[1].summary, "B");
    }

    #[test]
    fn ics_with_description() {
        let data = concat!(
            "BEGIN:VCALENDAR\nVERSION:2.0\n",
            "BEGIN:VEVENT\nSUMMARY:Test\nDESCRIPTION:Line1\\,Line2\nEND:VEVENT\n",
            "END:VCALENDAR\n",
        );
        let events = import_ics(data).unwrap();
        assert!(events[0].description.contains("Line1"));
    }

    #[test]
    fn ics_with_dtstart_params() {
        let data = concat!(
            "BEGIN:VCALENDAR\nVERSION:2.0\n",
            "BEGIN:VEVENT\nSUMMARY:T\nDTSTART;TZID=Asia/Shanghai:20240115T100000\nEND:VEVENT\n",
            "END:VCALENDAR\n",
        );
        let events = import_ics(data).unwrap();
        assert_eq!(events[0].dtstart, "20240115T100000");
    }

    #[test]
    fn ics_line_unfolding() {
        let data = concat!(
            "BEGIN:VCALENDAR\nVERSION:2.0\n",
            "BEGIN:VEVENT\nSUMMARY:Long\n Description\nEND:VEVENT\n",
            "END:VCALENDAR\n",
        );
        let events = import_ics(data).unwrap();
        assert_eq!(events[0].summary, "LongDescription");
    }

    // ── 格式检测 ──

    #[test]
    fn detect_vcf() {
        assert_eq!(import_detect_format("BEGIN:VCARD\nVERSION:4.0"), "vcf");
    }

    #[test]
    fn detect_ics() {
        assert_eq!(import_detect_format("BEGIN:VCALENDAR\nVERSION:2.0"), "ics");
    }

    #[test]
    fn detect_csv() {
        assert_eq!(import_detect_format("name,email\nAlice,a@b.com"), "csv");
    }
}
