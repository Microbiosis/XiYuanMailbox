// export/mod.rs — 多格式邮件导出 (Lua ext.export.*)
// V3.5.2: 替代 Lua XiYuanExporter.lua (611行)

use mlua::{Lua, Result as LuaResult, Table, Value};

/// 导出为 EML（单文件 RFC 5322 格式）
fn export_eml(lua: &Lua, (mails, _options): (Table, Option<Table>)) -> LuaResult<Value> {
    let mut output = String::new();
    for i in 1i64.. {
        let mail: Option<Table> = mails.get(i)?;
        match mail {
            Some(m) => {
                // 使用 ext.mime.build_simple_mail 或直接构建 headers+body
                let headers = [
                    fmt_header(&m, "from", "From"),
                    fmt_header(&m, "to", "To"),
                    fmt_header(&m, "cc", "Cc"),
                    fmt_header(&m, "subject", "Subject"),
                    fmt_header(&m, "date", "Date"),
                    fmt_header(&m, "message_id", "Message-ID"),
                ];
                for h in headers.iter().filter_map(|x| x.as_deref()) {
                    output.push_str(h);
                    output.push_str("\r\n");
                }
                output.push_str("\r\n");
                let body: String = m.get("body").unwrap_or_default();
                output.push_str(&body);
                output.push_str("\r\n");
            }
            None => break,
        }
    }
    Ok(Value::String(lua.create_string(&output)?))
}

fn fmt_header(mail: &Table, field: &str, header_name: &str) -> Option<String> {
    let val: Option<String> = mail.get(field).ok().flatten();
    val.map(|v| format!("{}: {}", header_name, v))
}

/// 导出为 MBOX（Unix MBOX 格式）
fn export_mbox(lua: &Lua, (mails, _options): (Table, Option<Table>)) -> LuaResult<Value> {
    let mut output = String::new();
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64;
    for i in 1i64.. {
        let mail: Option<Table> = mails.get(i)?;
        match mail {
            Some(m) => {
                let from: String = m.get("from").unwrap_or_else(|_| "unknown@localhost".to_string());
                // mboxrd 格式转义
                let body: String = m.get("body").unwrap_or_default();
                let escaped_body = body
                    .lines()
                    .map(|line| if line.starts_with("From ") { format!(">{}", line) } else { line.to_string() })
                    .collect::<Vec<_>>()
                    .join("\n");
                output.push_str(&format!("From {} {}\n", from, now));
                let headers = [
                    ("From", "from"), ("To", "to"), ("Cc", "cc"),
                    ("Subject", "subject"), ("Date", "date"),
                    ("Message-ID", "message_id"),
                ];
                for (header_name, field) in &headers {
                    if let Some(val) = fmt_header(&m, field, header_name) {
                        output.push_str(&val);
                        output.push('\n');
                    }
                }
                output.push('\n');
                output.push_str(&escaped_body);
                output.push_str("\n\n");
            }
            None => break,
        }
    }
    Ok(Value::String(lua.create_string(&output)?))
}

/// 导出为 JSON（邮件数组）
fn export_json(lua: &Lua, (mails, _options): (Table, Option<Table>)) -> LuaResult<Value> {
    let arr = lua.create_table()?;
    let mut idx = 1i64;
    for i in 1i64.. {
        let mail: Option<Table> = mails.get(i)?;
        match mail {
            Some(m) => {
                let item = lua.create_table()?;
                copy_field(&m, &item, "from")?;
                copy_field(&m, &item, "to")?;
                copy_field(&m, &item, "cc")?;
                copy_field(&m, &item, "subject")?;
                copy_field(&m, &item, "date")?;
                copy_field(&m, &item, "body")?;
                copy_field(&m, &item, "id")?;
                arr.set(idx, item)?;
                idx += 1;
            }
            None => break,
        }
    }
    let json_str = serde_json::to_string(&lua_table_to_value(lua, &arr)?)
        .map_err(|e| mlua::Error::external(format!("json: {e}")))?;
    Ok(Value::String(lua.create_string(&json_str)?))
}

fn copy_field(src: &Table, dst: &Table, field: &str) -> LuaResult<()> {
    let val: Option<Value> = src.get(field).ok().flatten();
    if let Some(v) = val {
        dst.set(field, v)?;
    }
    Ok(())
}

/// 简单 Lua table → serde_json::Value
fn lua_table_to_value(lua: &Lua, tbl: &Table) -> LuaResult<serde_json::Value> {
    let len = tbl.len().unwrap_or(0);
    if len > 0 {
        let mut arr = Vec::new();
        for i in 1i64..=len {
            let v: Value = tbl.get(i)?;
            arr.push(lua_value_to_json(lua, &v)?);
        }
        Ok(serde_json::Value::Array(arr))
    } else {
        let mut obj = serde_json::Map::new();
        for pair in tbl.pairs::<String, Value>() {
            let (k, v) = pair.map_err(|e| mlua::Error::external(format!("pair: {e}")))?;
            obj.insert(k, lua_value_to_json(lua, &v)?);
        }
        Ok(serde_json::Value::Object(obj))
    }
}

fn lua_value_to_json(_lua: &Lua, v: &Value) -> LuaResult<serde_json::Value> {
    match v {
        Value::Nil => Ok(serde_json::Value::Null),
        Value::Boolean(b) => Ok(serde_json::Value::Bool(*b)),
        Value::Integer(n) => Ok(serde_json::Value::Number((*n).into())),
        Value::Number(n) => {
            let s = n.to_string();
            if let Ok(f) = s.parse::<f64>() {
                serde_json::Number::from_f64(f)
                    .map(serde_json::Value::Number)
                    .ok_or_else(|| mlua::Error::external("invalid number"))
            } else {
                Ok(serde_json::Value::Null)
            }
        }
        Value::String(s) => Ok(serde_json::Value::String(s.to_str()?.to_string())),
        Value::Table(t) => lua_table_to_value(_lua, t),
        _ => Ok(serde_json::Value::Null),
    }
}

/// 导出为 CSV（逗号分隔值）
fn export_csv(lua: &Lua, (mails, _options): (Table, Option<Table>)) -> LuaResult<Value> {
    let fields = ["from", "to", "subject", "date", "body"];
    let mut output = String::from("from,to,subject,date,body\n");
    for i in 1i64.. {
        let mail: Option<Table> = mails.get(i)?;
        match mail {
            Some(m) => {
                let row: Vec<String> = fields
                    .iter()
                    .map(|f| {
                        let val: String = m.get(*f).unwrap_or_default();
                        csv_escape(&val)
                    })
                    .collect();
                output.push_str(&row.join(","));
                output.push('\n');
            }
            None => break,
        }
    }
    Ok(Value::String(lua.create_string(&output)?))
}

fn csv_escape(s: &str) -> String {
    if s.contains(',') || s.contains('"') || s.contains('\n') {
        format!("\"{}\"", s.replace('"', "\"\""))
    } else {
        s.to_string()
    }
}

/// 导出为 VCF（vCard 4.0 联系人格式）
fn export_vcf(lua: &Lua, (contacts, _options): (Table, Option<Table>)) -> LuaResult<Value> {
    let mut output = String::new();
    for i in 1i64.. {
        let contact: Option<Table> = contacts.get(i)?;
        match contact {
            Some(c) => {
                output.push_str("BEGIN:VCARD\r\n");
                output.push_str("VERSION:4.0\r\n");
                let name: String = c.get("name").unwrap_or_default();
                let email: String = c.get("email").unwrap_or_default();
                let phone: String = c.get("phone").unwrap_or_default();
                let org: String = c.get("organization").unwrap_or_default();
                if !name.is_empty() {
                    output.push_str(&format!("FN:{name}\r\n"));
                }
                if !email.is_empty() {
                    output.push_str(&format!("EMAIL:{email}\r\n"));
                }
                if !phone.is_empty() {
                    output.push_str(&format!("TEL:{phone}\r\n"));
                }
                if !org.is_empty() {
                    output.push_str(&format!("ORG:{org}\r\n"));
                }
                output.push_str("END:VCARD\r\n");
            }
            None => break,
        }
    }
    Ok(Value::String(lua.create_string(&output)?))
}

/// 导出为 ICS（iCalendar 2.0 事件格式）
fn export_ics(lua: &Lua, (events, _options): (Table, Option<Table>)) -> LuaResult<Value> {
    let mut output = String::new();
    output.push_str("BEGIN:VCALENDAR\r\n");
    output.push_str("VERSION:2.0\r\n");
    output.push_str("PRODID:-//XiYuanMailbox//v3.5//CN\r\n");
    for i in 1i64.. {
        let event: Option<Table> = events.get(i)?;
        match event {
            Some(e) => {
                output.push_str("BEGIN:VEVENT\r\n");
                let summary: String = e.get("summary").unwrap_or_default();
                let dtstart: String = e.get("dtstart").unwrap_or_default();
                let dtend: String = e.get("dtend").unwrap_or_default();
                let location: String = e.get("location").unwrap_or_default();
                let description: String = e.get("description").unwrap_or_default();
                if !summary.is_empty() {
                    output.push_str(&format!("SUMMARY:{summary}\r\n"));
                }
                if !dtstart.is_empty() {
                    output.push_str(&format!("DTSTART:{dtstart}\r\n"));
                }
                if !dtend.is_empty() {
                    output.push_str(&format!("DTEND:{dtend}\r\n"));
                }
                if !location.is_empty() {
                    output.push_str(&format!("LOCATION:{location}\r\n"));
                }
                if !description.is_empty() {
                    output.push_str(&format!("DESCRIPTION:{description}\r\n"));
                }
                output.push_str("END:VEVENT\r\n");
            }
            None => break,
        }
    }
    output.push_str("END:VCALENDAR\r\n");
    Ok(Value::String(lua.create_string(&output)?))
}

/// 导出为 HTML（邮件可视化格式）
fn export_html(lua: &Lua, (mails, _options): (Table, Option<Table>)) -> LuaResult<Value> {
    let mut output = String::new();
    output.push_str("<!DOCTYPE html><html><head><meta charset=\"utf-8\">");
    output.push_str("<style>body{font-family:sans-serif;max-width:800px;margin:0 auto;padding:20px}");
    output.push_str(".mail{border:1px solid #ddd;border-radius:8px;padding:16px;margin:12px 0}");
    output.push_str(".meta{color:#666;font-size:0.9em;margin-bottom:8px}");
    output.push_str(".body{white-space:pre-wrap}</style></head><body>");
    for i in 1i64.. {
        let mail: Option<Table> = mails.get(i)?;
        match mail {
            Some(m) => {
                let from: String = m.get("from").unwrap_or_default();
                let to: String = m.get("to").unwrap_or_default();
                let subject: String = m.get("subject").unwrap_or_default();
                let date: String = m.get("date").unwrap_or_default();
                let body: String = m.get("body").unwrap_or_default();
                output.push_str("<div class=\"mail\">");
                output.push_str(&format!("<h3>{}</h3>", html_escape(&subject)));
                output.push_str(&format!("<div class=\"meta\">From: {} | To: {} | {}</div>",
                    html_escape(&from), html_escape(&to), html_escape(&date)));
                output.push_str(&format!("<div class=\"body\">{}</div>", html_escape(&body)));
                output.push_str("</div>");
            }
            None => break,
        }
    }
    output.push_str("</body></html>");
    Ok(Value::String(lua.create_string(&output)?))
}

fn html_escape(s: &str) -> String {
    s.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
}

/// 便捷导出函数（自动检测格式）
fn export(lua: &Lua, (mails, format, options): (Table, String, Option<Table>)) -> LuaResult<Value> {
    match format.as_str() {
        "eml" => export_eml(lua, (mails, options)),
        "mbox" => export_mbox(lua, (mails, options)),
        "json" => export_json(lua, (mails, options)),
        "csv" => export_csv(lua, (mails, options)),
        "vcf" => export_vcf(lua, (mails, options)),
        "ics" => export_ics(lua, (mails, options)),
        "html" => export_html(lua, (mails, options)),
        other => Err(mlua::Error::external(format!("不支持的导出格式: {other}"))),
    }
}

/// 导出到文件
fn export_to_file(lua: &Lua, (mails, format, path, options): (Table, String, String, Option<Table>)) -> LuaResult<Value> {
    let Value::String(content) = export(lua, (mails, format, options))? else {
        return Ok(Value::Boolean(false));
    };
    let s = content.to_str()?.to_string();
    std::fs::write(&path, &s)
        .map_err(|e| mlua::Error::external(format!("write {path}: {e}")))?;
    Ok(Value::Boolean(true))
}

// ═══════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("export_eml", lua.create_function(export_eml)?)?;
    m.set("export_mbox", lua.create_function(export_mbox)?)?;
    m.set("export_json", lua.create_function(export_json)?)?;
    m.set("export_csv", lua.create_function(export_csv)?)?;
    m.set("export_vcf", lua.create_function(export_vcf)?)?;
    m.set("export_ics", lua.create_function(export_ics)?)?;
    m.set("export_html", lua.create_function(export_html)?)?;
    m.set("export", lua.create_function(export)?)?;
    m.set("export_to_file", lua.create_function(export_to_file)?)?;
    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    #[test]
    fn export_eml_single() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("exp", m).unwrap();
        lua.load(r#"
            local mails = {{from="a@b.com", to="c@d.com", subject="Hi", body="Hello"}}
            local result = exp.export_eml(mails)
            assert(string.find(result, "From: a@b.com") ~= nil)
            assert(string.find(result, "Subject: Hi") ~= nil)
            assert(string.find(result, "Hello") ~= nil)
        "#).exec().unwrap();
    }

    #[test]
    fn export_mbox_format() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("exp", m).unwrap();
        lua.load(r#"
            local mails = {{from="x@y.com", subject="T", body="B"}}
            local result = exp.export_mbox(mails)
            assert(string.find(result, "From x@y.com") ~= nil)
            assert(string.find(result, "Subject: T") ~= nil)
        "#).exec().unwrap();
    }

    #[test]
    fn export_csv_escape() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("exp", m).unwrap();
        lua.load(r#"
            local mails = {{from="a@b.com", to="c@d.com", subject="Hello, World", date="", body=""}}
            local result = exp.export_csv(mails)
            assert(string.find(result, "from,to,subject,date,body") ~= nil)
            assert(string.find(result, 'Hello, World') ~= nil)
        "#).exec().unwrap();
    }

    #[test]
    fn export_vcf_basic() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("exp", m).unwrap();
        lua.load(r#"
            local contacts = {{name="Alice", email="alice@example.com", phone="+8613800000000"}}
            local result = exp.export_vcf(contacts)
            assert(string.find(result, "BEGIN:VCARD") ~= nil)
            assert(string.find(result, "FN:Alice") ~= nil)
            assert(string.find(result, "EMAIL:alice@example.com") ~= nil)
            assert(string.find(result, "END:VCARD") ~= nil)
        "#).exec().unwrap();
    }

    #[test]
    fn export_ics_basic() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("exp", m).unwrap();
        lua.load(r#"
            local events = {{summary="Meeting", dtstart="20240115T100000Z", dtend="20240115T110000Z", location="Office"}}
            local result = exp.export_ics(events)
            assert(string.find(result, "BEGIN:VCALENDAR") ~= nil)
            assert(string.find(result, "SUMMARY:Meeting") ~= nil)
            assert(string.find(result, "END:VCALENDAR") ~= nil)
        "#).exec().unwrap();
    }

    #[test]
    fn export_html_basic() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("exp", m).unwrap();
        lua.load(r#"
            local mails = {{from="a@b.com", to="c@d.com", subject="Test", body="Hello <world>"}}
            local result = exp.export_html(mails)
            assert(string.find(result, "<!DOCTYPE html") ~= nil)
            assert(string.find(result, "Test") ~= nil)
            assert(string.find(result, "&lt;world&gt;") ~= nil)
        "#).exec().unwrap();
    }

    #[test]
    fn export_format_dispatch() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("exp", m).unwrap();
        lua.load(r#"
            local mails = {{from="a@b.com", subject="T", body="B"}}
            assert(exp.export(mails, "html") ~= nil)
            assert(exp.export(mails, "vcf") ~= nil)
            assert(exp.export(mails, "ics") ~= nil)
            local ok, err = pcall(function() exp.export(mails, "bad") end)
            assert(not ok)
        "#).exec().unwrap();
    }
}
