// mime/parse.rs — MIME 解析
// 暴露为 ext.mime.*

use mlua::{Lua, Result as LuaResult, Table, Value};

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

fn parse_param(s: &str) -> Option<(String, String)> {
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

/// ext.mime.decode_header_word(value) → RFC 2047 解码（手动解析，零依赖）
fn decode_header_word(lua: &Lua, value: String) -> LuaResult<Value> {
    if !value.contains("=?") {
        return Ok(Value::String(lua.create_string(&value)?));
    }
    let mut result = value;
    let mut start = 0usize;
    while let Some(pos) = result[start..].find("=?") {
        let abs_start = start + pos;
        if let Some(end) = result[abs_start..].find("?=") {
            let block_end = abs_start + end + 2;
            let encoded_block = &result[abs_start..block_end];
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
    Ok(Value::String(lua.create_string(&result)?))
}

fn decode_b64_to_string(s: &str) -> String {
    const CHARS: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut decode_table = [0u8; 128];
    for (i, &c) in CHARS.iter().enumerate() {
        decode_table[c as usize] = i as u8;
    }
    let cleaned: String = s
        .chars()
        .filter(|c| c.is_ascii_alphanumeric() || *c == '+' || *c == '/' || *c == '=')
        .collect();
    let bytes: Vec<u8> = cleaned
        .as_bytes()
        .chunks(4)
        .flat_map(|chunk| {
            let c0 = decode_table
                .get(chunk.first().copied().unwrap_or(0) as usize)
                .copied()
                .unwrap_or(0);
            let c1 = decode_table
                .get(chunk.get(1).copied().unwrap_or(0) as usize)
                .copied()
                .unwrap_or(0);
            let c2 = decode_table
                .get(chunk.get(2).copied().unwrap_or(0) as usize)
                .copied()
                .unwrap_or(0);
            let c3 = decode_table
                .get(chunk.get(3).copied().unwrap_or(0) as usize)
                .copied()
                .unwrap_or(0);
            let mut v = vec![(c0 << 2) | (c1 >> 4)];
            if chunk.get(2).map_or(false, |&b| b != b'=') {
                v.push((c1 << 4) | (c2 >> 2));
            }
            if chunk.get(3).map_or(false, |&b| b != b'=') {
                v.push((c2 << 6) | c3);
            }
            v
        })
        .collect();
    String::from_utf8_lossy(&bytes).to_string()
}

fn decode_q_to_string(s: &str) -> String {
    let s = s.replace('_', " ");
    let mut bytes = Vec::new();
    let mut i = 0;
    let sb = s.as_bytes();
    while i < sb.len() {
        if sb[i] == b'=' && i + 2 < sb.len() {
            if let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16) {
                bytes.push(hex);
                i += 3;
                continue;
            }
        }
        bytes.push(sb[i]);
        i += 1;
    }
    String::from_utf8_lossy(&bytes).to_string()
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

fn split_header_params(value: &str) -> Vec<String> {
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
fn split_headers_body(raw: &str) -> (String, String) {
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
    Ok(mime_type.map_or(false, |t| t == "multipart"))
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
    if in_part && !current.is_empty() {
        if let Ok(part) = parse_part(lua, &current) {
            parts.push(part);
        }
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

    let filename: Option<String> = disp_params
        .get("filename")
        .ok()
        .or_else(|| {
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
    let encoding: String = part
        .get("encoding")
        .unwrap_or_else(|_| "7bit".to_string());
    match encoding.to_lowercase().as_str() {
        "base64" => {
            const CHARS: &[u8] =
                b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
            let mut decode_table = [0u8; 128];
            for (i, &c) in CHARS.iter().enumerate() {
                decode_table[c as usize] = i as u8;
            }
            let cleaned: String = content
                .chars()
                .filter(|c| c.is_ascii_alphanumeric() || *c == '+' || *c == '/' || *c == '=')
                .collect();
            let bytes: Vec<u8> = cleaned
                .as_bytes()
                .chunks(4)
                .flat_map(|chunk| {
                    let c0 = decode_table
                        .get(chunk.first().copied().unwrap_or(0) as usize)
                        .copied()
                        .unwrap_or(0);
                    let c1 = decode_table
                        .get(chunk.get(1).copied().unwrap_or(0) as usize)
                        .copied()
                        .unwrap_or(0);
                    let c2 = decode_table
                        .get(chunk.get(2).copied().unwrap_or(0) as usize)
                        .copied()
                        .unwrap_or(0);
                    let c3 = decode_table
                        .get(chunk.get(3).copied().unwrap_or(0) as usize)
                        .copied()
                        .unwrap_or(0);
                    let mut v = vec![(c0 << 2) | (c1 >> 4)];
                    if chunk.get(2).map_or(false, |&b| b != b'=') {
                        v.push((c1 << 4) | (c2 >> 2));
                    }
                    if chunk.get(3).map_or(false, |&b| b != b'=') {
                        v.push((c2 << 6) | c3);
                    }
                    v
                })
                .collect();
            Ok(String::from_utf8_lossy(&bytes).to_string())
        }
        "quoted-printable" => {
            let s = content.replace("=\r\n", "").replace("=\n", "");
            let sb = s.as_bytes();
            let mut out = Vec::new();
            let mut i = 0;
            while i < sb.len() {
                if sb[i] == b'=' && i + 2 < sb.len() {
                    if let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16) {
                        out.push(hex);
                        i += 3;
                        continue;
                    }
                }
                out.push(sb[i]);
                i += 1;
            }
            Ok(String::from_utf8_lossy(&out).to_string())
        }
        _ => Ok(content),
    }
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
        let body_decoded = decode_part_content(
            lua,
            &{
                let p = lua.create_table()?;
                p.set("content", body.as_str())?;
                p.set("encoding", encoding)?;
                p.set("content_type", ct_table.clone())?;
                p
            },
        )?;
        msg.set("body", body_decoded.clone())?;

        let mime_type: Option<String> = ct_table.get("type")?;
        if let Some(ref t) = mime_type {
            if t == "text" {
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
    }

    Ok(Value::Table(msg))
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
