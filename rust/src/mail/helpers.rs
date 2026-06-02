// mail/helpers.rs — 邮件工具函数 (纯 Rust)
// MIME parse/build 等重操作仍由 mime/ 模块处理。

use super::types::*;
use std::collections::HashMap;

// ═══════════════════════════════════════════════════════════
// 地址解析
// ═══════════════════════════════════════════════════════════

/// 解析单个邮件地址
///
/// 支持格式:
/// - "Display Name <email@example.com>"
/// - "email@example.com"
pub fn parse_address(s: &str) -> Option<MailAddress> {
    let s = s.trim();
    if s.is_empty() {
        return None;
    }

    // 尝试 "Name <email>" 格式
    if let (Some(angle_start), Some(angle_end)) = (s.find('<'), s.find('>'))
        && angle_end > angle_start
    {
        let email = s[angle_start + 1..angle_end].trim().to_string();
        let name_part = s[..angle_start].trim();
        let name = if name_part.is_empty() {
            None
        } else {
            let n = name_part.trim_matches('"').trim().to_string();
            if n.is_empty() { None } else { Some(n) }
        };
        return Some(MailAddress {
            name,
            email,
            raw: s.to_string(),
        });
    }

    // 纯邮箱格式
    if s.contains('@') {
        return Some(MailAddress {
            name: None,
            email: s.to_string(),
            raw: s.to_string(),
        });
    }

    None
}

/// 解析地址列表 (逗号分隔，尊重引号内的逗号)
pub fn parse_address_list(s: &str) -> Vec<MailAddress> {
    if s.is_empty() {
        return Vec::new();
    }

    let mut addresses = Vec::new();
    let mut current = String::new();
    let mut in_quote = false;

    for ch in s.chars() {
        match ch {
            '"' => {
                in_quote = !in_quote;
                current.push(ch);
            }
            ',' if !in_quote => {
                if let Some(addr) = parse_address(&current) {
                    addresses.push(addr);
                }
                current.clear();
            }
            _ => current.push(ch),
        }
    }

    if !current.is_empty()
        && let Some(addr) = parse_address(&current)
    {
        addresses.push(addr);
    }

    addresses
}

/// 格式化单个地址
pub fn format_address(email: &str, name: Option<&str>) -> String {
    match name {
        Some(n) if !n.is_empty() => {
            // 需要引号处理特殊字符
            let escaped = n.replace('"', "\\\"");
            if n.chars()
                .any(|c| !c.is_alphanumeric() && !c.is_whitespace() && c != '-' && c != '_')
            {
                format!("\"{}\" <{}>", escaped, email)
            } else {
                format!("{} <{}>", escaped, email)
            }
        }
        _ => email.to_string(),
    }
}

/// 格式化地址列表
pub fn format_address_list(addresses: &[MailAddress]) -> String {
    addresses
        .iter()
        .map(|a| format_address(&a.email, a.name.as_deref()))
        .collect::<Vec<_>>()
        .join(", ")
}

// ═══════════════════════════════════════════════════════════
// 头部解析
// ═══════════════════════════════════════════════════════════

/// 解析邮件头部 (简单 key-value)
///
/// RFC 5322 §2.2.3: 续行以空白开头，附加到前一个头部字段的值
pub fn parse_headers(raw: &str) -> HashMap<String, String> {
    let mut headers: HashMap<String, String> = HashMap::new();
    let mut last_key: Option<String> = None;

    for line in raw.lines() {
        if line.starts_with(' ') || line.starts_with('\t') {
            // 续行
            if let Some(ref key) = last_key
                && let Some(val) = headers.get_mut(key)
            {
                val.push(' ');
                val.push_str(line.trim());
            }
        } else if let Some((key, value)) = line.split_once(':') {
            let key = normalize_header_key(key.trim());
            let value = value.trim().to_string();
            last_key = Some(key.clone());
            headers.insert(key, value);
        } else if line.is_empty() {
            break;
        }
    }

    headers
}

/// 标准化头部 key (首字母大写, 连字符分隔)
fn normalize_header_key(key: &str) -> String {
    key.split('-')
        .map(|part| {
            let mut chars = part.chars();
            match chars.next() {
                None => String::new(),
                Some(first) => {
                    let upper: String = first.to_uppercase().collect();
                    upper + &chars.as_str().to_lowercase()
                }
            }
        })
        .collect::<Vec<_>>()
        .join("-")
}

// ═══════════════════════════════════════════════════════════
// 正文提取
// ═══════════════════════════════════════════════════════════

/// 从 MIME 部件树中提取纯文本正文
pub fn get_text_body(parts: &[MailPart]) -> Option<String> {
    for part in parts {
        if part.content_type.starts_with("text/plain") {
            return Some(decode_part_content(part));
        }
        if !part.parts.is_empty()
            && let Some(body) = get_text_body(&part.parts)
        {
            return Some(body);
        }
    }
    None
}

/// 从 MIME 部件树中提取 HTML 正文
pub fn get_html_body(parts: &[MailPart]) -> Option<String> {
    for part in parts {
        if part.content_type.starts_with("text/html") {
            return Some(decode_part_content(part));
        }
        if !part.parts.is_empty()
            && let Some(body) = get_html_body(&part.parts)
        {
            return Some(body);
        }
    }
    None
}

/// 解码 MIME 部件内容 (base64 / quoted-printable / 7bit / 8bit)
fn decode_part_content(part: &MailPart) -> String {
    let raw = match std::str::from_utf8(&part.content) {
        Ok(s) => s,
        Err(_) => return String::from_utf8_lossy(&part.content).to_string(),
    };

    match part.encoding.to_lowercase().as_str() {
        "base64" => crate::encoding::base64_decode(raw)
            .map(|bytes| String::from_utf8_lossy(&bytes).to_string())
            .unwrap_or_default(),
        "quoted-printable" => decode_quoted_printable(raw),
        _ => raw.to_string(),
    }
}

/// 解码 quoted-printable 编码
fn decode_quoted_printable(s: &str) -> String {
    let mut result = Vec::new();
    let bytes = s.as_bytes();
    let mut i = 0;

    while i < bytes.len() {
        if bytes[i] == b'='
            && i + 2 < bytes.len()
            && let (Some(hi), Some(lo)) = (hex_val(bytes[i + 1]), hex_val(bytes[i + 2]))
        {
            result.push(hi * 16 + lo);
            i += 3;
            continue;
        }
        if bytes[i] == b'\r' || bytes[i] == b'\n' {
            // 软换行
            i += 1;
            continue;
        }
        result.push(bytes[i]);
        i += 1;
    }

    String::from_utf8_lossy(&result).to_string()
}

fn hex_val(b: u8) -> Option<u8> {
    match b {
        b'0'..=b'9' => Some(b - b'0'),
        b'a'..=b'f' => Some(b - b'a' + 10),
        b'A'..=b'F' => Some(b - b'A' + 10),
        _ => None,
    }
}

// ═══════════════════════════════════════════════════════════
// 附件管理
// ═══════════════════════════════════════════════════════════

/// 从 MIME 部件树中提取附件
pub fn extract_attachments(parts: &[MailPart]) -> Vec<MailAttachment> {
    let mut attachments = Vec::new();
    for part in parts {
        if let Some(ref filename) = part.filename {
            attachments.push(MailAttachment {
                filename: Some(filename.clone()),
                content_type: part.content_type.clone(),
                encoding: part.encoding.clone(),
                content: part.content.clone(),
                size: part.content.len(),
                content_id: part.content_id.clone(),
            });
        }
        if !part.parts.is_empty() {
            attachments.extend(extract_attachments(&part.parts));
        }
    }
    attachments
}

/// 计算附件总大小
pub fn attachments_total_size(attachments: &[MailAttachment]) -> usize {
    attachments.iter().map(|a| a.size).sum()
}

// ═══════════════════════════════════════════════════════════
// MIME 类型猜测
// ═══════════════════════════════════════════════════════════

/// 根据文件扩展名猜测 MIME 类型
pub fn guess_mime_type(filename: &str) -> &'static str {
    let ext = match filename.rfind('.') {
        Some(pos) => &filename[pos + 1..],
        None => return "application/octet-stream",
    };

    match ext.to_lowercase().as_str() {
        "txt" => "text/plain",
        "html" | "htm" => "text/html",
        "css" => "text/css",
        "js" => "application/javascript",
        "json" => "application/json",
        "xml" => "application/xml",
        "pdf" => "application/pdf",
        "zip" => "application/zip",
        "gz" => "application/gzip",
        "tar" => "application/x-tar",
        "rar" => "application/vnd.rar",
        "doc" => "application/msword",
        "docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "xls" => "application/vnd.ms-excel",
        "xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "ppt" => "application/vnd.ms-powerpoint",
        "pptx" => "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        "jpg" | "jpeg" => "image/jpeg",
        "png" => "image/png",
        "gif" => "image/gif",
        "bmp" => "image/bmp",
        "svg" => "image/svg+xml",
        "webp" => "image/webp",
        "mp3" => "audio/mpeg",
        "wav" => "audio/wav",
        "mp4" => "video/mp4",
        "avi" => "video/x-msvideo",
        "mkv" => "video/x-matroska",
        "eml" => "message/rfc822",
        _ => "application/octet-stream",
    }
}

// ═══════════════════════════════════════════════════════════
// 验证
// ═══════════════════════════════════════════════════════════

/// 验证发送邮件的必要字段
pub fn validate_send(
    to: Option<&str>,
    subject: Option<&str>,
    body: Option<&str>,
) -> Result<(), String> {
    match to {
        None | Some("") => return Err("at least one recipient is required".to_string()),
        _ => {}
    }
    if subject.unwrap_or("").is_empty() && body.unwrap_or("").is_empty() {
        return Err("subject or body is required".to_string());
    }
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 消息 ID 生成
// ═══════════════════════════════════════════════════════════

/// 生成 RFC 2822 Message-ID
pub fn generate_message_id(domain: &str) -> String {
    use std::time::{SystemTime, UNIX_EPOCH};
    let ts = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos();
    format!(
        "<{:x}.{:x}@{}>",
        ts >> 64,
        ts & 0xFFFFFFFFFFFFFFFFu128,
        domain
    )
}

// ═══════════════════════════════════════════════════════════
// 回复/转发构造
// ═══════════════════════════════════════════════════════════

/// 构造回复消息
pub fn build_reply(original: &MailMessage, params: &ReplyParams) -> MailMessage {
    let subject = original.subject.as_deref().unwrap_or("");
    let reply_subject = if subject.to_lowercase().starts_with("re:") {
        subject.to_string()
    } else {
        format!("Re: {}", subject)
    };

    let in_reply_to = params
        .in_reply_to
        .clone()
        .or_else(|| original.message_id.clone());

    let body = params.body.as_deref().unwrap_or("");
    let quoted = if params.include_original {
        quote_original(original)
    } else {
        String::new()
    };

    let reply_body = if !body.is_empty() && !quoted.is_empty() {
        Some(format!("{}\n\n{}", body, quoted))
    } else if !body.is_empty() {
        Some(body.to_string())
    } else if !quoted.is_empty() {
        Some(quoted)
    } else {
        None
    };

    MailMessage {
        to: original.from.clone(),
        subject: Some(reply_subject),
        in_reply_to,
        body: reply_body,
        ..Default::default()
    }
}

/// 构造转发消息
pub fn build_forward(original: &MailMessage, params: &ForwardParams) -> MailMessage {
    let subject = original.subject.as_deref().unwrap_or("");
    let fwd_subject = if subject.to_lowercase().starts_with("fwd:") {
        subject.to_string()
    } else {
        format!("Fwd: {}", subject)
    };

    let mut attachments = Vec::new();
    if params.include_attachments {
        attachments = original.attachments.clone();
    }

    MailMessage {
        to: Some(params.to.clone()),
        subject: Some(fwd_subject),
        in_reply_to: original.message_id.clone(),
        attachments,
        ..Default::default()
    }
}

/// 引用原文 (用于回复)
fn quote_original(message: &MailMessage) -> String {
    let from = message.from.as_deref().unwrap_or("Unknown");
    let date = message.date.as_deref().unwrap_or("unknown date");

    let body = message
        .body
        .as_deref()
        .or(message.body_html.as_deref())
        .unwrap_or("");

    let mut lines = vec![format!("On {}, {} wrote:", date, from)];
    for line in body.lines() {
        lines.push(format!("> {}", line));
    }

    lines.join("\n")
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_address_simple() {
        let addr = parse_address("user@example.com").unwrap();
        assert_eq!(addr.email, "user@example.com");
        assert!(addr.name.is_none());
    }

    #[test]
    fn test_parse_address_with_name() {
        let addr = parse_address("John Doe <john@example.com>").unwrap();
        assert_eq!(addr.email, "john@example.com");
        assert_eq!(addr.name.as_deref(), Some("John Doe"));
    }

    #[test]
    fn test_parse_address_quoted_name() {
        let addr = parse_address("\"Doe, John\" <john@example.com>").unwrap();
        assert_eq!(addr.email, "john@example.com");
        assert_eq!(addr.name.as_deref(), Some("Doe, John"));
    }

    #[test]
    fn test_parse_address_list() {
        let addrs = parse_address_list("a@b.com, \"Name\" <c@d.com>, e@f.com");
        assert_eq!(addrs.len(), 3);
        assert_eq!(addrs[0].email, "a@b.com");
        assert_eq!(addrs[1].name.as_deref(), Some("Name"));
        assert_eq!(addrs[2].email, "e@f.com");
    }

    #[test]
    fn test_parse_address_list_with_quoted_comma() {
        let addrs = parse_address_list("\"Last, First\" <a@b.com>, c@d.com");
        assert_eq!(addrs.len(), 2);
        assert_eq!(addrs[0].name.as_deref(), Some("Last, First"));
    }

    #[test]
    fn test_format_address() {
        assert_eq!(format_address("a@b.com", None), "a@b.com");
        assert_eq!(format_address("a@b.com", Some("John")), "John <a@b.com>");
        assert_eq!(
            format_address("a@b.com", Some("Doe, John")),
            "\"Doe, John\" <a@b.com>"
        );
    }

    #[test]
    fn test_parse_headers() {
        let raw = "From: sender@example.com\r\nTo: recv@example.com\r\nSubject: Test\r\n";
        let headers = parse_headers(raw);
        assert_eq!(headers.get("From").unwrap(), "sender@example.com");
        assert_eq!(headers.get("To").unwrap(), "recv@example.com");
        assert_eq!(headers.get("Subject").unwrap(), "Test");
    }

    #[test]
    fn test_parse_headers_continuation() {
        let raw = "X-Long: first part\r\n second part\r\n third part\r\n";
        let headers = parse_headers(raw);
        assert_eq!(
            headers.get("X-Long").unwrap(),
            "first part second part third part"
        );
    }

    #[test]
    fn test_guess_mime_type() {
        assert_eq!(guess_mime_type("photo.jpg"), "image/jpeg");
        assert_eq!(guess_mime_type("doc.pdf"), "application/pdf");
        assert_eq!(guess_mime_type("readme.txt"), "text/plain");
        assert_eq!(guess_mime_type("unknown.xyz"), "application/octet-stream");
    }

    #[test]
    fn test_validate_send() {
        assert!(validate_send(Some("a@b.com"), Some("subj"), None).is_ok());
        assert!(validate_send(Some("a@b.com"), None, Some("body")).is_ok());
        assert!(validate_send(None, Some("subj"), Some("body")).is_err());
        assert!(validate_send(Some(""), Some("subj"), Some("body")).is_err());
        assert!(validate_send(Some("a@b.com"), None, None).is_err());
    }

    #[test]
    fn test_generate_message_id() {
        let id = generate_message_id("example.com");
        assert!(id.starts_with('<'));
        assert!(id.ends_with("@example.com>"));
    }

    #[test]
    fn test_quote_original() {
        let msg = MailMessage {
            from: Some("sender@test.com".to_string()),
            date: Some("2026-01-01".to_string()),
            body: Some("Hello\nWorld".to_string()),
            ..Default::default()
        };
        let quoted = quote_original(&msg);
        assert!(quoted.contains("On 2026-01-01, sender@test.com wrote:"));
        assert!(quoted.contains("> Hello"));
        assert!(quoted.contains("> World"));
    }

    #[test]
    fn test_build_reply() {
        let original = MailMessage {
            from: Some("sender@test.com".to_string()),
            subject: Some("Test Subject".to_string()),
            message_id: Some("<msg123@test.com>".to_string()),
            body: Some("Original body".to_string()),
            ..Default::default()
        };
        let reply = build_reply(
            &original,
            &ReplyParams {
                body: Some("My reply".to_string()),
                include_original: true,
                ..Default::default()
            },
        );
        assert_eq!(reply.to.as_deref(), Some("sender@test.com"));
        assert_eq!(reply.subject.as_deref(), Some("Re: Test Subject"));
        assert!(reply.body.as_ref().unwrap().contains("My reply"));
        assert!(reply.body.as_ref().unwrap().contains("> Original body"));
    }

    #[test]
    fn test_build_forward() {
        let original = MailMessage {
            subject: Some("Original".to_string()),
            message_id: Some("<msg@test.com>".to_string()),
            ..Default::default()
        };
        let fwd = build_forward(
            &original,
            &ForwardParams {
                to: "dest@test.com".to_string(),
                ..Default::default()
            },
        );
        assert_eq!(fwd.to.as_deref(), Some("dest@test.com"));
        assert_eq!(fwd.subject.as_deref(), Some("Fwd: Original"));
    }
}
