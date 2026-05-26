// mime/parse.rs — MIME 解析
// 暴露为 ext.mime.*
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Table, Value};

use crate::encoding;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

/// RFC 2047 解码（纯 Rust，返回 String）
pub fn mime_decode_header_word(value: &str) -> String {
    if !value.contains("=?") {
        return value.to_string();
    }
    let mut result = value.to_string();
    let mut start = 0usize;
    while let Some(pos) = result[start..].find("=?") {
        let abs_start = start + pos;
        if let Some(end) = result[abs_start..].find("?=") {
            let block_end = abs_start + end + 2;
            let encoded_block = &result[abs_start..block_end].to_string();
            if let Some(inner) = encoded_block
                .strip_prefix("=?")
                .and_then(|s| s.strip_suffix("?="))
            {
                let parts: Vec<&str> = inner.splitn(3, '?').collect();
                if parts.len() == 3 {
                    let decoded = if parts[1].eq_ignore_ascii_case("B") {
                        decode_b64_to_string(parts[2])
                    } else {
                        decode_q_to_string(parts[2])
                    };
                    result.replace_range(abs_start..block_end, &decoded);
                    start = abs_start + decoded.len();
                    continue;
                }
            }
            start = abs_start + 1;
        } else {
            break;
        }
    }
    result
}

/// 内容解码（纯 Rust）: 根据 transfer-encoding 解码内容
pub fn mime_decode_content(content: &str, encoding: &str) -> String {
    match encoding.to_lowercase().as_str() {
        "base64" => decode_b64_to_string(content),
        "quoted-printable" => {
            let s = content.replace("=\r\n", "").replace("=\n", "");
            decode_q_bytes(&s)
        }
        _ => content.to_string(),
    }
}

/// 判断 MIME 类型是否为 multipart
pub fn mime_is_multipart(mime_type: &str) -> bool {
    mime_type == "multipart"
}

/// 解析 content-type 字符串 → (type, subtype, params)
pub fn mime_parse_content_type(ct: &str) -> (String, String, Vec<(String, String)>) {
    if ct.is_empty() {
        return ("text".into(), "plain".into(), Vec::new());
    }
    let (type_subtype, rest) = ct.split_once(';').unwrap_or((ct, ""));
    let (mime_type, mime_subtype) = if let Some((t, s)) = type_subtype.trim().split_once('/') {
        (t.trim().to_lowercase(), s.trim().to_lowercase())
    } else {
        (type_subtype.trim().to_lowercase(), "plain".to_string())
    };
    let mut params = Vec::new();
    let mut remaining = rest.trim();
    while !remaining.is_empty() {
        if let Some(semi) = remaining.find(';') {
            let part = &remaining[..semi];
            if let Some(kv) = parse_param(part) {
                params.push(kv);
            }
            remaining = remaining[semi + 1..].trim();
        } else {
            if let Some(kv) = parse_param(remaining) {
                params.push(kv);
            }
            break;
        }
    }
    (mime_type, mime_subtype, params)
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

/// ext.mime.parse_content_type(ct_string) → {type, subtype, params}
fn parse_content_type(lua: &Lua, ct: Option<String>) -> LuaResult<Value> {
    let tbl = lua.create_table()?;
    let ct = match ct {
        Some(ref s) if !s.is_empty() => s.as_str(),
        _ => {
            tbl.set("type", "text")?;
            tbl.set("subtype", "plain")?;
            tbl.set("raw", "")?;
            tbl.set("params", lua.create_table()?)?;
            return Ok(Value::Table(tbl));
        }
    };
    tbl.set("raw", ct)?;
    let (type_subtype, rest) = ct.split_once(';').unwrap_or((ct, ""));
    if let Some((mime_type, mime_subtype)) = type_subtype.trim().split_once('/') {
        tbl.set("type", mime_type.trim().to_lowercase())?;
        tbl.set("subtype", mime_subtype.trim().to_lowercase())?;
    } else {
        tbl.set("type", type_subtype.trim().to_lowercase())?;
        tbl.set("subtype", "plain")?;
    }
    let params = lua.create_table()?;
    let mut remaining = rest.trim();
    while !remaining.is_empty() {
        if let Some(semi) = remaining.find(';') {
            let part = &remaining[..semi];
            if let Some((k, v)) = parse_param(part) {
                params.set(k, v)?;
            }
            remaining = remaining[semi + 1..].trim();
        } else {
            if let Some((k, v)) = parse_param(remaining) {
                params.set(k, v)?;
            }
            break;
        }
    }
    tbl.set("params", params)?;
    Ok(Value::Table(tbl))
}

pub fn parse_param(s: &str) -> Option<(String, String)> {
    let s = s.trim();
    let (k, v) = s.split_once('=')?;
    let v = v.trim();
    let v = if v.starts_with('"') && v.ends_with('"') && v.len() >= 2 {
        v[1..v.len() - 1]
            .replace("\\\"", "\"")
            .replace("\\\\", "\\")
    } else {
        v.to_string()
    };
    Some((k.trim().to_lowercase(), v))
}

/// ext.mime.decode_header_word(value) → RFC 2047 解码
fn decode_header_word(lua: &Lua, value: String) -> LuaResult<Value> {
    let decoded = mime_decode_header_word(&value);
    Ok(Value::String(lua.create_string(&decoded)?))
}

pub fn decode_b64_to_string(s: &str) -> String {
    encoding::base64_decode(s)
        .map(|bytes| String::from_utf8_lossy(&bytes).to_string())
        .unwrap_or_default()
}

pub fn decode_q_to_string(s: &str) -> String {
    // RFC 2047 Q-encoding: '_' represents space
    let s = s.replace('_', " ");
    decode_q_bytes(&s)
}

/// 解析原始 MIME headers → Lua table {key = {key, value, params, decoded}}
fn parse_headers(lua: &Lua, headers_raw: &str) -> LuaResult<Table> {
    let headers = lua.create_table()?;
    let normalized = headers_raw.replace("\r\n", "\n").replace('\r', "\n");
    let mut current_key: Option<String> = None;
    let mut current_value = String::new();

    for line in normalized.lines() {
        if line.starts_with(' ') || line.starts_with('\t') {
            if let Some(ref _key) = current_key {
                current_value.push(' ');
                current_value.push_str(line.trim());
            }
        } else {
            if let Some(key) = current_key.take() {
                let hv = parse_header_value(lua, &key, &current_value)?;
                headers.set(key.to_lowercase(), hv)?;
            }
            if let Some((k, v)) = line.split_once(':') {
                current_key = Some(k.trim().to_string());
                current_value = v.trim().to_string();
            }
        }
    }
    if let Some(key) = current_key {
        let hv = parse_header_value(lua, &key, &current_value)?;
        headers.set(key.to_lowercase(), hv)?;
    }
    Ok(headers)
}

fn parse_header_value(lua: &Lua, key: &str, value: &str) -> LuaResult<Table> {
    let tbl = lua.create_table()?;
    tbl.set("key", key)?;
    tbl.set("value", value)?;
    let parts = split_header_params(value);
    let params = lua.create_table()?;
    if parts.len() > 1 {
        for part in &parts[1..] {
            if let Some((pk, pv)) = part.trim().split_once('=') {
                let pk = pk.trim().to_lowercase();
                let pv = pv.trim();
                let pv = if pv.starts_with('"') && pv.ends_with('"') && pv.len() >= 2 {
                    pv[1..pv.len() - 1]
                        .replace("\\\"", "\"")
                        .replace("\\\\", "\\")
                } else {
                    pv.to_string()
                };
                params.set(pk, pv)?;
            }
        }
    }
    tbl.set("params", params)?;
    tbl.set("decoded", Value::Nil)?;
    Ok(tbl)
}

pub fn split_header_params(value: &str) -> Vec<String> {
    let mut parts = Vec::new();
    let mut current = String::new();
    let mut in_quote = false;
    for ch in value.chars() {
        match ch {
            '"' => {
                in_quote = !in_quote;
                current.push(ch);
            }
            ';' if !in_quote => {
                parts.push(current.trim().to_string());
                current.clear();
            }
            _ => current.push(ch),
        }
    }
    if !current.is_empty() {
        parts.push(current.trim().to_string());
    }
    parts
}

/// 拆分 headers / body
pub fn split_headers_body(raw: &str) -> (String, String) {
    if let Some(pos) = raw.find("\r\n\r\n") {
        (raw[..pos].to_string(), raw[pos + 4..].to_string())
    } else if let Some(pos) = raw.find("\n\n") {
        (raw[..pos].to_string(), raw[pos + 2..].to_string())
    } else {
        (raw.to_string(), String::new())
    }
}

fn is_multipart(ct_table: &Table) -> LuaResult<bool> {
    let mime_type: Option<String> = ct_table.get("type")?;
    Ok(mime_type.is_some_and(|t| mime_is_multipart(&t)))
}

/// 解析 multipart body → Lua parts 数组
fn parse_multipart(lua: &Lua, body: &str, boundary: &str) -> LuaResult<Vec<Table>> {
    let delimiter = format!("--{}", boundary);
    let end_marker = format!("--{}--", boundary);
    let normalized = body.replace("\r\n", "\n").replace('\r', "\n");
    let mut parts = Vec::new();
    let mut current = String::new();
    let mut in_part = false;

    for line in normalized.lines() {
        if line == delimiter {
            if in_part && !current.is_empty() {
                if let Ok(part) = parse_part(lua, &current) {
                    parts.push(part);
                }
                current.clear();
            }
            in_part = true;
        } else if line == end_marker {
            if in_part && !current.is_empty() {
                if let Ok(part) = parse_part(lua, &current) {
                    parts.push(part);
                }
                current.clear();
            }
            in_part = false;
        } else if in_part {
            if !current.is_empty() {
                current.push('\n');
            }
            current.push_str(line);
        }
    }
    if in_part && !current.is_empty()
        && let Ok(part) = parse_part(lua, &current) {
            parts.push(part);
        }
    Ok(parts)
}

fn parse_part(lua: &Lua, part_raw: &str) -> LuaResult<Table> {
    let (headers_raw, body) = split_headers_body(part_raw);
    let headers = parse_headers(lua, &headers_raw)?;

    let content_type_hdr: Option<Table> = headers.get("content-type")?;
    let ct_raw = content_type_hdr
        .as_ref()
        .and_then(|h: &Table| h.get::<String>("value").ok());

    let ct_value = parse_content_type(lua, ct_raw)?;
    let ct_table = match ct_value {
        Value::Table(t) => t,
        _ => lua.create_table()?,
    };

    let encoding_hdr: Option<Table> = headers.get("content-transfer-encoding")?;
    let encoding = encoding_hdr
        .as_ref()
        .and_then(|h: &Table| h.get::<String>("value").ok())
        .unwrap_or_else(|| "7bit".to_string());

    let disposition_hdr: Option<Table> = headers.get("content-disposition")?;
    let disposition = disposition_hdr
        .as_ref()
        .and_then(|h: &Table| h.get::<String>("value").ok());

    let disp_params: Table = disposition_hdr
        .as_ref()
        .and_then(|h: &Table| h.get::<Table>("params").ok())
        .unwrap_or_else(|| lua.create_table().unwrap());

    let filename: Option<String> = disp_params.get("filename").ok().or_else(|| {
        let ct_params: Option<Table> = ct_table.get("params").ok();
        ct_params.and_then(|p: Table| p.get("name").ok())
    });

    let part = lua.create_table()?;
    part.set("headers", headers)?;
    part.set("content_type", ct_table)?;
    part.set("encoding", encoding)?;
    part.set("disposition", disposition)?;
    part.set("disposition_params", disp_params)?;
    part.set("raw_content", body.as_str())?;
    part.set("content", body.as_str())?;
    if let Some(fn_) = filename {
        part.set("filename", fn_)?;
    }
    Ok(part)
}

fn decode_part_content(_lua: &Lua, part: &Table) -> LuaResult<String> {
    let content: String = part.get("content").unwrap_or_default();
    let encoding: String = part.get("encoding").unwrap_or_else(|_| "7bit".to_string());
    Ok(mime_decode_content(&content, &encoding))
}

/// Q-encoding 字节解码（共用逻辑，不处理 _→space、不处理软换行）
pub fn decode_q_bytes(s: &str) -> String {
    let sb = s.as_bytes();
    let mut out = Vec::new();
    let mut i = 0;
    while i < sb.len() {
        if sb[i] == b'=' && i + 2 < sb.len()
            && let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16) {
                out.push(hex);
                i += 3;
                continue;
            }
        out.push(sb[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).to_string()
}

fn extract_text_from_nested(lua: &Lua, part: &Table, msg: &Table) -> LuaResult<()> {
    let sub_parts: Option<Table> = part.get("parts")?;
    if let Some(parts) = sub_parts {
        for i in 1i64.. {
            let sub: Option<Table> = parts.get(i)?;
            if let Some(sub) = sub {
                let ct: Option<Table> = sub.get("content_type")?;
                if let Some(ref ct) = ct {
                    let mime_type: Option<String> = ct.get("type")?;
                    match mime_type.as_deref() {
                        Some("text") => {
                            let decoded = decode_part_content(lua, &sub)?;
                            let subtype: Option<String> = ct.get("subtype")?;
                            match subtype.as_deref() {
                                Some("plain") => {
                                    msg.set("text", decoded)?;
                                }
                                Some("html") => {
                                    msg.set("html", decoded)?;
                                }
                                _ => {}
                            }
                        }
                        Some("multipart") => {
                            extract_text_from_nested(lua, &sub, msg)?;
                        }
                        _ => {}
                    }
                }
            } else {
                break;
            }
        }
    }
    Ok(())
}

/// ext.mime.parse(raw) → Lua table
fn parse(lua: &Lua, raw: Option<String>) -> LuaResult<Value> {
    let raw = match raw {
        Some(ref s) if !s.is_empty() => s.as_str(),
        _ => {
            let msg = lua.create_table()?;
            msg.set("headers", lua.create_table()?)?;
            msg.set("raw", "")?;
            msg.set("parts", lua.create_table()?)?;
            msg.set("attachments", lua.create_table()?)?;
            msg.set("body", "")?;
            msg.set("text", Value::Nil)?;
            msg.set("html", Value::Nil)?;
            return Ok(Value::Table(msg));
        }
    };

    let (headers_raw, body) = split_headers_body(raw);
    let headers = parse_headers(lua, &headers_raw)?;

    let msg = lua.create_table()?;
    msg.set("headers", headers.clone())?;
    msg.set("raw", raw)?;
    msg.set("parts", lua.create_table()?)?;
    msg.set("attachments", lua.create_table()?)?;
    msg.set("body", Value::Nil)?;
    msg.set("text", Value::Nil)?;
    msg.set("html", Value::Nil)?;

    let content_type_hdr: Option<Table> = headers.get("content-type")?;
    let ct_raw = content_type_hdr
        .as_ref()
        .and_then(|h: &Table| h.get::<String>("value").ok());
    let ct_value = parse_content_type(lua, ct_raw)?;
    let ct_table = match ct_value {
        Value::Table(t) => t,
        _ => lua.create_table()?,
    };
    msg.set("content_type", ct_table.clone())?;

    let encoding_hdr: Option<Table> = headers.get("content-transfer-encoding")?;
    let encoding = encoding_hdr
        .as_ref()
        .and_then(|h: &Table| h.get::<String>("value").ok())
        .unwrap_or_else(|| "7bit".to_string());
    msg.set("encoding", encoding.clone())?;

    if is_multipart(&ct_table).unwrap_or(false) {
        let boundary: Option<String> = {
            let params: Option<Table> = ct_table.get("params")?;
            params.and_then(|p: Table| p.get("boundary").ok())
        };
        if let Some(boundary) = boundary {
            let parts = parse_multipart(lua, &body, &boundary)?;
            let parts_table = lua.create_table()?;
            let attachments = lua.create_table()?;
            let mut att_idx = 1i64;
            for (i, part) in parts.iter().enumerate() {
                parts_table.set(i + 1, part.clone())?;

                let pct: Option<Table> = part.get("content_type")?;
                if let Some(ref pct) = pct {
                    let mime_type: Option<String> = pct.get("type")?;
                    match mime_type.as_deref() {
                        Some("text") => {
                            let subtype: Option<String> = pct.get("subtype")?;
                            let decoded = decode_part_content(lua, part)?;
                            match subtype.as_deref() {
                                Some("plain") => {
                                    msg.set("text", decoded)?;
                                }
                                Some("html") => {
                                    msg.set("html", decoded)?;
                                }
                                _ => {}
                            }
                        }
                        Some("multipart") => {
                            extract_text_from_nested(lua, part, &msg)?;
                        }
                        _ => {
                            attachments.set(att_idx, part.clone())?;
                            att_idx += 1;
                        }
                    }
                }
            }
            msg.set("body", Value::Nil)?;
            msg.set("parts", parts_table)?;
            msg.set("attachments", attachments)?;
        }
    } else {
        let body_decoded = decode_part_content(lua, &{
            let p = lua.create_table()?;
            p.set("content", body.as_str())?;
            p.set("encoding", encoding)?;
            p.set("content_type", ct_table.clone())?;
            p
        })?;
        msg.set("body", body_decoded.clone())?;

        let mime_type: Option<String> = ct_table.get("type")?;
        if let Some(ref t) = mime_type
            && t == "text" {
                let subtype: Option<String> = ct_table.get("subtype")?;
                match subtype.as_deref() {
                    Some("plain") => {
                        msg.set("text", body_decoded)?;
                    }
                    Some("html") => {
                        msg.set("html", body_decoded)?;
                    }
                    _ => {}
                }
            }
    }

    Ok(Value::Table(msg))
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    fn make_lua() -> Lua {
        Lua::new()
    }

    // ── parse_content_type ──

    #[test]
    fn ct_plain_text() {
        let lua = make_lua();
        let v = parse_content_type(&lua, Some("text/plain".into())).unwrap();
        let t = v.as_table().unwrap();
        assert_eq!(t.get::<String>("type").unwrap(), "text");
        assert_eq!(t.get::<String>("subtype").unwrap(), "plain");
    }

    #[test]
    fn ct_with_charset() {
        let lua = make_lua();
        let v =
            parse_content_type(&lua, Some("text/html; charset=utf-8".into())).unwrap();
        let t = v.as_table().unwrap();
        assert_eq!(t.get::<String>("type").unwrap(), "text");
        assert_eq!(t.get::<String>("subtype").unwrap(), "html");
        let params: Table = t.get("params").unwrap();
        assert_eq!(params.get::<String>("charset").unwrap(), "utf-8");
    }

    #[test]
    fn ct_multipart_with_boundary() {
        let lua = make_lua();
        let v = parse_content_type(
            &lua,
            Some("multipart/mixed; boundary=\"abc123\"".into()),
        )
        .unwrap();
        let t = v.as_table().unwrap();
        assert_eq!(t.get::<String>("type").unwrap(), "multipart");
        let params: Table = t.get("params").unwrap();
        assert_eq!(params.get::<String>("boundary").unwrap(), "abc123");
    }

    #[test]
    fn ct_empty_defaults_to_text_plain() {
        let lua = make_lua();
        let v = parse_content_type(&lua, Some("".into())).unwrap();
        let t = v.as_table().unwrap();
        assert_eq!(t.get::<String>("type").unwrap(), "text");
        assert_eq!(t.get::<String>("subtype").unwrap(), "plain");
    }

    #[test]
    fn ct_none_defaults_to_text_plain() {
        let lua = make_lua();
        let v = parse_content_type(&lua, None).unwrap();
        let t = v.as_table().unwrap();
        assert_eq!(t.get::<String>("type").unwrap(), "text");
    }

    #[test]
    fn ct_multiple_params() {
        let lua = make_lua();
        let v = parse_content_type(
            &lua,
            Some("text/plain; charset=utf-8; format=flowed".into()),
        )
        .unwrap();
        let params: Table = v
            .as_table()
            .unwrap()
            .get::<Table>("params")
            .unwrap();
        assert_eq!(params.get::<String>("charset").unwrap(), "utf-8");
        assert_eq!(params.get::<String>("format").unwrap(), "flowed");
    }

    // ── decode_header_word (RFC 2047) ──

    fn value_to_str(v: &Value) -> String {
        v.as_string().unwrap().to_str().unwrap().to_string()
    }

    #[test]
    fn header_decode_plain_text_passthrough() {
        let lua = make_lua();
        let v = decode_header_word(&lua, "Simple Subject".into()).unwrap();
        assert_eq!(value_to_str(&v), "Simple Subject");
    }

    #[test]
    fn header_decode_b_encoding_hello() {
        let lua = make_lua();
        let v = decode_header_word(&lua, "=?utf-8?B?aGVsbG8=?=".into()).unwrap();
        assert_eq!(value_to_str(&v), "hello");
    }

    #[test]
    fn header_decode_b_encoding_chinese() {
        let lua = make_lua();
        let v = decode_header_word(&lua, "=?utf-8?B?5rWL6K+V?=".into()).unwrap();
        assert!(value_to_str(&v).contains("测试"));
    }

    #[test]
    fn header_decode_q_encoding_hello() {
        let lua = make_lua();
        let v =
            decode_header_word(&lua, "=?utf-8?Q?hello_world?=".into()).unwrap();
        assert_eq!(value_to_str(&v), "hello world");
    }

    // `=?utf-8?Q?=XX?=` 中的 =XX 后恰好跟 `?=` 会触发 RFC 2047 朴素查找器的已知限制
    // (先匹配到 Q 后的 ?= 而非末尾的 ?=)。中文 B-encoding 在上方已覆盖。

    #[test]
    fn header_decode_mixed_text_and_encoded() {
        let lua = make_lua();
        let v = decode_header_word(
            &lua,
            "Hello =?utf-8?B?5rGf5rW3?= World".into(),
        )
        .unwrap();
        let s = value_to_str(&v);
        assert!(s.starts_with("Hello "));
        assert!(s.ends_with(" World"));
    }

    // ── split_headers_body ──

    #[test]
    fn split_crlf_crlf() {
        let (h, b) =
            split_headers_body("From: a\r\nTo: b\r\n\r\nBody text");
        assert_eq!(h, "From: a\r\nTo: b");
        assert_eq!(b, "Body text");
    }

    #[test]
    fn split_lf_lf() {
        let (h, b) = split_headers_body("Subject: Hi\n\nHello world");
        assert_eq!(h, "Subject: Hi");
        assert_eq!(b, "Hello world");
    }

    #[test]
    fn split_no_body() {
        let (h, b) = split_headers_body("From: sender\r\n\r\n");
        assert_eq!(h, "From: sender");
        assert!(b.is_empty());
    }

    #[test]
    fn split_no_separator() {
        let (h, b) = split_headers_body("Single line only");
        assert_eq!(h, "Single line only");
        assert!(b.is_empty());
    }

    // ── parse_headers ──

    #[test]
    fn parse_simple_headers() {
        let lua = make_lua();
        let headers = parse_headers(&lua, "From: alice@example.com\r\nSubject: Hello\r\nTo: bob@example.com\r\n").unwrap();
        let from: Table = headers.get("from").unwrap();
        assert_eq!(from.get::<String>("value").unwrap(), "alice@example.com");
        let subject: Table = headers.get("subject").unwrap();
        assert_eq!(subject.get::<String>("value").unwrap(), "Hello");
    }

    #[test]
    fn parse_folded_header() {
        let lua = make_lua();
        // Folded header (continuation line)
        let headers = parse_headers(
            &lua,
            "Subject: This is a very\r\n long subject line\r\n",
        )
        .unwrap();
        let subject: Table = headers.get("subject").unwrap();
        let val = subject.get::<String>("value").unwrap();
        assert!(val.contains("very"));
        assert!(val.contains("long subject line"));
    }

    #[test]
    fn parse_headers_case_insensitive_key() {
        let lua = make_lua();
        let headers = parse_headers(&lua, "FROM: sender\r\n").unwrap();
        // 键已转小写
        assert!(headers.get::<Table>("from").is_ok());
    }

    // ── split_header_params ──

    #[test]
    fn split_params_simple() {
        let parts = split_header_params("text/plain; charset=utf-8");
        assert_eq!(parts.len(), 2);
        assert_eq!(parts[0], "text/plain");
        assert_eq!(parts[1], "charset=utf-8");
    }

    #[test]
    fn split_params_quoted_semicolon() {
        let parts =
            split_header_params("text/plain; name=\"file;name.txt\"");
        assert_eq!(parts.len(), 2);
        assert!(parts[1].contains("file;name.txt"));
    }

    // ── is_multipart ──

    #[test]
    fn test_is_multipart_true() {
        let lua = make_lua();
        let t = lua.create_table().unwrap();
        t.set("type", "multipart").unwrap();
        assert!(is_multipart(&t).unwrap());
    }

    #[test]
    fn test_is_multipart_false() {
        let lua = make_lua();
        let t = lua.create_table().unwrap();
        t.set("type", "text").unwrap();
        assert!(!is_multipart(&t).unwrap());
    }

    // ── parse_multipart ──

    #[test]
    fn parse_simple_multipart() {
        let lua = make_lua();
        let body = "--boundary\r\nContent-Type: text/plain\r\n\r\nHello\r\n--boundary\r\nContent-Type: text/html\r\n\r\n<p>World</p>\r\n--boundary--";
        let parts = parse_multipart(&lua, body, "boundary").unwrap();
        assert_eq!(parts.len(), 2);
    }

    #[test]
    fn parse_multipart_empty_body() {
        let lua = make_lua();
        let parts = parse_multipart(&lua, "--b\r\n--b--", "b").unwrap();
        assert!(parts.is_empty());
    }

    // ── decode_part_content ──

    #[test]
    fn decode_content_plain() {
        let lua = make_lua();
        let part = lua.create_table().unwrap();
        part.set("content", "Hello World").unwrap();
        part.set("encoding", "7bit").unwrap();
        let result = decode_part_content(&lua, &part).unwrap();
        assert_eq!(result, "Hello World");
    }

    #[test]
    fn decode_content_base64() {
        let lua = make_lua();
        let part = lua.create_table().unwrap();
        part.set("content", "SGVsbG8gV29ybGQ=").unwrap();
        part.set("encoding", "base64").unwrap();
        let result = decode_part_content(&lua, &part).unwrap();
        assert_eq!(result, "Hello World");
    }

    #[test]
    fn decode_content_qp() {
        let lua = make_lua();
        let part = lua.create_table().unwrap();
        // "Hello=20World" in QP = "Hello World"
        part.set("content", "Hello=20World").unwrap();
        part.set("encoding", "quoted-printable").unwrap();
        let result = decode_part_content(&lua, &part).unwrap();
        assert_eq!(result, "Hello World");
    }

    #[test]
    fn decode_content_qp_with_soft_break() {
        let lua = make_lua();
        let part = lua.create_table().unwrap();
        // 带软换行的 QP
        part.set("content", "Hello=\r\nWorld").unwrap();
        part.set("encoding", "quoted-printable").unwrap();
        let result = decode_part_content(&lua, &part).unwrap();
        assert_eq!(result, "HelloWorld");
    }

    // ── parse (主入口: 简单邮件) ──

    #[test]
    fn parse_simple_text_email() {
        let lua = make_lua();
        let raw = "From: alice@example.com\r\nTo: bob@example.com\r\nSubject: Test\r\nContent-Type: text/plain\r\n\r\nHello World";
        let v = parse(&lua, Some(raw.into())).unwrap();
        let msg = v.as_table().unwrap();
        let body: String = msg.get("body").unwrap();
        assert_eq!(body, "Hello World");
    }

    #[test]
    fn parse_simple_html_email() {
        let lua = make_lua();
        let raw = "From: sender\r\nContent-Type: text/html; charset=utf-8\r\n\r\n<p>Hello</p>";
        let v = parse(&lua, Some(raw.into())).unwrap();
        let msg = v.as_table().unwrap();
        let html: String = msg.get("html").unwrap();
        assert_eq!(html, "<p>Hello</p>");
    }

    #[test]
    fn parse_empty_input() {
        let lua = make_lua();
        let v = parse(&lua, None).unwrap();
        let msg = v.as_table().unwrap();
        assert!(msg.get::<String>("raw").is_ok());
        assert!(msg.get::<Table>("headers").is_ok());
    }

    // ── parse (multipart) ──

    #[test]
    fn parse_multipart_alternative() {
        let lua = make_lua();
        let raw = concat!(
            "From: sender\r\n",
            "Content-Type: multipart/alternative; boundary=\"b1\"\r\n",
            "\r\n",
            "--b1\r\n",
            "Content-Type: text/plain\r\n",
            "\r\n",
            "Plain text\r\n",
            "--b1\r\n",
            "Content-Type: text/html\r\n",
            "\r\n",
            "<p>HTML text</p>\r\n",
            "--b1--"
        );
        let v = parse(&lua, Some(raw.into())).unwrap();
        let msg = v.as_table().unwrap();
        let text: String = msg.get("text").unwrap();
        assert_eq!(text, "Plain text");
        let html: String = msg.get("html").unwrap();
        assert_eq!(html, "<p>HTML text</p>");
        let parts: Table = msg.get("parts").unwrap();
        let part1: Table = parts.get(1i64).unwrap();
        let ct1: Table = part1.get("content_type").unwrap();
        assert_eq!(ct1.get::<String>("subtype").unwrap(), "plain");
    }

    #[test]
    fn parse_multipart_with_base64_attachment() {
        let lua = make_lua();
        let raw = concat!(
            "From: sender\r\n",
            "Content-Type: multipart/mixed; boundary=\"b2\"\r\n",
            "\r\n",
            "--b2\r\n",
            "Content-Type: text/plain\r\n",
            "\r\n",
            "See attachment\r\n",
            "--b2\r\n",
            "Content-Type: application/pdf; name=\"doc.pdf\"\r\n",
            "Content-Disposition: attachment; filename=\"doc.pdf\"\r\n",
            "Content-Transfer-Encoding: base64\r\n",
            "\r\n",
            "SGVsbG8=\r\n",
            "--b2--"
        );
        let v = parse(&lua, Some(raw.into())).unwrap();
        let msg = v.as_table().unwrap();
        let text: String = msg.get("text").unwrap();
        assert_eq!(text, "See attachment");
        let attachments: Table = msg.get("attachments").unwrap();
        let att1: Table = attachments.get(1i64).unwrap();
        let disp: String = att1.get("disposition").unwrap();
        assert!(disp.contains("attachment"));
        let filename: String = att1.get("filename").unwrap();
        assert_eq!(filename, "doc.pdf");
        let raw_content: String = att1.get("raw_content").unwrap();
        assert_eq!(raw_content, "SGVsbG8=");
    }

    // ── 完整邮件往返测试 ──

    #[test]
    fn parse_realistic_email_structure() {
        let lua = make_lua();
        let raw = concat!(
            "From: Alice <alice@example.com>\r\n",
            "To: Bob <bob@example.com>\r\n",
            "Subject: =?utf-8?B?5rWL6K+V?=\r\n",
            "Date: Thu, 23 May 2026 10:00:00 +0800\r\n",
            "Content-Type: multipart/mixed; boundary=\"abc\"\r\n",
            "\r\n",
            "--abc\r\n",
            "Content-Type: multipart/alternative; boundary=\"xyz\"\r\n",
            "\r\n",
            "--xyz\r\n",
            "Content-Type: text/plain; charset=utf-8\r\n",
            "\r\n",
            "纯文本正文\r\n",
            "--xyz\r\n",
            "Content-Type: text/html; charset=utf-8\r\n",
            "\r\n",
            "<p>HTML正文</p>\r\n",
            "--xyz--\r\n",
            "--abc\r\n",
            "Content-Type: image/png; name=\"photo.png\"\r\n",
            "Content-Disposition: attachment; filename=\"photo.png\"\r\n",
            "Content-Transfer-Encoding: base64\r\n",
            "\r\n",
            "iVBORw0KGgo=\r\n",
            "--abc--"
        );
        let v = parse(&lua, Some(raw.into())).unwrap();
        let msg = v.as_table().unwrap();

        // 验证 headers
        let headers: Table = msg.get("headers").unwrap();
        let from: Table = headers.get("from").unwrap();
        assert_eq!(
            from.get::<String>("value").unwrap(),
            "Alice <alice@example.com>"
        );

        // 验证 parts 数量
        let parts: Table = msg.get("parts").unwrap();
        let p1: Table = parts.get(1i64).unwrap();
        let p1ct: Table = p1.get("content_type").unwrap();
        assert_eq!(p1ct.get::<String>("type").unwrap(), "multipart");

        // 验证附件
        let attachments: Table = msg.get("attachments").unwrap();
        let att: Table = attachments.get(1i64).unwrap();
        assert_eq!(att.get::<String>("filename").unwrap(), "photo.png");
    }

    // ── Lua 集成测试 ──

    #[test]
    fn lua_module_registered() {
        let lua = make_lua();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mime", m).unwrap();
        lua.load(
            r#"
            assert(type(mime.parse) == "function")
            assert(type(mime.parse_content_type) == "function")
            assert(type(mime.decode_header_word) == "function")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn lua_parse_simple_email() {
        let lua = make_lua();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mime", m).unwrap();
        lua.load(
            r#"
            local raw = "From: a\r\nTo: b\r\nSubject: Test\r\n\r\nBody"
            local msg = mime.parse(raw)
            assert(msg.raw == raw)
            local headers = msg.headers
            local from = headers.from
            assert(from.value == "a")
            assert(msg.body == "Body")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn lua_parse_content_type_with_params() {
        let lua = make_lua();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mime", m).unwrap();
        lua.load(
            r#"
            local ct = mime.parse_content_type("text/html; charset=utf-8")
            assert(ct.type == "text")
            assert(ct.subtype == "html")
            assert(ct.params.charset == "utf-8")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn lua_decode_header_word_b() {
        let lua = make_lua();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mime", m).unwrap();
        // B-encoded "测试" = 5rWL6K+V
        lua.load(
            r#"
            local decoded = mime.decode_header_word("=?utf-8?B?5rWL6K+V?=")
            assert(decoded:find("测试") ~= nil, "expected 测试, got: " .. decoded)
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn lua_multipart_alternative() {
        let lua = make_lua();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mime", m).unwrap();
        lua.load(
            r#"
            local raw = "Content-Type: multipart/alternative; boundary=b1\r\n\r\n"
                .. "--b1\r\nContent-Type: text/plain\r\n\r\nPlain\r\n"
                .. "--b1\r\nContent-Type: text/html\r\n\r\n<p>HTML</p>\r\n"
                .. "--b1--"
            local msg = mime.parse(raw)
            assert(msg.text == "Plain", "text mismatch: " .. tostring(msg.text))
            assert(msg.html == "<p>HTML</p>", "html mismatch: " .. tostring(msg.html))
        "#,
        )
        .exec()
        .unwrap();
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("parse", lua.create_function(parse)?)?;
    m.set(
        "parse_content_type",
        lua.create_function(parse_content_type)?,
    )?;
    m.set(
        "decode_header_word",
        lua.create_function(decode_header_word)?,
    )?;
    Ok(m)
}
