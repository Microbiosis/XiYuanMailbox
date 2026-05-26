// string.rs — 字符串工具 (V3.5.2: 扩展 HTML/邮件/URL/UUID)
// Rust stdlib + 手写替代 Lua XiYuanStrings.lua 复杂实现
//
// V3.5.2 阶段 C: 纯 Rust 核心函数为 pub(crate)，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::sync::atomic::{AtomicU64, Ordering};

use crate::buffer::Buffer;

static UUID_COUNTER: AtomicU64 = AtomicU64::new(0);

// ═══════════════════════════════════════
// 基础操作（已纯 Rust，无需改动）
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
// HTML 处理 — 纯 Rust 核心
// ═══════════════════════════════════════

pub fn escape_html(s: &str) -> String {
    s.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&#39;")
}

pub fn unescape_html(s: &str) -> String {
    s.replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace("&#x27;", "'")
}

pub fn strip_html_tags(s: &str) -> String {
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
    result
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
}

// ═══════════════════════════════════════
// 邮箱验证与处理 — 纯 Rust 核心
// ═══════════════════════════════════════

pub fn validate_email(email: &str) -> bool {
    if email.is_empty() {
        return false;
    }
    let at_pos = match email.rfind('@') {
        Some(p) if p > 0 && p < email.len() - 1 => p,
        _ => return false,
    };
    let domain = &email[at_pos + 1..];
    if domain.starts_with('.') || domain.ends_with('.') || domain.contains("..") {
        return false;
    }
    if !domain.contains('.') {
        return false;
    }
    if let Some(tld) = domain.rfind('.') {
        let tld_part = &domain[tld + 1..];
        if tld_part.len() < 2 || !tld_part.chars().all(|c| c.is_ascii_alphabetic()) {
            return false;
        }
    }
    true
}

pub fn email_domain(email: &str) -> Option<&str> {
    match email.rfind('@') {
        Some(pos) if pos + 1 < email.len() => Some(&email[pos + 1..]),
        _ => None,
    }
}

pub fn mask_email_address(email: &str, visible_chars: usize) -> String {
    if email.is_empty() {
        return String::new();
    }
    match email.split_once('@') {
        Some((user, domain)) => {
            let prefix: String = user.chars().take(visible_chars).collect();
            let masked: String = std::iter::repeat_n('*', user.len().saturating_sub(visible_chars)).collect();
            format!("{prefix}{masked}@{domain}")
        }
        None => email.to_string(),
    }
}

pub fn display_name_from_address(address: &str) -> Option<&str> {
    let trimmed = address.trim();
    if let Some(rest) = trimmed.strip_suffix('>') {
        if let Some(name) = rest.strip_prefix('"').and_then(|n| n.split_once("\" <")) {
            return Some(name.0);
        }
        if let Some(name) = rest.strip_prefix('\'').and_then(|n| n.split_once("' <")) {
            return Some(name.0);
        }
        if let Some((name, _email)) = rest.split_once(" <") {
            return Some(name.trim());
        }
    }
    if trimmed.contains('@') {
        return None;
    }
    Some(trimmed)
}

// ═══════════════════════════════════════
// URL 编码 — 纯 Rust 核心
// ═══════════════════════════════════════

pub fn percent_encode(s: &str, component: bool) -> String {
    let mut result = String::with_capacity(s.len() * 3);
    for &byte in s.as_bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => {
                result.push(byte as char);
            }
            b' ' if component => result.push_str("%20"),
            b' ' => result.push('+'),
            _ => result.push_str(&format!("%{byte:02X}")),
        }
    }
    result
}

pub fn percent_decode(s: &str) -> String {
    let s = s.replace('+', " ");
    let mut result = Vec::with_capacity(s.len());
    let bytes = s.as_bytes();
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' && i + 2 < bytes.len()
            && let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16)
        {
            result.push(hex);
            i += 3;
            continue;
        }
        result.push(bytes[i]);
        i += 1;
    }
    String::from_utf8_lossy(&result).into_owned()
}

// ═══════════════════════════════════════
// UUID v4 生成 — 纯 Rust 核心
// ═══════════════════════════════════════

pub fn generate_uuid_v4() -> String {
    let counter = UUID_COUNTER.fetch_add(1, Ordering::Relaxed);
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default();
    let seed = (now.as_nanos() as u64).wrapping_add(counter);
    let b: [u8; 16] = [
        (seed >> 56) as u8, (seed >> 48) as u8, (seed >> 40) as u8, (seed >> 32) as u8,
        (seed >> 24) as u8, (seed >> 16) as u8, (seed >> 8) as u8, seed as u8,
        (counter >> 56) as u8, (counter >> 48) as u8, (counter >> 40) as u8, (counter >> 32) as u8,
        (counter >> 24) as u8, (counter >> 16) as u8, (counter >> 8) as u8, counter as u8,
    ];
    // UUID v4: 8-4-4-4-12 hex digits, version 4, variant 10xx
    format!(
        "{:02x}{:02x}{:02x}{:02x}-{:02x}{:02x}-4{:01x}{:02x}-{:02x}{:02x}-{:02x}{:02x}{:02x}{:02x}{:02x}{:02x}",
        b[0], b[1], b[2], b[3],
        b[4], b[5],
        b[6] & 0x0F, b[7],
        ((b[8] & 0x3F) | 0x80), b[9],
        b[10], b[11], b[12], b[13], b[14], b[15],
    )
}

// ═══════════════════════════════════════
// 类型转换 — 纯 Rust 核心
// ═══════════════════════════════════════

pub fn parse_bool(s: Option<&str>, default: bool) -> bool {
    match s {
        None => default,
        Some(s) => match s.to_lowercase().as_str() {
            "true" | "yes" | "1" | "on" => true,
            "false" | "no" | "0" | "off" => false,
            _ => default,
        },
    }
}

pub fn random_alphanumeric(len: usize, charset: Option<&str>) -> String {
    let chars: Vec<char> = charset
        .unwrap_or("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        .chars()
        .collect();
    if chars.is_empty() {
        return String::new();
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
    result
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托层）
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
    m.set("html_escape", lua.create_function(|lua, s: String| lua.create_string(escape_html(&s)))?)?;
    m.set("html_unescape", lua.create_function(|lua, s: String| lua.create_string(unescape_html(&s)))?)?;
    m.set("strip_tags", lua.create_function(|lua, s: String| lua.create_string(strip_html_tags(&s)))?)?;

    // 邮箱
    m.set("is_valid_email", lua.create_function(|_, email: String| Ok(validate_email(&email)))?)?;
    m.set("extract_email_domain", lua.create_function(|lua, email: String| -> LuaResult<Value> {
        match email_domain(&email) {
            Some(d) => Ok(Value::String(lua.create_string(d)?)),
            None => Ok(Value::Nil),
        }
    })?)?;
    m.set("mask_email", lua.create_function(|lua, (email, visible): (String, Option<usize>)| lua.create_string(mask_email_address(&email, visible.unwrap_or(3))))?)?;
    m.set("extract_display_name", lua.create_function(|lua, address: String| -> LuaResult<Value> {
        match display_name_from_address(&address) {
            Some(name) => Ok(Value::String(lua.create_string(name)?)),
            None => Ok(Value::Nil),
        }
    })?)?;

    // URL
    m.set("url_encode", lua.create_function(|lua, (s, component): (String, Option<bool>)| lua.create_string(percent_encode(&s, component.unwrap_or(false))))?)?;
    m.set("url_decode", lua.create_function(|lua, s: String| lua.create_string(percent_decode(&s)))?)?;

    // UUID / 随机
    m.set("uuid", lua.create_function(|lua, (): ()| lua.create_string(generate_uuid_v4()))?)?;
    m.set("random", lua.create_function(|lua, (len, charset): (Option<usize>, Option<String>)| lua.create_string(random_alphanumeric(len.unwrap_or(16), charset.as_deref())))?)?;

    // 转换
    m.set("to_boolean", lua.create_function(|_, (s, default): (Option<String>, Option<bool>)| Ok(parse_bool(s.as_deref(), default.unwrap_or(false))))?)?;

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
    fn test_escape_html() {
        assert_eq!(escape_html("a < b & c"), "a &lt; b &amp; c");
    }

    #[test]
    fn test_unescape_html() {
        assert_eq!(unescape_html("a &lt; b &amp; c"), "a < b & c");
    }

    #[test]
    fn test_strip_html_tags() {
        assert_eq!(strip_html_tags("<p>Hello <b>World</b></p>"), "Hello World");
    }

    #[test]
    fn test_validate_email() {
        assert!(validate_email("test@example.com"));
        assert!(!validate_email("not-an-email"));
        assert!(!validate_email(""));
        assert!(!validate_email("user@.com"));
    }

    #[test]
    fn test_email_domain() {
        assert_eq!(email_domain("user@example.com"), Some("example.com"));
        assert_eq!(email_domain("noemail"), None);
    }

    #[test]
    fn test_mask_email_address() {
        assert_eq!(mask_email_address("abcdef@example.com", 3), "abc***@example.com");
        assert_eq!(mask_email_address("ab@example.com", 3), "ab@example.com");
    }

    #[test]
    fn test_display_name() {
        assert_eq!(display_name_from_address("\"John Doe\" <john@example.com>"), Some("John Doe"));
        assert_eq!(display_name_from_address("john@example.com"), None);
        assert_eq!(display_name_from_address("John Doe"), Some("John Doe"));
    }

    #[test]
    fn test_percent_encode_decode() {
        let encoded = percent_encode("hello world&foo", false);
        assert_eq!(encoded, "hello+world%26foo");
        assert_eq!(percent_decode(&encoded), "hello world&foo");

        let encoded_comp = percent_encode("hello world", true);
        assert_eq!(encoded_comp, "hello%20world");
    }

    #[test]
    fn test_generate_uuid_v4() {
        let uuid = generate_uuid_v4();
        assert_eq!(uuid.len(), 36);
        assert!(uuid.chars().nth(8).unwrap() == '-');
        assert!(uuid.chars().nth(13).unwrap() == '-');
        assert!(uuid.chars().nth(14).unwrap() == '4'); // version 4
    }

    #[test]
    fn test_parse_bool() {
        assert!(parse_bool(Some("true"), false));
        assert!(parse_bool(Some("yes"), false));
        assert!(!parse_bool(Some("false"), true));
        assert!(parse_bool(None, true));
        assert!(!parse_bool(None, false));
        assert!(parse_bool(Some("garbage"), true));
    }

    #[test]
    fn test_random_alphanumeric() {
        let r = random_alphanumeric(32, None);
        assert_eq!(r.len(), 32);
        assert!(r.chars().all(|c| c.is_ascii_alphanumeric()));
    }
}
