// mbox/mod.rs — Unix MBOX 格式解析器
// 纯 Rust MBOX 解析。

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

/// 邮件解析结果
pub struct MboxMail {
    pub from: String,
    pub to: String,
    pub subject: String,
    pub date: String,
    pub message_id: String,
    pub cc: String,
    pub body: String,
    pub raw: String,
}

/// 解析 MBOX 文件内容，返回邮件数组
pub fn parse(source: &str) -> Vec<MboxMail> {
    let mut mails = Vec::new();
    let mut current: Vec<String> = Vec::new();
    let mut in_message = false;

    for line in source.lines() {
        if line.starts_with("From ") && is_mbox_separator(line) {
            if in_message && !current.is_empty() {
                let raw = current.join("\n");
                if let Some(mail) = parse_mail(&raw) {
                    mails.push(mail);
                }
                current.clear();
            }
            in_message = true;
        }
        if in_message {
            if line.starts_with(">From ") {
                current.push(line[1..].to_string());
            } else {
                current.push(line.to_string());
            }
        }
    }
    if in_message && !current.is_empty() {
        let raw = current.join("\n");
        if let Some(mail) = parse_mail(&raw) {
            mails.push(mail);
        }
    }

    mails
}

pub fn is_mbox_separator(line: &str) -> bool {
    let after_from = &line[5..];
    after_from.contains('@') && after_from.contains(' ')
}

fn parse_mail(raw: &str) -> Option<MboxMail> {
    let (headers_raw, body) = split_headers_body(raw);

    let mut headers = std::collections::HashMap::new();
    let mut current_key = String::new();
    let mut current_value = String::new();

    for line in headers_raw.lines() {
        if line.starts_with(' ') || line.starts_with('\t') {
            current_value.push(' ');
            current_value.push_str(line.trim());
        } else {
            if !current_key.is_empty() {
                headers.insert(current_key.to_lowercase(), current_value.clone());
            }
            if let Some((k, v)) = line.split_once(':') {
                current_key = k.trim().to_string();
                current_value = v.trim().to_string();
            }
        }
    }
    if !current_key.is_empty() {
        headers.insert(current_key.to_lowercase(), current_value);
    }

    Some(MboxMail {
        from: headers.get("from").cloned().unwrap_or_default(),
        to: headers.get("to").cloned().unwrap_or_default(),
        subject: headers.get("subject").cloned().unwrap_or_default(),
        date: headers.get("date").cloned().unwrap_or_default(),
        message_id: headers.get("message-id").cloned().unwrap_or_default(),
        cc: headers.get("cc").cloned().unwrap_or_default(),
        body,
        raw: raw.to_string(),
    })
}

pub fn split_headers_body(raw: &str) -> (String, String) {
    if let Some(pos) = raw.find("\r\n\r\n") {
        (raw[..pos].to_string(), raw[pos + 4..].to_string())
    } else if let Some(pos) = raw.find("\n\n") {
        (raw[..pos].to_string(), raw[pos + 2..].to_string())
    } else {
        (raw.to_string(), String::new())
    }
}

/// 从文件路径解析 MBOX
pub fn parse_file(path: &str) -> Result<Vec<MboxMail>, String> {
    let content = std::fs::read_to_string(path).map_err(|e| format!("cannot read {path}: {e}"))?;
    Ok(parse(&content))
}

/// 检测是否为 MBOX 文件（检查 From_ 行）
pub fn is_mbox(source: &str) -> bool {
    let first_line = source.lines().next().unwrap_or("");
    first_line.starts_with("From ") && first_line.contains('@')
}

/// 提取 MBOX 发件人地址
pub fn extract_address(from_line: &str) -> &str {
    from_line
        .strip_prefix("From ")
        .unwrap_or(from_line)
        .split_whitespace()
        .next()
        .unwrap_or("")
}

/// 清理邮件正文（去除 >From 转义）
pub fn clean_body(body: &str) -> String {
    body.lines()
        .map(|line| {
            if line.starts_with(">From ") {
                &line[1..]
            } else {
                line
            }
        })
        .collect::<Vec<&str>>()
        .join("\n")
}

/// 统计 MBOX 中的邮件数量
pub fn count_mails(source: &str) -> usize {
    source
        .lines()
        .filter(|line| line.starts_with("From ") && is_mbox_separator(line))
        .count()
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_two_mails() {
        let source = concat!(
            "From alice@example.com Mon Jan 01 10:00:00 2024\n",
            "From: alice@example.com\n",
            "To: bob@example.com\n",
            "Subject: Hello\n",
            "\n",
            "Hello from Alice!\n",
            "\n",
            "From bob@example.com Tue Jan 02 11:00:00 2024\n",
            "From: bob@example.com\n",
            "To: alice@example.com\n",
            "Subject: Re: Hello\n",
            "\n",
            "Hello from Bob!\n",
        );
        let mails = parse(source);
        assert_eq!(mails.len(), 2);
        assert_eq!(mails[0].from, "alice@example.com");
        assert_eq!(mails[0].subject, "Hello");
        assert_eq!(mails[1].from, "bob@example.com");
        assert_eq!(mails[1].subject, "Re: Hello");
    }

    #[test]
    fn is_mbox_detection() {
        assert!(is_mbox("From user@host date\nContent..."));
        assert!(!is_mbox("From: sender@test.com\nSubject: Hi"));
    }

    #[test]
    fn extract_address_from_from_line() {
        assert_eq!(
            extract_address("From sender@test.com Mon Jan 01"),
            "sender@test.com"
        );
    }

    #[test]
    fn count_mails_test() {
        let src = "From a@b.com 1\nbody1\n\nFrom c@d.com 2\nbody2\n";
        assert_eq!(count_mails(src), 2);
    }

    #[test]
    fn clean_body_unstashes_from() {
        assert_eq!(clean_body(">From escaped\nnormal"), "From escaped\nnormal");
    }
}
