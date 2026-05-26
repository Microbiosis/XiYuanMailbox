// mime/build.rs — MIME 消息组装
// 暴露为 ext.mime.*
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::time::{SystemTime, UNIX_EPOCH};

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn is_leap(y: i64) -> bool {
    (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0)
}

/// RFC 2822 日期格式化
pub fn mime_format_date(timestamp: Option<i64>) -> String {
    let ts = timestamp.unwrap_or_else(|| {
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs() as i64
    });
    let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    let months = [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ];

    let secs_day = ts % 86400;
    let days_since_epoch = ts / 86400;
    let day_of_week = ((days_since_epoch + 4) % 7) as usize;
    let hour = (secs_day / 3600) as u32;
    let min = ((secs_day % 3600) / 60) as u32;
    let sec = (secs_day % 60) as u32;

    let mut y = 1970i64;
    let mut remaining = days_since_epoch;
    loop {
        let days_in_year = if is_leap(y) { 366 } else { 365 };
        if remaining < days_in_year {
            break;
        }
        remaining -= days_in_year;
        y += 1;
    }
    let month_lengths = if is_leap(y) {
        [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    } else {
        [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    };
    let mut m = 0usize;
    while m < 12 && remaining >= month_lengths[m] as i64 {
        remaining -= month_lengths[m] as i64;
        m += 1;
    }
    let d = remaining + 1;

    format!(
        "{}, {} {} {} {:02}:{:02}:{:02} +0000",
        days[day_of_week], d, months[m], y, hour, min, sec
    )
}

/// MIME 写入单个 part（纯 Rust）
pub fn mime_write_part(
    lines: &mut Vec<String>,
    boundary: &str,
    content_type: &str,
    charset: &str,
    content: &str,
    filename: Option<&str>,
) {
    lines.push(format!("--{boundary}"));
    lines.push(format!("Content-Type: {content_type}; charset={charset}"));
    if let Some(fn_) = filename {
        lines.push(format!(
            "Content-Disposition: attachment; filename=\"{fn_}\""
        ));
    }
    let encoding = if content.as_bytes().iter().any(|&b| !(32..=127).contains(&b)) {
        "base64"
    } else {
        "7bit"
    };
    lines.push(format!("Content-Transfer-Encoding: {encoding}"));
    lines.push(String::new());
    if encoding == "base64" {
        lines.push(crate::encoding::base64_encode(content.as_bytes()));
    } else {
        lines.push(content.to_string());
    }
    lines.push(String::new());
}

/// 格式化 content-type 字符串
pub fn mime_format_content_type(mime_type: &str, subtype: &str, params: &[(String, String)]) -> String {
    let mut result = format!("{mime_type}/{subtype}");
    for (k, v) in params {
        if v.contains(|c: char| !c.is_ascii_alphanumeric() && c != '-' && c != '_' && c != '.') {
            result.push_str(&format!("; {k}=\"{}\"", v.replace('"', "\\\"")));
        } else {
            result.push_str(&format!("; {k}={v}"));
        }
    }
    result
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

/// ext.mime.build(message) → MIME 字符串
fn build(lua: &Lua, message: Table) -> LuaResult<Value> {
    let mut lines: Vec<String> = Vec::new();

    // 构建 headers
    let headers: Option<Table> = message.get("headers")?;
    if let Some(ref h) = headers {
        for pair in h.pairs::<String, String>() {
            let (k, v) = pair?;
            lines.push(format!("{}: {}", k, v));
        }
    }

    // 添加基本 header（如果 message 是扁平的且 headers 中未包含）
    for key in &["from", "to", "cc", "subject", "date", "message-id"] {
        let val: Option<String> = message.get(*key)?;
        if let Some(v) = val {
            let header_key: String = match *key {
                "cc" => "Cc".to_string(),
                "message-id" => "Message-ID".to_string(),
                _ => {
                    let mut c = key.chars();
                    match c.next() {
                        None => String::new(),
                        Some(f) => {
                            let up: String = f.to_uppercase().collect();
                            up + c.as_str()
                        }
                    }
                }
            };
            if headers.as_ref().is_none_or(|h: &Table| {
                !h.contains_key(header_key.to_lowercase().as_str())
                    .unwrap_or(false)
            }) {
                lines.push(format!("{}: {}", header_key, v));
            }
        }
    }

    let parts: Option<Table> = message.get("parts")?;
    let has_parts = parts
        .as_ref()
        .is_some_and(|p: &Table| p.len().unwrap_or(0) > 0);
    let attachments: Option<Table> = message.get("attachments")?;
    let has_attachments = attachments
        .as_ref()
        .is_some_and(|a: &Table| a.len().unwrap_or(0) > 0);
    let is_multipart = has_parts || has_attachments;

    if is_multipart {
        let now_ns = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .subsec_nanos();
        let boundary = format!(
            "----=_Part_{:08x}{:08x}",
            (now_ns as u64 >> 16) as u32,
            { now_ns }
        );
        lines.push(format!(
            "Content-Type: multipart/mixed; boundary=\"{}\"",
            boundary
        ));
        lines.push(String::new());

        let text: Option<String> = message.get("text")?;
        let html: Option<String> = message.get("html")?;
        let charset: Option<String> = message.get("charset")?;
        let cs = charset.unwrap_or_else(|| "UTF-8".to_string());

        if let Some(ref html) = html {
            write_part(&mut lines, &boundary, "text/html", &cs, html, None)?;
        } else if let Some(ref text) = text {
            write_part(&mut lines, &boundary, "text/plain", &cs, text, None)?;
        }

        if let Some(parts) = parts {
            for i in 1i64.. {
                let part: Option<Table> = parts.get(i)?;
                if let Some(p) = part {
                    let ct_raw: Option<String> = p.get("content_type")?;
                    let content: Option<String> = p.get("content")?;
                    let filename: Option<String> = p.get("filename")?;
                    if let Some(content) = content {
                        write_part(
                            &mut lines,
                            &boundary,
                            ct_raw.as_deref().unwrap_or("application/octet-stream"),
                            &cs,
                            &content,
                            filename.as_deref(),
                        )?;
                    }
                } else {
                    break;
                }
            }
        }

        if let Some(atts) = attachments {
            for i in 1i64.. {
                let att: Option<Table> = atts.get(i)?;
                if let Some(a) = att {
                    let content: Option<String> = a.get("content")?;
                    let filename: Option<String> = a.get("filename")?;
                    let content_type: Option<String> = a.get("content_type")?;
                    if let Some(content) = content {
                        write_part(
                            &mut lines,
                            &boundary,
                            content_type
                                .as_deref()
                                .unwrap_or("application/octet-stream"),
                            &cs,
                            &content,
                            filename.as_deref(),
                        )?;
                    }
                } else {
                    break;
                }
            }
        }

        lines.push(format!("--{}--", boundary));
    } else {
        let text: Option<String> = message.get("text")?;
        let html: Option<String> = message.get("html")?;
        let charset: Option<String> = message.get("charset")?;
        let cs = charset.unwrap_or_else(|| "UTF-8".to_string());
        let content = html
            .as_ref()
            .or(text.as_ref())
            .map(|s| s.as_str())
            .unwrap_or("");
        let ct = if html.is_some() {
            "text/html"
        } else {
            "text/plain"
        };
        let encoding = if content.as_bytes().iter().any(|&b| !(32..=127).contains(&b)) {
            "base64"
        } else {
            "7bit"
        };
        lines.push(format!("Content-Type: {}; charset={}", ct, cs));
        lines.push(format!("Content-Transfer-Encoding: {}", encoding));
        lines.push(String::new());
        if encoding == "base64" {
            lines.push(crate::encoding::base64_encode(content.as_bytes()));
        } else {
            lines.push(content.to_string());
        }
    }

    Ok(Value::String(lua.create_string(lines.join("\r\n"))?))
}

fn write_part(
    lines: &mut Vec<String>,
    boundary: &str,
    content_type: &str,
    charset: &str,
    content: &str,
    filename: Option<&str>,
) -> LuaResult<()> {
    mime_write_part(lines, boundary, content_type, charset, content, filename);
    Ok(())
}

/// ext.mime.format_content_type(ct) → "type/subtype; param=value"
fn format_content_type(_lua: &Lua, ct: Table) -> LuaResult<Value> {
    let mime_type: String = ct.get("type").unwrap_or_else(|_| "text".to_string());
    let subtype: String = ct.get("subtype").unwrap_or_else(|_| "plain".to_string());
    let params: Option<Table> = ct.get("params")?;
    let mut param_vec = Vec::new();
    if let Some(p) = params {
        for pair in p.pairs::<String, String>() {
            let (k, v) = pair?;
            param_vec.push((k, v));
        }
    }
    Ok(Value::String(_lua.create_string(mime_format_content_type(&mime_type, &subtype, &param_vec))?))
}

/// ext.mime.format_date(timestamp) → RFC 2822 日期
fn format_date(lua: &Lua, timestamp: Option<i64>) -> LuaResult<Value> {
    Ok(Value::String(lua.create_string(mime_format_date(timestamp))?))
}

/// ext.mime.build_simple_mail(mail) — 便捷邮件构造
/// 输入: {from, to, subject, body, cc?, text?, html?, attachments?}
/// 输出: RFC 2822 MIME 字符串
fn build_simple_mail(lua: &Lua, mail: Table) -> LuaResult<Value> {
    let message = lua.create_table()?;
    let headers = lua.create_table()?;

    for key in &["from", "to", "subject", "cc", "date", "message_id"] {
        let val: Option<String> = mail.get(*key).ok().flatten();
        if let Some(v) = val {
            let hk = match *key {
                "message_id" => "Message-ID",
                _ => *key,
            };
            headers.set(hk, v)?;
        }
    }
    message.set("headers", headers)?;

    let body: Option<String> = mail.get("body").ok().flatten();
    let text: Option<String> = mail.get("text").ok().flatten();
    let html: Option<String> = mail.get("html").ok().flatten();
    if let Some(t) = text.or(body) {
        message.set("text", t)?;
    }
    if let Some(h) = html {
        message.set("html", h)?;
    }
    message.set("charset", "UTF-8")?;

    let attachments: Option<Table> = mail.get("attachments").ok().flatten();
    if let Some(atts) = attachments {
        message.set("attachments", atts)?;
    }

    build(lua, message)
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("build", lua.create_function(build)?)?;
    m.set("build_simple_mail", lua.create_function(build_simple_mail)?)?;
    m.set(
        "format_content_type",
        lua.create_function(format_content_type)?,
    )?;
    m.set("format_date", lua.create_function(format_date)?)?;
    Ok(m)
}
