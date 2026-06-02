// mime/eml.rs — 基于 mail-parser crate 的 EML 解析器
// 纯 Rust EML 解析。
//
// 用 mail-parser 替代自写解析器，获得完整的 RFC 5322/2045/2231 支持，
// 包括 charset 转换、地址解析、Content-ID、嵌套 multipart 递归等。

use mail_parser::{Address, HeaderValue, Message, MessageParser};

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

/// 解析原始 EML 字节 → mail-parser Message
pub fn parse_eml_raw(raw: &[u8]) -> Result<Message<'_>, String> {
    MessageParser::default()
        .parse(raw)
        .ok_or_else(|| "EML 解析失败".to_string())
}

/// 将 mail-parser HeaderValue 转为字符串
pub fn header_to_string(h: &HeaderValue) -> Option<String> {
    match h {
        HeaderValue::Text(s) => Some(s.to_string()),
        HeaderValue::TextList(v) => {
            Some(v.iter().map(|s| s.as_ref()).collect::<Vec<_>>().join(", "))
        }
        HeaderValue::Address(Address::List(addrs)) => {
            let parts: Vec<String> = addrs
                .iter()
                .filter_map(|a| {
                    let name = a.name.as_deref().unwrap_or("");
                    let addr = a.address.as_deref().unwrap_or("");
                    if name.is_empty() {
                        Some(addr.to_string())
                    } else {
                        Some(format!("{} <{}>", name, addr))
                    }
                })
                .collect();
            if parts.is_empty() {
                None
            } else {
                Some(parts.join(", "))
            }
        }
        HeaderValue::Address(Address::Group(groups)) => {
            let parts: Vec<String> = groups
                .iter()
                .flat_map(|g| g.addresses.iter())
                .filter_map(|a| {
                    let name = a.name.as_deref().unwrap_or("");
                    let addr = a.address.as_deref().unwrap_or("");
                    if name.is_empty() {
                        Some(addr.to_string())
                    } else {
                        Some(format!("{} <{}>", name, addr))
                    }
                })
                .collect();
            if parts.is_empty() {
                None
            } else {
                Some(parts.join(", "))
            }
        }
        HeaderValue::DateTime(dt) => Some(format!(
            "{:04}-{:02}-{:02}T{:02}:{:02}:{:02}",
            dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second
        )),
        HeaderValue::ContentType(ct) => {
            let t = ct.c_type.as_ref();
            let s = ct.c_subtype.as_deref().unwrap_or("plain");
            Some(format!("{}/{}", t, s))
        }
        _ => None,
    }
}
