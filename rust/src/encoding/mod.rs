// encoding/mod.rs — Base64URL / Base32 / Base16 编解码 (Lua ext.encoding.*)
// V3.5.1: 替换 Lua XiYuanBase64.lua 的纯 Lua 实现

use mlua::{Lua, Result as LuaResult, Table, Value};

const BASE32_ALPHABET: &[u8; 32] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
const BASE64_ALPHABET: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
const BASE64URL_ALPHABET: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";

// ═══════════════════════════════════════════════════════
// Base64URL
// ═══════════════════════════════════════════════════════

fn base64url_encode(lua: &Lua, data: String) -> LuaResult<Value> {
    let encoded = crate::mime::encode::base64_encode_bytes(data.as_bytes());
    let result = encoded
        .trim_end_matches('=')
        .replace('+', "-")
        .replace('/', "_");
    Ok(Value::String(lua.create_string(&result)?))
}

fn base64url_decode(_lua: &Lua, s: String) -> LuaResult<Value> {
    let mut std_s = s.replace('-', "+").replace('_', "/");
    let padding = (4 - (std_s.len() % 4)) % 4;
    std_s.push_str(&"=".repeat(padding));
    let decoded = crate::mime::encode::base64_decode_bytes(&std_s)
        .map_err(|e| mlua::Error::external(format!("base64url decode: {e}")))?;
    Ok(Value::String(
        _lua.create_string(String::from_utf8_lossy(&decoded).into_owned())?,
    ))
}

// ═══════════════════════════════════════════════════════
// Base32 (RFC 4648)
// ═══════════════════════════════════════════════════════

fn base32_encode(lua: &Lua, data: String) -> LuaResult<Value> {
    let bytes = data.as_bytes();
    let mut out = String::with_capacity(((bytes.len() + 4) / 5) * 8);
    let mut bits: u16 = 0;
    let mut bit_count: u16 = 0;
    for &b in bytes {
        bits = (bits << 8) | (b as u16);
        bit_count += 8;
        while bit_count >= 5 {
            let idx = ((bits >> (bit_count - 5)) & 0x1F) as usize;
            out.push(BASE32_ALPHABET[idx] as char);
            bit_count -= 5;
        }
    }
    if bit_count > 0 {
        let idx = ((bits << (5 - bit_count)) & 0x1F) as usize;
        out.push(BASE32_ALPHABET[idx] as char);
    }
    let padding = (8 - (out.len() % 8)) % 8;
    out.push_str(&"=".repeat(padding));
    Ok(Value::String(lua.create_string(&out)?))
}

fn base32_decode(_lua: &Lua, s: String) -> LuaResult<Value> {
    let mut decode_table = [0u8; 128];
    for (i, &c) in BASE32_ALPHABET.iter().enumerate() {
        decode_table[c as usize] = i as u8;
        decode_table[(c as u8).to_ascii_lowercase() as usize] = i as u8;
    }
    let clean: String = s
        .chars()
        .filter(|c| *c != '=' && !c.is_whitespace())
        .collect();
    let mut out = Vec::with_capacity(clean.len() * 5 / 8);
    let mut bits: u16 = 0;
    let mut bit_count: u16 = 0;
    for c in clean.bytes() {
        let v = decode_table.get(c as usize).copied().unwrap_or(0) as u16;
        bits = (bits << 5) | v;
        bit_count += 5;
        if bit_count >= 8 {
            out.push(((bits >> (bit_count - 8)) & 0xFF) as u8);
            bit_count -= 8;
        }
    }
    Ok(Value::String(
        _lua.create_string(String::from_utf8_lossy(&out).into_owned())?,
    ))
}

// ═══════════════════════════════════════════════════════
// Base16 / Hex
// ═══════════════════════════════════════════════════════

fn base16_encode(lua: &Lua, data: String) -> LuaResult<Value> {
    let hex: String = data
        .bytes()
        .flat_map(|b| {
            [
                b"0123456789ABCDEF"[(b >> 4) as usize],
                b"0123456789ABCDEF"[(b & 0x0F) as usize],
            ]
        })
        .map(|c| c as char)
        .collect();
    Ok(Value::String(lua.create_string(&hex)?))
}

fn base16_decode(_lua: &Lua, s: String) -> LuaResult<Value> {
    let clean = s.replace(char::is_whitespace, "");
    if clean.len() % 2 != 0 {
        return Err(mlua::Error::external("invalid hex length"));
    }
    let bytes: Vec<u8> = (0..clean.len())
        .step_by(2)
        .filter_map(|i| u8::from_str_radix(&clean[i..i + 2], 16).ok())
        .collect();
    Ok(Value::String(
        _lua.create_string(String::from_utf8_lossy(&bytes).into_owned())?,
    ))
}

// ═══════════════════════════════════════════════════════
// Base64 detect / validate helpers
// ═══════════════════════════════════════════════════════

fn is_valid_base64(_lua: &Lua, s: String) -> LuaResult<Value> {
    let clean = s.replace(char::is_whitespace, "");
    if clean.len() % 4 != 0 {
        return Ok(Value::Boolean(false));
    }
    Ok(Value::Boolean(
        clean
            .trim_end_matches('=')
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '+' || c == '/' || c == '-' || c == '_'),
    ))
}

fn detect_encoding(_lua: &Lua, s: String) -> LuaResult<Value> {
    let clean: String = s.chars().filter(|c| !c.is_whitespace()).collect();
    let has_padding = clean.ends_with('=');
    let is_hex_clean = clean.trim_end_matches('=').chars().all(|c| c.is_ascii_hexdigit());
    if has_padding {
        Ok(Value::String(_lua.create_string("base64")?))
    } else if is_hex_clean && clean.len() % 2 == 0 && (clean.len() <= 64 || clean.len() % 4 != 0) {
        Ok(Value::String(_lua.create_string("base16")?))
    } else if clean.len() % 8 == 0 && clean.chars().all(|c| c.is_ascii_uppercase() || c.is_ascii_digit() || c == '=') {
        Ok(Value::String(_lua.create_string("base32")?))
    } else {
        Ok(Value::String(_lua.create_string("base64")?))
    }
}

fn encoded_size(_lua: &Lua, len: u64) -> LuaResult<Value> {
    let out = 4 * ((len as usize + 2) / 3);
    Ok(Value::Integer(out as i64))
}

fn decoded_size(_lua: &Lua, len: u64) -> LuaResult<Value> {
    let out = 3 * ((len as usize) / 4);
    Ok(Value::Integer(out as i64))
}

// ═══════════════════════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set(
        "base64url_encode",
        lua.create_function(base64url_encode)?,
    )?;
    m.set(
        "base64url_decode",
        lua.create_function(base64url_decode)?,
    )?;
    m.set("base32_encode", lua.create_function(base32_encode)?)?;
    m.set("base32_decode", lua.create_function(base32_decode)?)?;
    m.set("base16_encode", lua.create_function(base16_encode)?)?;
    m.set("base16_decode", lua.create_function(base16_decode)?)?;
    m.set("is_valid_b64", lua.create_function(is_valid_base64)?)?;
    m.set("detect", lua.create_function(detect_encoding)?)?;
    m.set("encoded_size", lua.create_function(encoded_size)?)?;
    m.set("decoded_size", lua.create_function(decoded_size)?)?;
    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    #[test]
    fn base64url_roundtrip() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("enc", m).unwrap();
        lua.load(
            "local o='Hello World 你好!' local e=enc.base64url_encode(o) local d=enc.base64url_decode(e) assert(d==o)",
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn base32_roundtrip() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("enc", m).unwrap();
        lua.load(
            "local o='HelloWorld' local e=enc.base32_encode(o) assert(#e>=8) local d=enc.base32_decode(e) assert(d==o)",
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn base16_roundtrip() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("enc", m).unwrap();
        lua.load(
            "local o='Hello' local e=enc.base16_encode(o) assert(e=='48656C6C6F') local d=enc.base16_decode(e) assert(d==o)",
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn detect_base64() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("enc", m).unwrap();
        lua.load("local b64='SGVsbG8=' assert(enc.is_valid_b64(b64)) assert(enc.detect(b64)=='base64')")
            .exec()
            .unwrap();
    }
}
