// mime/encode.rs — Base64 / Quoted-Printable 编解码
// 暴露为 ext.mime.*
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Value};

use crate::encoding;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

/// 带换行的 Base64 编码
pub fn mime_base64_encode(data: &[u8], line_length: Option<usize>) -> String {
    let line_len = line_length.unwrap_or(76);
    let encoded = encoding::base64_encode(data);
    if line_len == 0 || encoded.len() <= line_len {
        return encoded;
    }
    let mut wrapped = String::with_capacity(encoded.len() + encoded.len() / line_len * 2);
    for (i, ch) in encoded.char_indices() {
        if i > 0 && i % line_len == 0 {
            wrapped.push_str("\r\n");
        }
        wrapped.push(ch);
    }
    wrapped
}

/// Base64 解码 → 原始字节
pub fn mime_base64_decode(s: &str) -> Result<Vec<u8>, String> {
    encoding::base64_decode(s)
}

/// Quoted-Printable 编码
pub fn mime_qp_encode(data: &[u8], line_length: Option<usize>) -> String {
    let line_len = line_length.unwrap_or(76);
    if data.is_empty() {
        return String::new();
    }
    let mut out = String::with_capacity(data.len() * 2);
    let mut line_pos = 0usize;
    for (i, &byte) in data.iter().enumerate() {
        let needs_encode = !(33..=126).contains(&byte) || byte == b'=';
        if needs_encode {
            out.push_str(&format!("={:02X}", byte));
            line_pos += 3;
        } else {
            out.push(byte as char);
            line_pos += 1;
        }
        if line_pos >= line_len.saturating_sub(3) && i + 1 < data.len() {
            out.push_str("=\r\n");
            line_pos = 0;
        }
    }
    if out.ends_with("=\r\n") {
        out.truncate(out.len() - 3);
    }
    out
}

/// Quoted-Printable 解码
pub fn mime_qp_decode(s: &str) -> Vec<u8> {
    let s = s.replace("=\r\n", "").replace("=\n", "");
    let bytes = s.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'=' && i + 2 < bytes.len()
            && let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16) {
                out.push(hex);
                i += 3;
                continue;
            }
        out.push(bytes[i]);
        i += 1;
    }
    out
}

/// RFC 2231 文件名编码
pub fn mime_encode_filename(filename: &str, charset: Option<&str>) -> String {
    let cs = charset.unwrap_or("UTF-8");
    if filename
        .chars()
        .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_' || c == '.')
    {
        return filename.to_string();
    }
    let enc = encoding::base64_encode(filename.as_bytes());
    format!("{cs}''{enc}")
}

/// RFC 2231/RFC 2047 文件名解码
pub fn mime_decode_filename(filename: &str) -> Vec<u8> {
    if let Some((_charset, rest)) = filename.split_once('\'')
        && let Some((_lang, encoded)) = rest.split_once('\'')
            && !encoded.is_empty()
                && let Ok(bytes) = encoding::base64_decode(encoded) {
                    return bytes;
                }
    filename.as_bytes().to_vec()
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<mlua::Table> {
    let m = lua.create_table()?;
    m.set("base64_encode", lua.create_function(|lua, (data, ll): (mlua::String, Option<usize>)| {
        Ok(Value::String(lua.create_string(mime_base64_encode(&data.as_bytes(), ll))?))
    })?)?;
    m.set("base64_decode", lua.create_function(|lua, s: String| {
        let bytes = mime_base64_decode(&s).map_err(mlua::Error::external)?;
        Ok(Value::String(lua.create_string(&bytes)?))
    })?)?;
    m.set("qp_encode", lua.create_function(|lua, (data, ll): (mlua::String, Option<usize>)| {
        Ok(Value::String(lua.create_string(mime_qp_encode(&data.as_bytes(), ll))?))
    })?)?;
    m.set("qp_decode", lua.create_function(|lua, s: String| {
        Ok(Value::String(lua.create_string(mime_qp_decode(&s))?))
    })?)?;
    m.set("encode_filename", lua.create_function(|lua, (fn_, cs): (String, Option<String>)| {
        Ok(Value::String(lua.create_string(mime_encode_filename(&fn_, cs.as_deref()))?))
    })?)?;
    m.set("decode_filename", lua.create_function(|lua, fn_: String| {
        Ok(Value::String(lua.create_string(mime_decode_filename(&fn_))?))
    })?)?;
    Ok(m)
}
