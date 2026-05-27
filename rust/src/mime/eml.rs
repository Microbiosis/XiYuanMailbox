// mime/eml.rs — 基于 mail-parser crate 的 EML 解析器
// 暴露为 ext.mime.parse_eml()
//
// V3.5.2: 用 mail-parser 替代自写解析器，获得完整的 RFC 5322/2045/2231 支持，
// 包括 charset 转换、地址解析、Content-ID、嵌套 multipart 递归等。

use mail_parser::{MessageParser, MimeHeaders, HeaderValue, Message};
use mlua::{Lua, Result as LuaResult, Table, Value};

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

/// 解析原始 EML 字节 → mail-parser Message
pub fn parse_eml_raw(raw: &[u8]) -> Result<Message<'_>, String> {
    MessageParser::default()
        .parse(raw)
        .ok_or_else(|| "EML 解析失败".to_string())
}

// ═══════════════════════════════════════
// Lua 绑定
// ═══════════════════════════════════════

/// 将 mail-parser HeaderValue 转为 Lua 字符串
fn header_to_string(h: &HeaderValue) -> Option<String> {
    match h {
        HeaderValue::Text(s) => Some(s.to_string()),
        HeaderValue::TextList(v) => Some(v.iter().map(|s| s.as_ref()).collect::<Vec<_>>().join(", ")),
        HeaderValue::Address(a) => {
            let name = a.name.as_deref().unwrap_or("");
            let addr = a.address.as_deref().unwrap_or("");
            if name.is_empty() {
                Some(addr.to_string())
            } else {
                Some(format!("{} <{}>", name, addr))
            }
        }
        HeaderValue::AddressList(v) => {
            let parts: Vec<String> = v.iter().filter_map(|a| {
                let name = a.name.as_deref().unwrap_or("");
                let addr = a.address.as_deref().unwrap_or("");
                if name.is_empty() {
                    Some(addr.to_string())
                } else {
                    Some(format!("{} <{}>", name, addr))
                }
            }).collect();
            if parts.is_empty() { None } else { Some(parts.join(", ")) }
        }
        HeaderValue::DateTime(dt) => Some(dt.to_rfc3339()),
        HeaderValue::ContentType(ct) => {
            let t = ct.ctype().as_deref().unwrap_or("text");
            let s = ct.subtype().as_deref().unwrap_or("plain");
            Some(format!("{}/{}", t, s))
        }
        _ => None,
    }
}

/// 将 mail-parser 地址转为结构化 Lua table
fn address_to_table(lua: &Lua, addr: &mail_parser::Addr) -> LuaResult<Table> {
    let t = lua.create_table()?;
    if let Some(ref name) = addr.name {
        t.set("name", name.as_ref())?;
    }
    if let Some(ref address) = addr.address {
        t.set("address", address.as_ref())?;
    }
    Ok(t)
}

/// 递归将 mail-parser 的 MIME 部件写入 Lua table
fn write_part(lua: &Lua, msg: &Message, part_idx: usize, out: &Table, att_counter: &mut i64) -> LuaResult<()> {
    let part = match msg.parts.get(part_idx) {
        Some(p) => p,
        None => return Ok(()),
    };

    let ct = part.content_type();
    let mime_type = ct.ctype().as_deref().unwrap_or("text");
    let subtype = ct.subtype().as_deref().unwrap_or("plain");

    // 构建 part table
    let part_tbl = lua.create_table()?;
    part_tbl.set("type", mime_type)?;
    part_tbl.set("subtype", subtype)?;

    if let Some(enc) = part.encoding() {
        part_tbl.set("encoding", enc)?;
    }

    // Content-Disposition
    let is_attachment = part.is_attachment();
    let is_inline = part.is_message() || part.is_text() || part.is_model() || mime_type == "multipart";
    if is_attachment {
        part_tbl.set("disposition", "attachment")?;
    } else if !is_inline {
        part_tbl.set("disposition", "inline")?;
    }

    // 文件名
    if let Some(filename) = part.attachment_name() {
        part_tbl.set("filename", filename)?;
    }

    // Content-ID
    if let HeaderValue::Text(cid) = part.headers.content_id() {
        part_tbl.set("content_id", cid.as_ref())?;
    }

    // 内容：text/html → msg.text / msg.html；其余 → attachments
    if mime_type == "multipart" {
        // multipart: 递归子部件
        let children = lua.create_table()?;
        let mut child_idx = 1i64;
        for i in 0..msg.parts.len() {
            if msg.parts[i].parent_id() == Some(part_idx) {
                let child_tbl = lua.create_table()?;
                write_part(lua, msg, i, &child_tbl, att_counter)?;
                children.set(child_idx, child_tbl)?;
                child_idx += 1;
            }
        }
        part_tbl.set("parts", children)?;
    } else if mime_type == "text" && subtype == "plain" {
        if let Some(text) = part.text_contents() {
            out.set("text", text)?;
            part_tbl.set("content", text)?;
        }
    } else if mime_type == "text" && subtype == "html" {
        if let Some(html) = part.text_contents() {
            out.set("html", html)?;
            part_tbl.set("content", html)?;
        }
    } else if let Some(body) = part.body() {
        // application/*, image/*, etc → attachments
        let content = String::from_utf8_lossy(body).to_string();
        part_tbl.set("raw_content", &content)?;
        *att_counter += 1;
        let atts: Option<Table> = out.get("attachments")?;
        let atts = atts.unwrap_or_else(|| lua.create_table().unwrap());
        atts.set(*att_counter, part_tbl.clone())?;
        out.set("attachments", atts)?;
    }

    Ok(())
}

/// ext.mime.parse_eml(raw) → Lua table
///
/// 返回结构:
/// - from, to, cc, bcc, subject, date, message_id, reply_to: String
/// - headers: {{key, value}, ...}
/// - text: String (纯文本正文)
/// - html: String (HTML 正文)
/// - attachments: {{filename, content_type, content_id, raw_content}, ...}
/// - parts: 递归 MIME 部件树
fn parse_eml(lua: &Lua, raw: Option<mlua::String>) -> LuaResult<Value> {
    let raw_bytes = match raw {
        Some(ref s) => s.as_bytes().to_vec(),
        _ => {
            let msg = lua.create_table()?;
            msg.set("headers", lua.create_table()?)?;
            msg.set("text", "")?;
            msg.set("html", "")?;
            msg.set("attachments", lua.create_table()?)?;
            return Ok(Value::Table(msg));
        }
    };

    let message = parse_eml_raw(&raw_bytes).map_err(mlua::Error::external)?;

    let msg = lua.create_table()?;

    // 基本头部
    if let Some(from) = header_to_string(message.from()) {
        msg.set("from", from)?;
    }
    if let Some(to) = header_to_string(message.to()) {
        msg.set("to", to)?;
    }
    if let Some(cc) = header_to_string(message.cc()) {
        msg.set("cc", cc)?;
    }
    if let Some(bcc) = header_to_string(message.bcc()) {
        msg.set("bcc", bcc)?;
    }
    if let Some(subject) = message.subject() {
        msg.set("subject", subject)?;
    }
    if let Some(date) = message.date() {
        msg.set("date", date.to_rfc3339())?;
    }
    if let Some(message_id) = message.message_id() {
        msg.set("message_id", message_id)?;
    }
    if let HeaderValue::TextList(ref refs) = message.references() {
        let refs_str = refs.iter().map(|s| s.as_ref()).collect::<Vec<_>>().join(", ");
        msg.set("references", refs_str)?;
    }
    if let HeaderValue::Text(id) = message.in_reply_to() {
        msg.set("in_reply_to", id.as_ref())?;
    }

    // 地址结构化
    let from_list = lua.create_table()?;
    if let HeaderValue::AddressList(addrs) = message.from() {
        for (i, addr) in addrs.iter().enumerate() {
            from_list.set(i as i64 + 1, address_to_table(lua, addr)?)?;
        }
    }
    msg.set("from_list", from_list)?;

    let to_list = lua.create_table()?;
    if let HeaderValue::AddressList(addrs) = message.to() {
        for (i, addr) in addrs.iter().enumerate() {
            to_list.set(i as i64 + 1, address_to_table(lua, addr)?)?;
        }
    }
    msg.set("to_list", to_list)?;

    // 所有原始 headers
    let headers = lua.create_table()?;
    for (i, header) in message.headers().iter().enumerate() {
        let h = lua.create_table()?;
        h.set("key", header.name().to_string())?;
        if let Some(val) = header_to_string(&header.value) {
            h.set("value", val)?;
        }
        headers.set(i as i64 + 1, h)?;
    }
    msg.set("headers", headers)?;

    // 正文和附件
    let attachments = lua.create_table()?;
    msg.set("attachments", attachments)?;
    let mut att_counter: i64 = 0;

    // 遍历顶层部件
    for i in 0..message.parts.len() {
        if message.parts[i].parent_id().is_none() || message.parts[i].parent_id() == Some(0) {
            let part_tbl = lua.create_table()?;
            write_part(lua, &message, i, &msg, &mutatt_counter)?;
        }
    }

    // 便捷字段：text / html 如果上面没设置，尝试从顶层获取
    if msg.get::<String>("text").is_err() {
        if let Some(text) = message.text_bodies(0).next() {
            msg.set("text", text)?;
        }
    }
    if msg.get::<String>("html").is_err() {
        if let Some(html) = message.html_bodies(0).next() {
            msg.set("html", html)?;
        }
    }

    Ok(Value::Table(msg))
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("parse_eml", lua.create_function(parse_eml)?)?;
    Ok(m)
}
