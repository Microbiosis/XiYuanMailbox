// encoding/mod.rs — Base64 / Base64URL / Base32 / Base16 编解码
// V3.5.2: 统一所有 Base64/Hex 实现到此模块，消除跨模块重复

use base64::Engine;
use mlua::{Lua, Result as LuaResult, Table, Value};

const BASE32_ALPHABET: &[u8; 32] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";

// ═══════════════════════════════════════════════════════
// pub(crate) 共享原语 — 所有模块统一入口
// ═══════════════════════════════════════════════════════

/// 标准 Base64 编码（无线段换行，供 vault/webdav/mime 内部使用）
pub(crate) fn base64_encode(data: &[u8]) -> String {
    base64::engine::general_purpose::STANDARD.encode(data)
}

/// 标准 Base64 解码（返回原始字节）
pub(crate) fn base64_decode(s: &str) -> Result<Vec<u8>, String> {
    let cleaned: String = s
        .chars()
        .filter(|c| !c.is_whitespace())
        .collect();
    base64::engine::general_purpose::STANDARD
        .decode(&cleaned)
        .map_err(|e| format!("base64 decode: {e}"))
}

/// 十六进制编码（小写）
pub(crate) fn hex_encode(data: &[u8]) -> String {
    hex::encode(data)
}

/// 十六进制编码（大写）
pub(crate) fn hex_encode_upper(data: &[u8]) -> String {
    hex::encode_upper(data)
}

/// 十六进制解码
pub(crate) fn hex_decode(s: &str) -> Result<Vec<u8>, String> {
    hex::decode(s).map_err(|e| format!("hex decode: {e}"))
}

// ═══════════════════════════════════════════════════════
// Base64URL (Lua ext.encoding.*)
// ═══════════════════════════════════════════════════════

fn base64url_encode(lua: &Lua, data: String) -> LuaResult<Value> {
    let encoded = base64::engine::general_purpose::URL_SAFE_NO_PAD.encode(data.as_bytes());
    Ok(Value::String(lua.create_string(&encoded)?))
}

fn base64url_decode(_lua: &Lua, s: String) -> LuaResult<Value> {
    let decoded = base64::engine::general_purpose::URL_SAFE_NO_PAD
        .decode(s.as_bytes())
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
    let mut out = String::with_capacity(bytes.len().div_ceil(5) * 8);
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
        decode_table[c.to_ascii_lowercase() as usize] = i as u8;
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
// Base16 / Hex (Lua ext.encoding.*)
// ═══════════════════════════════════════════════════════

fn base16_encode(lua: &Lua, data: String) -> LuaResult<Value> {
    Ok(Value::String(
        lua.create_string(hex_encode_upper(data.as_bytes()))?,
    ))
}

fn base16_decode(_lua: &Lua, s: String) -> LuaResult<Value> {
    let bytes = hex_decode(&s).map_err(mlua::Error::external)?;
    Ok(Value::String(
        _lua.create_string(String::from_utf8_lossy(&bytes).into_owned())?,
    ))
}

// ═══════════════════════════════════════════════════════
// 检测 / 校验 / 尺寸辅助
// ═══════════════════════════════════════════════════════

fn is_valid_base64(_lua: &Lua, s: String) -> LuaResult<Value> {
    let clean: String = s.chars().filter(|c| !c.is_whitespace()).collect();
    if !clean.len().is_multiple_of(4) {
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
    } else if is_hex_clean && clean.len().is_multiple_of(2) && (clean.len() <= 64 || !clean.len().is_multiple_of(4)) {
        Ok(Value::String(_lua.create_string("base16")?))
    } else if clean.len().is_multiple_of(8) && clean.chars().all(|c| c.is_ascii_uppercase() || c.is_ascii_digit() || c == '=') {
        Ok(Value::String(_lua.create_string("base32")?))
    } else {
        Ok(Value::String(_lua.create_string("base64")?))
    }
}

fn encoded_size(_lua: &Lua, len: u64) -> LuaResult<Value> {
    let out = 4 * (len as usize).div_ceil(3);
    Ok(Value::Integer(out as i64))
}

fn decoded_size(_lua: &Lua, len: u64) -> LuaResult<Value> {
    let out = 3 * ((len as usize) / 4);
    Ok(Value::Integer(out as i64))
}

// ═══════════════════════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════════════════════

fn lua_base64_encode(_lua: &Lua, data: String) -> LuaResult<String> {
    Ok(base64_encode(data.as_bytes()))
}

fn lua_base64_decode(_lua: &Lua, s: String) -> LuaResult<String> {
    let bytes = base64_decode(&s).map_err(mlua::Error::external)?;
    String::from_utf8(bytes).map_err(|e| mlua::Error::external(e.to_string()))
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("base64_encode", lua.create_function(lua_base64_encode)?)?;
    m.set("base64_decode", lua.create_function(lua_base64_decode)?)?;
    m.set("base64url_encode", lua.create_function(base64url_encode)?)?;
    m.set("base64url_decode", lua.create_function(base64url_decode)?)?;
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
    fn base64_roundtrip_bytes() {
        let data = b"Hello World!";
        let encoded = base64_encode(data);
        let decoded = base64_decode(&encoded).unwrap();
        assert_eq!(decoded, data);
    }

    #[test]
    fn base64_decode_resilient_whitespace() {
        let decoded = base64_decode("SGVsbG8g\nV29ybGQh").unwrap();
        assert_eq!(decoded, b"Hello World!");
    }

    #[test]
    fn hex_roundtrip_bytes() {
        let data = b"Hello World!";
        let encoded = hex_encode(data);
        let decoded = hex_decode(&encoded).unwrap();
        assert_eq!(decoded, data);
        assert_eq!(encoded, "48656c6c6f20576f726c6421");
    }

    #[test]
    fn hex_encode_upper_case() {
        let encoded = hex_encode_upper(b"\xab\xcd");
        assert_eq!(encoded, "ABCD");
    }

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
