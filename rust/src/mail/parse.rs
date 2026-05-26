// mail/parse.rs — 纯 Rust MIME 解析器（产出 MailPart 树，无 Lua 依赖）
//
// 供 protocol/imap 在 fetch 时提取附件，替代之前硬编码的 Vec::new()。
// 复用 mime/parse.rs 中的公开工具函数做底层解码。

use super::types::*;
use crate::mime::parse::{
    mime_decode_content, mime_decode_header_word, mime_is_multipart, mime_parse_content_type,
    split_headers_body,
};
use std::collections::HashMap;

/// 从原始邮件字节解析出 MailMessage（含附件）
pub fn parse_raw_email(raw: &[u8]) -> MailMessage {
    let text = String::from_utf8_lossy(raw);
    let (headers_raw, body) = split_headers_body(&text);
    let headers = parse_header_map(&headers_raw);

    let ct_raw = headers.get("Content-Type").map(|s| s.as_str()).unwrap_or("text/plain");
    let (ct_type, ct_subtype, ct_params) = mime_parse_content_type(ct_raw);
    let full_type = format!("{ct_type}/{ct_subtype}");

    let mut msg = MailMessage {
        from: headers.get("From").cloned(),
        to: headers.get("To").cloned(),
        cc: headers.get("Cc").cloned(),
        bcc: headers.get("Bcc").cloned(),
        subject: headers.get("Subject").cloned().map(|s| mime_decode_header_word(&s)),
        date: headers.get("Date").cloned(),
        message_id: headers.get("Message-ID").cloned(),
        in_reply_to: headers.get("In-Reply-To").cloned(),
        references: headers.get("References").cloned(),
        headers: headers.clone(),
        ..Default::default()
    };

    if mime_is_multipart(&ct_type) {
        // multipart: 递归解析子部件
        if let Some(boundary) = ct_params.iter().find(|(k, _)| k == "boundary").map(|(_, v)| v.as_str()) {
            let parts = parse_multipart_parts(&body, boundary);
            msg.body = find_text_body(&parts);
            msg.body_html = find_html_body(&parts);
            msg.attachments = extract_attachment_info(&parts);
            msg.parts = parts;
        }
    } else if full_type.starts_with("text/") {
        // 单体 text
        let encoding = headers.get("Content-Transfer-Encoding").map(|s| s.as_str()).unwrap_or("7bit");
        let decoded = mime_decode_content(&body, encoding);
        if ct_subtype == "html" {
            msg.body_html = Some(decoded);
        } else {
            msg.body = Some(decoded);
        }
    } else {
        // 单体非 text（如 application/octet-stream）
        msg.attachments = extract_single_attachment(&headers, &body);
    }

    msg
}

/// 递归解析 multipart 子部件
fn parse_multipart_parts(body: &str, boundary: &str) -> Vec<MailPart> {
    let delimiter = format!("--{boundary}");
    let end_marker = format!("--{boundary}--");
    let normalized = body.replace("\r\n", "\n").replace('\r', "\n");
    let mut parts = Vec::new();
    let mut current = String::new();
    let mut in_part = false;

    for line in normalized.lines() {
        if line == delimiter {
            if in_part && !current.is_empty() {
                parts.push(parse_single_part(&current));
                current.clear();
            }
            in_part = true;
        } else if line == end_marker {
            if in_part && !current.is_empty() {
                parts.push(parse_single_part(&current));
                current.clear();
            }
            in_part = false;
        } else if in_part {
            if !current.is_empty() {
                current.push('\n');
            }
            current.push_str(line);
        }
    }
    if in_part && !current.is_empty() {
        parts.push(parse_single_part(&current));
    }

    parts
}

/// 解析单个 MIME 部件
fn parse_single_part(raw: &str) -> MailPart {
    let (headers_raw, body) = split_headers_body(raw);
    let headers = parse_header_map(&headers_raw);

    let ct_raw = headers.get("Content-Type").map(|s| s.as_str()).unwrap_or("text/plain");
    let (ct_type, ct_subtype, ct_params) = mime_parse_content_type(ct_raw);
    let full_type = format!("{ct_type}/{ct_subtype}");

    let encoding = headers
        .get("Content-Transfer-Encoding")
        .cloned()
        .unwrap_or_else(|| "7bit".to_string());

    // 从 Content-Disposition 或 Content-Type 提取 filename
    let filename = extract_filename(&headers, &ct_params);

    let content_id = headers.get("Content-ID").cloned();

    let mut part = MailPart {
        content_type: full_type.clone(),
        encoding: encoding.clone(),
        content: body.as_bytes().to_vec(),
        headers,
        filename,
        content_id,
        parts: Vec::new(),
    };

    // multipart/* 递归
    if mime_is_multipart(&ct_type) {
        if let Some(boundary) = ct_params.iter().find(|(k, _)| k == "boundary").map(|(_, v)| v.as_str()) {
            part.parts = parse_multipart_parts(&body, boundary);
        }
    }

    part
}

/// 从 Content-Disposition 或 Content-Type 参数提取文件名
fn extract_filename(headers: &HashMap<String, String>, ct_params: &[(String, String)]) -> Option<String> {
    // 优先 Content-Disposition: attachment; filename="..."
    if let Some(cd) = headers.get("Content-Disposition") {
        for seg in cd.split(';') {
            let trimmed = seg.trim();
            if trimmed.starts_with("filename") {
                if let Some(val) = trimmed.split_once('=').map(|(_, v)| v.trim().trim_matches('"')) {
                    if !val.is_empty() {
                        return Some(mime_decode_header_word(val));
                    }
                }
            }
        }
    }
    // 回退 Content-Type: name="..."
    ct_params
        .iter()
        .find(|(k, _)| k == "name")
        .map(|(_, v)| mime_decode_header_word(v))
        .filter(|v| !v.is_empty())
}

/// 解析头部为 HashMap（key 标准化为首字母大写）
fn parse_header_map(raw: &str) -> HashMap<String, String> {
    let mut headers: HashMap<String, String> = HashMap::new();
    let mut last_key: Option<String> = None;

    for line in raw.lines() {
        if line.starts_with(' ') || line.starts_with('\t') {
            // 续行
            if let Some(ref key) = last_key {
                if let Some(val) = headers.get_mut(key) {
                    val.push(' ');
                    val.push_str(line.trim());
                }
            }
        } else if let Some((key, value)) = line.split_once(':') {
            let key = normalize_header_key(key.trim());
            let value = value.trim().to_string();
            last_key = Some(key.clone());
            headers.insert(key, value);
        }
    }

    headers
}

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

/// 递归查找 text/plain 正文
fn find_text_body(parts: &[MailPart]) -> Option<String> {
    for part in parts {
        if part.content_type.starts_with("text/plain") {
            return Some(decode_part_text(part));
        }
        if !part.parts.is_empty() {
            if let Some(body) = find_text_body(&part.parts) {
                return Some(body);
            }
        }
    }
    None
}

/// 递归查找 text/html 正文
fn find_html_body(parts: &[MailPart]) -> Option<String> {
    for part in parts {
        if part.content_type.starts_with("text/html") {
            return Some(decode_part_text(part));
        }
        if !part.parts.is_empty() {
            if let Some(body) = find_html_body(&part.parts) {
                return Some(body);
            }
        }
    }
    None
}

/// 解码文本部件内容
fn decode_part_text(part: &MailPart) -> String {
    let raw = String::from_utf8_lossy(&part.content);
    mime_decode_content(&raw, &part.encoding)
}

/// 从部件树提取附件元信息（不含内容，仅 filename/type/size）
fn extract_attachment_info(parts: &[MailPart]) -> Vec<MailAttachment> {
    let mut attachments = Vec::new();
    for part in parts {
        if part.filename.is_some() {
            attachments.push(MailAttachment {
                filename: part.filename.clone(),
                content_type: part.content_type.clone(),
                encoding: part.encoding.clone(),
                content: part.content.clone(),
                size: part.content.len(),
            });
        }
        if !part.parts.is_empty() {
            attachments.extend(extract_attachment_info(&part.parts));
        }
    }
    attachments
}

/// 从单体非 text 邮件提取附件
fn extract_single_attachment(headers: &HashMap<String, String>, body: &str) -> Vec<MailAttachment> {
    let ct = headers.get("Content-Type").map(|s| s.as_str()).unwrap_or("application/octet-stream");
    let (_, _, ct_params) = mime_parse_content_type(ct);
    let encoding = headers.get("Content-Transfer-Encoding").cloned().unwrap_or_else(|| "7bit".to_string());
    let filename = extract_filename(headers, &ct_params);
    if filename.is_some() {
        vec![MailAttachment {
            filename,
            content_type: ct.to_string(),
            encoding,
            content: body.as_bytes().to_vec(),
            size: body.len(),
        }]
    } else {
        Vec::new()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_simple_text_email() {
        let raw = b"From: sender@test.com\r\nTo: recv@test.com\r\nSubject: Hello\r\n\r\nBody text";
        let msg = parse_raw_email(raw);
        assert_eq!(msg.from.as_deref(), Some("sender@test.com"));
        assert_eq!(msg.subject.as_deref(), Some("Hello"));
        assert_eq!(msg.body.as_deref(), Some("Body text"));
        assert!(msg.attachments.is_empty());
    }

    #[test]
    fn test_parse_multipart_with_attachment() {
        let raw = b"From: a@b.com\r\nSubject: Test\r\n\
            Content-Type: multipart/mixed; boundary=\"BOUND\"\r\n\r\n\
            --BOUND\r\n\
            Content-Type: text/plain\r\n\r\n\
            Hello\r\n\
            --BOUND\r\n\
            Content-Type: application/pdf\r\n\
            Content-Disposition: attachment; filename=\"doc.pdf\"\r\n\r\n\
            PDFDATA\r\n\
            --BOUND--\r\n";
        let msg = parse_raw_email(raw);
        assert_eq!(msg.body.as_deref(), Some("Hello"));
        assert_eq!(msg.attachments.len(), 1);
        assert_eq!(msg.attachments[0].filename.as_deref(), Some("doc.pdf"));
        assert_eq!(msg.attachments[0].content_type, "application/pdf");
    }

    #[test]
    fn test_parse_no_boundary() {
        let raw = b"From: a@b.com\r\nContent-Type: text/html\r\n\r\n<b>Bold</b>";
        let msg = parse_raw_email(raw);
        assert_eq!(msg.body_html.as_deref(), Some("<b>Bold</b>"));
    }
}
