// mime/parse.rs — MIME 解析
// 纯 Rust MIME 解析。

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

/// Q-encoding 字节解码（共用逻辑，不处理 _→space、不处理软换行）
pub fn decode_q_bytes(s: &str) -> String {
    let sb = s.as_bytes();
    let mut out = Vec::new();
    let mut i = 0;
    while i < sb.len() {
        if sb[i] == b'='
            && i + 2 < sb.len()
            && let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16)
        {
            out.push(hex);
            i += 3;
            continue;
        }
        out.push(sb[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).to_string()
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    // ── decode_header_word (RFC 2047) ──

    #[test]
    fn header_decode_plain_text_passthrough() {
        let v = mime_decode_header_word("Simple Subject");
        assert_eq!(v, "Simple Subject");
    }

    #[test]
    fn header_decode_b_encoding_hello() {
        let v = mime_decode_header_word("=?utf-8?B?aGVsbG8=?=");
        assert_eq!(v, "hello");
    }

    #[test]
    fn header_decode_b_encoding_chinese() {
        let v = mime_decode_header_word("=?utf-8?B?5rWL6K+V?=");
        assert!(v.contains("测试"));
    }

    #[test]
    fn header_decode_q_encoding_hello() {
        let v = mime_decode_header_word("=?utf-8?Q?hello_world?=");
        assert_eq!(v, "hello world");
    }

    #[test]
    fn header_decode_mixed_text_and_encoded() {
        let v = mime_decode_header_word("Hello =?utf-8?B?5rGf5rW3?= World");
        assert!(v.starts_with("Hello "));
        assert!(v.ends_with(" World"));
    }

    // ── split_headers_body ──

    #[test]
    fn split_crlf_crlf() {
        let (h, b) = split_headers_body("From: a\r\nTo: b\r\n\r\nBody text");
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
        let parts = split_header_params("text/plain; name=\"file;name.txt\"");
        assert_eq!(parts.len(), 2);
        assert!(parts[1].contains("file;name.txt"));
    }

    // ── mime_parse_content_type ──

    #[test]
    fn ct_plain_text() {
        let (t, s, p) = mime_parse_content_type("text/plain");
        assert_eq!(t, "text");
        assert_eq!(s, "plain");
        assert!(p.is_empty());
    }

    #[test]
    fn ct_with_charset() {
        let (t, s, p) = mime_parse_content_type("text/html; charset=utf-8");
        assert_eq!(t, "text");
        assert_eq!(s, "html");
        assert_eq!(p[0].0, "charset");
        assert_eq!(p[0].1, "utf-8");
    }

    #[test]
    fn ct_multipart_with_boundary() {
        let (t, _, p) = mime_parse_content_type("multipart/mixed; boundary=\"abc123\"");
        assert_eq!(t, "multipart");
        assert_eq!(p[0].0, "boundary");
        assert_eq!(p[0].1, "abc123");
    }

    #[test]
    fn ct_empty_defaults_to_text_plain() {
        let (t, s, _) = mime_parse_content_type("");
        assert_eq!(t, "text");
        assert_eq!(s, "plain");
    }

    // ── mime_decode_content ──

    #[test]
    fn decode_content_plain() {
        assert_eq!(mime_decode_content("Hello World", "7bit"), "Hello World");
    }

    #[test]
    fn decode_content_base64() {
        assert_eq!(
            mime_decode_content("SGVsbG8gV29ybGQ=", "base64"),
            "Hello World"
        );
    }

    #[test]
    fn decode_content_qp() {
        assert_eq!(
            mime_decode_content("Hello=20World", "quoted-printable"),
            "Hello World"
        );
    }

    #[test]
    fn decode_content_qp_with_soft_break() {
        assert_eq!(
            mime_decode_content("Hello=\r\nWorld", "quoted-printable"),
            "HelloWorld"
        );
    }
}
