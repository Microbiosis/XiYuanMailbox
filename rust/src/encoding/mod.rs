// encoding/mod.rs — Base64 / Base64URL / Base32 / Base16 编解码
// V3.5.3: 统一所有 Base64/Hex 实现到此模块，消除跨模块重复

use base64::Engine;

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
    let cleaned: String = s.chars().filter(|c| !c.is_whitespace()).collect();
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
// Base64URL (纯 Rust API)
// ═══════════════════════════════════════════════════════

/// Base64URL 编码
pub fn base64url_encode(data: &[u8]) -> String {
    base64::engine::general_purpose::URL_SAFE_NO_PAD.encode(data)
}

/// Base64URL 解码
pub fn base64url_decode(s: &str) -> Result<Vec<u8>, String> {
    base64::engine::general_purpose::URL_SAFE_NO_PAD
        .decode(s.as_bytes())
        .map_err(|e| format!("base64url decode: {e}"))
}

// ═══════════════════════════════════════════════════════
// Base32 (RFC 4648) (纯 Rust API)
// ═══════════════════════════════════════════════════════

/// Base32 编码
pub fn base32_encode(data: &[u8]) -> String {
    let mut out = String::with_capacity(data.len().div_ceil(5) * 8);
    let mut bits: u16 = 0;
    let mut bit_count: u16 = 0;
    for &b in data {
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
    out
}

/// Base32 解码
pub fn base32_decode(s: &str) -> Result<Vec<u8>, String> {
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
    Ok(out)
}

// ═══════════════════════════════════════════════════════
// Base16 / Hex (纯 Rust API)
// ═══════════════════════════════════════════════════════

/// Base16 编码（大写）
pub fn base16_encode(data: &[u8]) -> String {
    hex_encode_upper(data)
}

/// Base16 解码
pub fn base16_decode(s: &str) -> Result<Vec<u8>, String> {
    hex_decode(s)
}

// ═══════════════════════════════════════════════════════
// 检测 / 校验 / 尺寸辅助 (纯 Rust API)
// ═══════════════════════════════════════════════════════

/// 检查是否为合法 Base64
pub fn is_valid_base64(s: &str) -> bool {
    let clean: String = s.chars().filter(|c| !c.is_whitespace()).collect();
    if !clean.len().is_multiple_of(4) {
        return false;
    }
    clean
        .trim_end_matches('=')
        .chars()
        .all(|c| c.is_ascii_alphanumeric() || c == '+' || c == '/' || c == '-' || c == '_')
}

/// 自动检测编码格式
pub fn detect_encoding(s: &str) -> &'static str {
    let clean: String = s.chars().filter(|c| !c.is_whitespace()).collect();
    let has_padding = clean.ends_with('=');
    let is_hex_clean = clean
        .trim_end_matches('=')
        .chars()
        .all(|c| c.is_ascii_hexdigit());
    if has_padding {
        "base64"
    } else if is_hex_clean
        && clean.len().is_multiple_of(2)
        && (clean.len() <= 64 || !clean.len().is_multiple_of(4))
    {
        "base16"
    } else if clean.len().is_multiple_of(8)
        && clean
            .chars()
            .all(|c| c.is_ascii_uppercase() || c.is_ascii_digit() || c == '=')
    {
        "base32"
    } else {
        "base64"
    }
}

/// Base64 编码后大小估算
pub fn encoded_size(len: usize) -> usize {
    4 * len.div_ceil(3)
}

/// Base64 解码后大小估算
pub fn decoded_size(len: usize) -> usize {
    3 * (len / 4)
}

// ═══════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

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
        let data = b"Hello World!";
        let encoded = base64url_encode(data);
        let decoded = base64url_decode(&encoded).unwrap();
        assert_eq!(decoded, data);
    }

    #[test]
    fn base32_roundtrip() {
        let data = b"HelloWorld";
        let encoded = base32_encode(data);
        assert!(encoded.len() >= 8);
        let decoded = base32_decode(&encoded).unwrap();
        assert_eq!(decoded, data);
    }

    #[test]
    fn base16_roundtrip() {
        let data = b"Hello";
        let encoded = base16_encode(data);
        assert_eq!(encoded, "48656C6C6F");
        let decoded = base16_decode(&encoded).unwrap();
        assert_eq!(decoded, data);
    }

    #[test]
    fn detect_base64() {
        let b64 = "SGVsbG8=";
        assert!(is_valid_base64(b64));
        assert_eq!(detect_encoding(b64), "base64");
    }
}
