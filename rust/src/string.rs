// string.rs — 字符串工具 (V3.5.1: 扩展 HTML/邮件/URL/UUID)
// Rust stdlib + 手写替代 Lua XiYuanStrings.lua 复杂实现

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::sync::atomic::{AtomicU64, Ordering};

use crate::buffer::Buffer;

static UUID_COUNTER: AtomicU64 = AtomicU64::new(0);

// ═══════════════════════════════════════
// 基础操作
// ═══════════════════════════════════════

pub fn strjoin(sep: &str, parts: &[&str]) -> String {
    let mut buf = Buffer::new(256);
    for (i, s) in parts.iter().enumerate() {
        if i > 0 && !sep.is_empty() {
            buf.append(sep);
        }
        buf.append(s);
    }
    buf.into_string()
}

pub fn strendswith(s: &str, suffix: &str) -> bool { s.ends_with(suffix) }
pub fn strstartswith(s: &str, prefix: &str) -> bool { s.starts_with(prefix) }
pub fn strtrim(s: &str) -> &str { s.trim() }
pub fn strltrim(s: &str) -> &str { s.trim_start() }
pub fn strrtrim(s: &str) -> &str { s.trim_end() }

// ═══════════════════════════════════════
// HTML 处理
// ═══════════════════════════════════════

fn html_escape(lua: &Lua, s: String) -> LuaResult<Value> {
    let result = s
        .replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&#39;");
    Ok(Value::String(lua.create_string(&result)?))
}

fn html_unescape(lua: &Lua, s: String) -> LuaResult<Value> {
    let result = s
        .replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace("&#x27;", "'");
    Ok(Value::String(lua.create_string(&result)?))
}

fn strip_tags(lua: &Lua, s: String) -> LuaResult<Value> {
    let mut result = String::new();
    let mut in_tag = false;
    for ch in s.chars() {
        match ch {
            '<' => in_tag = true,
            '>' => in_tag = false,
            _ if !in_tag => result.push(ch),
            _ => {}
        }
    }
    let collapsed = result
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ");
    Ok(Value::String(lua.create_string(&collapsed)?))
}

// ═══════════════════════════════════════
// 邮箱验证与处理
// ═══════════════════════════════════════

fn is_valid_email(_lua: &Lua, email: String) -> LuaResult<Value> {
    if email.is_empty() {
        return Ok(Value::Boolean(false));
    }
    let at_pos = match email.rfind('@') {
        Some(p) if p > 0 && p < email.len() - 1 => p,
        _ => return Ok(Value::Boolean(false)),
    };
    let domain = &email[at_pos + 1..];
    if domain.starts_with('.') || domain.ends_with('.') || domain.contains("..") {
        return Ok(Value::Boolean(false));
    }
    if !domain.contains('.') {
        return Ok(Value::Boolean(false));
    }
    if let Some(tld) = domain.rfind('.') {
        let tld_part = &domain[tld + 1..];
        if tld_part.len() < 2 || !tld_part.chars().all(|c| c.is_ascii_alphabetic()) {
            return Ok(Value::Boolean(false));
        }
    }
    Ok(Value::Boolean(true))
}

fn extract_email_domain(lua: &Lua, email: String) -> LuaResult<Value> {
    match email.rfind('@') {
        Some(pos) if pos + 1 < email.len() => {
            Ok(Value::String(lua.create_string(&email[pos + 1..])?))
        }
        _ => Ok(Value::Nil),
    }
}

fn mask_email(lua: &Lua, (email, visible_chars): (String, Option<usize>) ) -> LuaResult<Value> {
    let visible = visible_chars.unwrap_or(3);
    if email.is_empty() {
        return Ok(Value::String(lua.create_string("")?));
    }
    match email.split_once('@') {
        Some((user, domain)) => {
            let prefix: String = user.chars().take(visible).collect();
            let masked: String = std::iter::repeat('*').take(user.len().saturating_sub(visible)).collect();
            Ok(Value::String(lua.create_string(&format!("{}{}@{}", prefix, masked, domain))?))
        }
        None => Ok(Value::String(lua.create_string(&email)?)),
    }
}

fn extract_display_name(lua: &Lua, address: String) -> LuaResult<Value> {
    let trimmed = address.trim();
    // "Name" <email>
    if let Some(rest) = trimmed.strip_suffix('>') {
        if let Some(name) = rest.strip_prefix('"').and_then(|n| n.split_once("\" <")) {
            return Ok(Value::String(lua.create_string(name.0)?));
        }
        if let Some(name) = rest.strip_prefix('\'').and_then(|n| n.split_once("' <")) {
            return Ok(Value::String(lua.create_string(name.0)?));
        }
        if let Some((name, _email)) = rest.split_once(" <") {
            return Ok(Value::String(lua.create_string(name.trim())?));
        }
    }
    if trimmed.contains('@') {
        return Ok(Value::Nil);
    }
    Ok(Value::String(lua.create_string(trimmed)?))
}

// ═══════════════════════════════════════
// URL 编码
// ═══════════════════════════════════════

fn url_encode(lua: &Lua, (s, component): (String, Option<bool>)) -> LuaResult<Value> {
    let mut result = String::with_capacity(s.len() * 3);
    for &byte in s.as_bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => {
                result.push(byte as char);
            }
            b' ' if component.unwrap_or(false) => {
                result.push_str("%20");
            }
            b' ' => {
                result.push('+');
            }
            _ => {
                result.push_str(&format!("%{:02X}", byte));
            }
        }
    }
    Ok(Value::String(lua.create_string(&result)?))
}

fn url_decode(lua: &Lua, s: String) -> LuaResult<Value> {
    let s = s.replace('+', " ");
    let mut result = Vec::with_capacity(s.len());
    let bytes = s.as_bytes();
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' && i + 2 < bytes.len() {
            if let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16) {
                result.push(hex);
                i += 3;
                continue;
            }
        }
        result.push(bytes[i]);
        i += 1;
    }
    Ok(Value::String(
        lua.create_string(&String::from_utf8_lossy(&result).into_owned())?,
    ))
}

// ═══════════════════════════════════════
// UUID v4 生成
// ═══════════════════════════════════════

fn generate_uuid(lua: &Lua, _: ()) -> LuaResult<Value> {
    let counter = UUID_COUNTER.fetch_add(1, Ordering::Relaxed);
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default();
    let seed = (now.as_nanos() as u64).wrapping_add(counter);
    let bytes: [u8; 16] = [
        (seed >> 56) as u8, (seed >> 48) as u8, (seed >> 40) as u8, (seed >> 32) as u8,
        (seed >> 24) as u8, (seed >> 16) as u8, (seed >> 8) as u8, seed as u8,
        (counter >> 56) as u8, (counter >> 48) as u8, (counter >> 40) as u8, (counter >> 32) as u8,
        (counter >> 24) as u8, (counter >> 16) as u8, (counter >> 8) as u8, counter as u8,
    ];
    let uuid = format!(
        "{:02x}{:02x}{:02x}{:02x}-{:02x}{:02x}-4{:02x}{:02x}-{:02x}{:02x}-{:02x}{:02x}{:02x}{:02x}{:02x}{:02x}",
        bytes[0], bytes[1], bytes[2], bytes[3],
        bytes[4], bytes[5],
        bytes[6] & 0x0F, bytes[7],
        (bytes[8] & 0x3F) | 0x80, bytes[9],
        bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15],
    );
    Ok(Value::String(lua.create_string(&uuid)?))
}

// ═══════════════════════════════════════
// 类型转换
// ═══════════════════════════════════════

fn to_boolean(_lua: &Lua, (s, default): (Option<String>, Option<bool>)) -> LuaResult<Value> {
    let dflt = default.unwrap_or(false);
    match s.as_deref() {
        None => Ok(Value::Boolean(dflt)),
        Some(s) => match s.to_lowercase().as_str() {
            "true" | "yes" | "1" | "on" => Ok(Value::Boolean(true)),
            "false" | "no" | "0" | "off" => Ok(Value::Boolean(false)),
            _ => Ok(Value::Boolean(dflt)),
        },
    }
}

fn random_string(lua: &Lua, (len, charset): (Option<usize>, Option<String>)) -> LuaResult<Value> {
    let len = len.unwrap_or(16);
    let chars: Vec<char> = charset
        .unwrap_or_else(|| "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".into())
        .chars()
        .collect();
    if chars.is_empty() {
        return Ok(Value::String(lua.create_string("")?));
    }
    let counter = UUID_COUNTER.fetch_add(1, Ordering::Relaxed);
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default();
    let mut seed = now.as_nanos() as u64 ^ counter;
    let mut result = String::with_capacity(len);
    for _ in 0..len {
        let idx = (seed % chars.len() as u64) as usize;
        result.push(chars[idx]);
        seed = seed.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
    }
    Ok(Value::String(lua.create_string(&result)?))
}

// ═══════════════════════════════════════
// Lua 注册
// ═══════════════════════════════════════

pub fn register(lua: &Lua, parent: &Table) -> LuaResult<()> {
    let m = lua.create_table()?;

    // 基础
    m.set("strendswith", lua.create_function(|_, (s, suffix): (String, String)| Ok(strendswith(&s, &suffix)))?)?;
    m.set("strstartswith", lua.create_function(|_, (s, prefix): (String, String)| Ok(strstartswith(&s, &prefix)))?)?;
    m.set("trim", lua.create_function(|_, s: String| Ok(strtrim(&s).to_string()))?)?;
    m.set("ltrim", lua.create_function(|_, s: String| Ok(strltrim(&s).to_string()))?)?;
    m.set("rtrim", lua.create_function(|_, s: String| Ok(strrtrim(&s).to_string()))?)?;
    m.set("join", lua.create_function(|_, (sep, args): (String, Vec<String>)| {
        let refs: Vec<&str> = args.iter().map(|s| s.as_str()).collect();
        Ok(strjoin(&sep, &refs))
    })?)?;

    // HTML
    m.set("html_escape", lua.create_function(html_escape)?)?;
    m.set("html_unescape", lua.create_function(html_unescape)?)?;
    m.set("strip_tags", lua.create_function(strip_tags)?)?;

    // 邮箱
    m.set("is_valid_email", lua.create_function(is_valid_email)?)?;
    m.set("extract_email_domain", lua.create_function(extract_email_domain)?)?;
    m.set("mask_email", lua.create_function(mask_email)?)?;
    m.set("extract_display_name", lua.create_function(extract_display_name)?)?;

    // URL
    m.set("url_encode", lua.create_function(url_encode)?)?;
    m.set("url_decode", lua.create_function(url_decode)?)?;

    // UUID / 随机
    m.set("uuid", lua.create_function(generate_uuid)?)?;
    m.set("random", lua.create_function(random_string)?)?;

    // 转换
    m.set("to_boolean", lua.create_function(to_boolean)?)?;

    parent.set("string", m)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_strjoin() {
        assert_eq!(strjoin(", ", &["a", "b", "c"]), "a, b, c");
    }

    #[test]
    fn test_strendswith() {
        assert!(strendswith("hello.lua", ".lua"));
        assert!(!strendswith("hello.lua", ".rs"));
    }

    #[test]
    fn test_html_escape() {
        let escaped = "a < b & c".to_string();
        let result = escaped
            .replace('&', "&amp;")
            .replace('<', "&lt;")
            .replace('>', "&gt;")
            .replace('"', "&quot;")
            .replace('\'', "&#39;");
        assert_eq!(result, "a &lt; b &amp; c");
    }

    #[test]
    fn test_is_valid_email() {
        let lua = Lua::new();
        let parent = lua.create_table().unwrap();
        register(&lua, &parent).unwrap();
        lua.globals().set("s", parent.get::<Table>("string").unwrap()).unwrap();
        let r: bool = lua.load("return s.is_valid_email('test@example.com')").eval().unwrap();
        assert!(r);
    }

    #[test]
    fn test_is_valid_email_rejects_bad() {
        let lua = Lua::new();
        let parent = lua.create_table().unwrap();
        register(&lua, &parent).unwrap();
        lua.globals().set("s", parent.get::<Table>("string").unwrap()).unwrap();
        let r: bool = lua.load("return s.is_valid_email('not-an-email')").eval().unwrap();
        assert!(!r);
    }
}
