// mime/encode.rs — Base64 / Quoted-Printable 编解码
// 暴露为 ext.mime.*
// V3.5.2: Base64 实现委托至 encoding 模块，消除重复

use mlua::{Lua, Result as LuaResult, Value};

use crate::encoding;

/// ext.mime.base64_encode(str, line_length) → 带换行的 Base64
fn base64_encode(_lua: &Lua, (str, line_length): (String, Option<usize>)) -> LuaResult<Value> {
    let line_len = line_length.unwrap_or(76);
    let encoded = encoding::base64_encode(str.as_bytes());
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
    let bytes = encoding::base64_decode(&str)
        .map_err(|e| mlua::Error::external(e))?;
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
        let needs_encode = byte < 33 || byte > 126 || byte == b'=';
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
    let enc = encoding::base64_encode(filename.as_bytes());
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
                if let Ok(bytes) = encoding::base64_decode(encoded) {
                    return Ok(Value::String(lua.create_string(&bytes)?));
                }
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
