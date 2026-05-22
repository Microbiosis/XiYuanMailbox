// mime/encode.rs — Base64 / Quoted-Printable 编解码
// 暴露为 ext.mime.*

use mlua::{Lua, Result as LuaResult, Value};

const BASE64_CHARS: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

/// pub(crate): 供 vault/webdav 等模块内部调用（无线段换行）
pub(crate) fn base64_encode_bytes(data: &[u8]) -> String {
    let mut out = String::with_capacity(data.len() * 4 / 3 + 4);
    for chunk in data.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = *chunk.get(1).unwrap_or(&0) as u32;
        let b2 = *chunk.get(2).unwrap_or(&0) as u32;
        let n = (b0 << 16) | (b1 << 8) | b2;
        out.push(BASE64_CHARS[((n >> 18) & 0x3F) as usize] as char);
        out.push(BASE64_CHARS[((n >> 12) & 0x3F) as usize] as char);
        out.push(if chunk.len() > 1 {
            BASE64_CHARS[((n >> 6) & 0x3F) as usize] as char
        } else {
            '='
        });
        out.push(if chunk.len() > 2 {
            BASE64_CHARS[(n & 0x3F) as usize] as char
        } else {
            '='
        });
    }
    out
}

/// pub(crate): 供 vault 等模块内部调用（返回 Vec<u8>）
pub(crate) fn base64_decode_bytes(s: &str) -> Result<Vec<u8>, String> {
    let mut decode_table = [0u8; 128];
    for (i, &c) in BASE64_CHARS.iter().enumerate() {
        decode_table[c as usize] = i as u8;
    }
    let s = s.trim_end_matches('=');
    let mut out = Vec::with_capacity(s.len() * 3 / 4);
    for chunk in s.as_bytes().chunks(4) {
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
        out.push((c0 << 2) | (c1 >> 4));
        if chunk.len() > 2 {
            out.push((c1 << 4) | (c2 >> 2));
        }
        if chunk.len() > 3 {
            out.push((c2 << 6) | c3);
        }
    }
    Ok(out)
}

/// ext.mime.base64_encode(str, line_length) → 带换行的 Base64
fn base64_encode(_lua: &Lua, (str, line_length): (String, Option<usize>)) -> LuaResult<Value> {
    let line_len = line_length.unwrap_or(76);
    let encoded = base64_encode_bytes(str.as_bytes());
    if line_len == 0 || encoded.len() <= line_len {
        return Ok(Value::String(_lua.create_string(&encoded)?));
    }
    let mut wrapped = String::with_capacity(encoded.len() + encoded.len() / line_len * 2);
    for (i, ch) in encoded.char_indices() {
        if i > 0 && i % line_len == 0 {
            wrapped.push_str("\r\n");
        }
        wrapped.push(ch);
    }
    Ok(Value::String(_lua.create_string(&wrapped)?))
}

/// ext.mime.base64_decode(str) → 原始字节
fn base64_decode(lua: &Lua, str: String) -> LuaResult<Value> {
    let cleaned: String = str
        .chars()
        .filter(|c| c.is_ascii_alphanumeric() || *c == '+' || *c == '/' || *c == '=')
        .collect();
    let mut decode_table = [0u8; 128];
    for (i, &c) in BASE64_CHARS.iter().enumerate() {
        decode_table[c as usize] = i as u8;
    }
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
            let mut out = vec![(c0 << 2) | (c1 >> 4)];
            if chunk.get(2).map_or(false, |&b| b != b'=') {
                out.push((c1 << 4) | (c2 >> 2));
            }
            if chunk.get(3).map_or(false, |&b| b != b'=') {
                out.push((c2 << 6) | c3);
            }
            out
        })
        .collect();
    Ok(Value::String(lua.create_string(&bytes)?))
}

/// ext.mime.qp_encode(str, line_length)
fn qp_encode(_lua: &Lua, (str, line_length): (String, Option<usize>)) -> LuaResult<Value> {
    let line_len = line_length.unwrap_or(76);
    if str.is_empty() {
        return Ok(Value::String(_lua.create_string("")?));
    }
    let bytes = str.as_bytes();
    let mut out = String::with_capacity(bytes.len() * 2);
    let mut line_pos = 0usize;
    for (i, &byte) in bytes.iter().enumerate() {
        let needs_encode = byte < 33
            || byte > 126
            || byte == b'=';
        if needs_encode {
            out.push_str(&format!("={:02X}", byte));
            line_pos += 3;
        } else {
            out.push(byte as char);
            line_pos += 1;
        }
        if line_pos >= line_len.saturating_sub(3) && i + 1 < bytes.len() {
            out.push_str("=\r\n");
            line_pos = 0;
        }
    }
    if out.ends_with("=\r\n") {
        out.truncate(out.len() - 3);
    }
    Ok(Value::String(_lua.create_string(&out)?))
}

/// ext.mime.qp_decode(str)
fn qp_decode(lua: &Lua, str: String) -> LuaResult<Value> {
    let s = str.replace("=\r\n", "").replace("=\n", "");
    let bytes = s.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'=' && i + 2 < bytes.len() {
            if let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16) {
                out.push(hex);
                i += 3;
                continue;
            }
        }
        out.push(bytes[i]);
        i += 1;
    }
    Ok(Value::String(lua.create_string(&out)?))
}

/// ext.mime.encode_filename(filename, charset) → RFC 2231 编码
fn encode_filename(lua: &Lua, (filename, charset): (String, Option<String>)) -> LuaResult<Value> {
    let cs = charset.unwrap_or_else(|| "UTF-8".to_string());
    if filename
        .chars()
        .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_' || c == '.')
    {
        return Ok(Value::String(lua.create_string(&filename)?));
    }
    let enc = base64_encode_bytes(filename.as_bytes());
    Ok(Value::String(
        lua.create_string(&format!("{}''{}", cs, enc))?,
    ))
}

/// ext.mime.decode_filename(filename) → RFC 2231/RFC 2047 解码
fn decode_filename(lua: &Lua, filename: String) -> LuaResult<Value> {
    // RFC 2231: charset'lang'encoded
    if let Some((_charset, rest)) = filename.split_once('\'') {
        if let Some((_lang, encoded)) = rest.split_once('\'') {
            if !encoded.is_empty() {
                let cleaned: String = encoded
                    .chars()
                    .filter(|c| {
                        c.is_ascii_alphanumeric() || *c == '+' || *c == '/' || *c == '='
                    })
                    .collect();
                let mut decode_table = [0u8; 128];
                for (i, &c) in BASE64_CHARS.iter().enumerate() {
                    decode_table[c as usize] = i as u8;
                }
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
                return Ok(Value::String(lua.create_string(&bytes)?));
            }
        }
    }
    Ok(Value::String(lua.create_string(&filename)?))
}

pub fn create_module(lua: &Lua) -> LuaResult<mlua::Table> {
    let m = lua.create_table()?;
    m.set("base64_encode", lua.create_function(base64_encode)?)?;
    m.set("base64_decode", lua.create_function(base64_decode)?)?;
    m.set("qp_encode", lua.create_function(qp_encode)?)?;
    m.set("qp_decode", lua.create_function(qp_decode)?)?;
    m.set("encode_filename", lua.create_function(encode_filename)?)?;
    m.set("decode_filename", lua.create_function(decode_filename)?)?;
    Ok(m)
}
