// protocol/imap/mod.rs — IMAP 协议会话（基于 imap v3 + rustls-connector）
pub mod idle;
pub mod types;

use std::net::TcpStream;
use std::time::Duration;

/// IMAP 会话，持有 TLS 连接和登录状态
pub struct ImapSession {
    pub host: String,
    pub port: u16,
    pub username: String,
    session: Option<imap::Session<rustls_connector::TlsStream<TcpStream>>>,
}

impl ImapSession {
    pub fn new(host: &str, port: u16, username: &str) -> Self {
        Self {
            host: host.to_string(),
            port,
            username: username.to_string(),
            session: None,
        }
    }

    pub fn connected(&self) -> bool {
        self.session.is_some()
    }

    pub fn connect(&mut self, password: &str) -> Result<(), String> {
        let target = format!("{}@{}:{}", self.username, self.host, self.port);

        // Sentinel 检查：失败次数锁定（Fail Open — 未初始化或内部错误放行）
        if let Some(sentinel) = crate::sentinel::try_global_sentinel() {
            match sentinel.is_blocked(&target, crate::sentinel::SentinelAction::ImapConnect) {
                Ok(Some(expires_at)) => {
                    let remaining = expires_at.saturating_sub(crate::now());
                    return Err(format!("账户暂时被锁定，请 {remaining} 秒后重试"));
                }
                Ok(None) => {}
                Err(e) => tracing::warn!("Sentinel 检查失败（Fail Open）: {e}"),
            }
        }

        let kind = match self.do_connect(password) {
            Ok(()) => ConnectOutcome::Success,
            Err(err) => classify_connect_error(&err),
        };

        if let Some(sentinel) = crate::sentinel::try_global_sentinel() {
            let action_result = match kind {
                ConnectOutcome::Success => crate::sentinel::SentinelActionResult::Success,
                ConnectOutcome::AuthFailure => crate::sentinel::SentinelActionResult::Failed,
                // 网络 / TLS / 超时类故障不消耗密码错误配额
                ConnectOutcome::Infrastructure => {
                    tracing::debug!("IMAP 基础设施错误，不计入认证失败计数: target={target}");
                    crate::sentinel::SentinelActionResult::Success
                }
            };
            if let Err(e) = sentinel.report_activity(
                &target,
                crate::sentinel::SentinelAction::ImapConnect,
                action_result,
            ) {
                tracing::warn!("Sentinel 报告失败: {e}");
            }
        }

        match kind {
            ConnectOutcome::Success => Ok(()),
            ConnectOutcome::AuthFailure => Err("IMAP 登录失败：用户名或密码错误".to_string()),
            ConnectOutcome::Infrastructure => Err("IMAP 登录失败：网络或 TLS 错误".to_string()),
        }
    }

    fn do_connect(&mut self, password: &str) -> Result<(), String> {
        let tcp = TcpStream::connect((self.host.as_str(), self.port))
            .map_err(|e| format!("IMAP TCP connect: {e}"))?;
        tcp.set_read_timeout(Some(Duration::from_secs(30)))
            .map_err(|e| format!("TCP timeout: {e}"))?;
        let connector = rustls_connector::RustlsConnector::new_with_native_certs()
            .map_err(|e| format!("TLS connector: {e}"))?;
        let tls_stream = connector
            .connect(&self.host, tcp)
            .map_err(|e| format!("TLS handshake: {e}"))?;
        let client = imap::Client::new(tls_stream);
        let session = client
            .login(&self.username, password)
            .map_err(|(e, _)| format!("IMAP login: {e}"))?;
        self.session = Some(session);
        Ok(())
    }

    pub fn select(&mut self, folder: &str) -> Result<(), String> {
        let session = self.session.as_mut().ok_or("not connected")?;
        session.select(folder).map_err(|e| format!("select: {e}"))?;
        Ok(())
    }

    pub fn fetch_messages(
        &mut self,
        folder: &str,
        opts: &types::FetchOptions,
    ) -> Result<Vec<types::ImapMail>, String> {
        let session = self.session.as_mut().ok_or("not connected")?;
        session.select(folder).map_err(|e| format!("select: {e}"))?;

        let limit = opts.limit.min(100);
        let offset = opts.offset;

        let uids: Vec<String> = session
            .uid_search("ALL")
            .map_err(|e| format!("search: {e}"))?
            .into_iter()
            .map(|u| u.to_string())
            .collect();

        let start = (offset as usize).min(uids.len());
        let end = (start + limit as usize).min(uids.len());
        let subset = &uids[start..end];

        if subset.is_empty() {
            return Ok(Vec::new());
        }

        let uid_range = subset.join(",");
        let fetch_cmd = "(UID FLAGS INTERNALDATE RFC822.SIZE ENVELOPE BODY.PEEK[])";

        let fetches = session
            .uid_fetch(uid_range, fetch_cmd)
            .map_err(|e| format!("fetch: {e}"))?;

        let mails: Vec<types::ImapMail> = fetches
            .iter()
            .map(|m| {
                let uid = m.uid.map(|u| u.to_string()).unwrap_or_default();

                // 辅助函数：将 Cow<[u8]> 转为 &str
                fn cow_bytes_to_str(b: &[u8]) -> &str {
                    std::str::from_utf8(b).unwrap_or("")
                }

                let from = m
                    .envelope()
                    .and_then(|e| e.from.as_ref())
                    .and_then(|addrs| addrs.first())
                    .map(|a| {
                        let name = a.name.as_deref().map(cow_bytes_to_str).unwrap_or("");
                        let email_addr = format_addr(
                            a.mailbox.as_deref().map(cow_bytes_to_str),
                            a.host.as_deref().map(cow_bytes_to_str),
                        );
                        if name.is_empty() {
                            email_addr
                        } else {
                            format!("{name} {email_addr}")
                        }
                    })
                    .unwrap_or_default();
                let to = m
                    .envelope()
                    .and_then(|e| e.to.as_ref())
                    .and_then(|addrs| addrs.first())
                    .map(|a| {
                        format_addr(
                            a.mailbox.as_deref().map(cow_bytes_to_str),
                            a.host.as_deref().map(cow_bytes_to_str),
                        )
                    })
                    .unwrap_or_default();
                let cc = m
                    .envelope()
                    .and_then(|e| e.cc.as_ref())
                    .and_then(|addrs| addrs.first())
                    .map(|a| {
                        format_addr(
                            a.mailbox.as_deref().map(cow_bytes_to_str),
                            a.host.as_deref().map(cow_bytes_to_str),
                        )
                    });
                let subject = m
                    .envelope()
                    .and_then(|e| e.subject.as_ref())
                    .map(|s| cow_bytes_to_str(s).to_string())
                    .unwrap_or_default();
                let date = m
                    .envelope()
                    .and_then(|e| e.date.as_ref())
                    .map(|d| cow_bytes_to_str(d).to_string());
                let raw_body = m.body();
                let body = raw_body.map(|b| String::from_utf8_lossy(b).to_string());
                let flags = m.flags().iter().map(|f| format!("{f}")).collect();

                // 解析 MIME 提取附件（有 body 数据时才解析，避免空邮件开销）
                let attachments = raw_body
                    .map(|b| {
                        let parsed = crate::mail::parse::parse_raw_email(b);
                        parsed
                            .attachments
                            .into_iter()
                            .map(|a| types::AttachmentInfo {
                                filename: a.filename.unwrap_or_default(),
                                mime_type: a.content_type,
                                size: a.size as u64,
                                content_id: a.content_id,
                                content: a.content,
                            })
                            .collect::<Vec<_>>()
                    })
                    .unwrap_or_default();

                types::ImapMail {
                    id: uid,
                    from,
                    to,
                    cc,
                    subject,
                    body,
                    date,
                    flags,
                    attachments,
                }
            })
            .collect();

        Ok(mails)
    }

    pub fn search_ids(&mut self, query: &str) -> Result<Vec<String>, String> {
        // 零信任：校验输入长度和危险字符，防止 IMAP 命令注入
        if query.len() > 4096 {
            return Err("搜索查询过长（最大 4096 字符）".into());
        }
        if query.contains('\n') || query.contains('\r') || query.contains('\0') {
            return Err("搜索查询包含非法字符（换行/空字节）".into());
        }
        let session = self.session.as_mut().ok_or("not connected")?;
        let uids = session
            .uid_search(query)
            .map_err(|e| format!("search: {e}"))?;
        Ok(uids.into_iter().map(|u| u.to_string()).collect())
    }

    pub fn set_flags(&mut self, ids: &[String], flags: &[String]) -> Result<(), String> {
        let session = self.session.as_mut().ok_or("not connected")?;
        let flag_str = flags.join(" ");
        for id in ids {
            session
                .uid_store(id, format!("FLAGS ({flag_str})"))
                .map_err(|e| format!("store flags: {e}"))?;
        }
        Ok(())
    }
}

fn format_addr(mailbox: Option<&str>, host: Option<&str>) -> String {
    match (mailbox, host) {
        (Some(mb), Some(h)) => format!("{mb}@{h}"),
        (Some(mb), None) => mb.to_string(),
        _ => String::new(),
    }
}

/// IMAP 连接结果分类 — 仅"密码错"会消耗 Sentinel 失败配额
#[derive(Debug, PartialEq, Eq)]
enum ConnectOutcome {
    Success,
    AuthFailure,
    Infrastructure,
}

fn classify_connect_error(err: &str) -> ConnectOutcome {
    let lower = err.to_lowercase();
    if lower.contains("imap login") {
        ConnectOutcome::AuthFailure
    } else if lower.contains("tcp connect")
        || lower.contains("tcp timeout")
        || lower.contains("tls")
        || lower.contains("connection")
        || lower.contains("timed out")
        || lower.contains("network")
    {
        ConnectOutcome::Infrastructure
    } else {
        // 未识别的错误保守视为基础设施错误，避免误锁合法账户
        ConnectOutcome::Infrastructure
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_imap_session_creation() {
        let session = ImapSession::new("imap.example.com", 993, "user@example.com");
        assert_eq!(session.host, "imap.example.com");
        assert_eq!(session.port, 993);
        assert_eq!(session.username, "user@example.com");
        assert!(!session.connected());
    }

    #[test]
    fn test_classify_connect_error_distinguishes_auth() {
        assert_eq!(
            classify_connect_error("IMAP login: invalid credentials"),
            ConnectOutcome::AuthFailure
        );
        assert_eq!(
            classify_connect_error("IMAP TCP connect: connection refused"),
            ConnectOutcome::Infrastructure
        );
        assert_eq!(
            classify_connect_error("TLS handshake: certificate verify failed"),
            ConnectOutcome::Infrastructure
        );
        assert_eq!(
            classify_connect_error("TCP timeout: operation timed out"),
            ConnectOutcome::Infrastructure
        );
        assert_eq!(
            classify_connect_error("unknown failure"),
            ConnectOutcome::Infrastructure
        );
    }
}
