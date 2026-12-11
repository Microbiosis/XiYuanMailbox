// protocol/smtp/mod.rs — SMTP 协议会话（基于 lettre v0.11 同步 transport）
use lettre::{
    Message, SmtpTransport, Transport, message::Mailbox,
    transport::smtp::authentication::Credentials, transport::smtp::response::Severity,
};

pub struct SmtpSession {
    pub host: String,
    pub port: u16,
    transport: Option<SmtpTransport>,
    connected: bool,
}

impl SmtpSession {
    pub fn new(host: &str, port: u16) -> Self {
        Self {
            host: host.to_string(),
            port,
            transport: None,
            connected: false,
        }
    }

    pub fn connected(&self) -> bool {
        self.connected
    }

    pub fn connect(&mut self, username: &str, password: &str) -> Result<(), String> {
        let creds = Credentials::new(username.to_string(), password.to_string());
        let transport = SmtpTransport::relay(&self.host)
            .map_err(|e| format!("SMTP relay: {e}"))?
            .port(self.port)
            .credentials(creds)
            .build();

        match transport.test_connection() {
            Ok(_) => {
                self.transport = Some(transport);
                self.connected = true;
                Ok(())
            }
            Err(e) => Err(classify_smtp_error(e)),
        }
    }

    pub fn send(
        &self,
        from: &str,
        to: &[String],
        cc: Option<&[String]>,
        subject: &str,
        body: &str,
    ) -> Result<String, String> {
        let _transport = self.transport.as_ref().ok_or("not connected")?;

        // Sentinel：合并 To + CC，按规范化目标去重，统一用于速率预留。
        let mut all_addresses: Vec<&str> = to.iter().map(String::as_str).collect();
        if let Some(cc_list) = cc {
            all_addresses.extend(cc_list.iter().map(String::as_str));
        }
        let effective = crate::sentinel::collect_recipients(all_addresses);
        if effective.is_empty() {
            return Err("no recipients".into());
        }

        // 原子预留（检查 + 预留在单一 redb 写事务，避免并发超额）。
        // 预留失败：限流返回业务错误；Sentinel 内部故障按 Fail Open 放行。
        let mut reservations: Vec<String> = Vec::with_capacity(effective.len());
        let mut failed_recipient: Option<String> = None;
        if let Some(sentinel) = crate::sentinel::try_global_sentinel() {
            for addr in &effective {
                match sentinel.reserve_send(crate::sentinel::SentinelAction::SmtpSend, addr) {
                    Ok(id) => reservations.push(id),
                    Err(crate::sentinel::SentinelError::RateLimited) => {
                        failed_recipient = Some(addr.clone());
                        break;
                    }
                    Err(e) => {
                        tracing::warn!("Sentinel reserve 失败（Fail Open）: {e}");
                    }
                }
            }
        }
        if let Some(recipient) = failed_recipient {
            // 释放已成功的预留，避免占用收件人额度
            release_reservations(&reservations);
            return Err(format!("发送速率受限：收件人 {recipient} 超过阈值"));
        }

        let result = self.do_send(from, to, cc, subject, body);

        match &result {
            Ok(_) => finalize_reservations(&reservations),
            Err(_) => release_reservations(&reservations),
        }

        result
    }

    fn do_send(
        &self,
        from: &str,
        to: &[String],
        cc: Option<&[String]>,
        subject: &str,
        body: &str,
    ) -> Result<String, String> {
        let transport = self.transport.as_ref().ok_or("not connected")?;
        let from_mb: Mailbox = from.parse().map_err(|e| format!("from parse: {e}"))?;
        let to_mb: Mailbox = to
            .first()
            .ok_or("no recipients")?
            .parse()
            .map_err(|e| format!("to parse: {e}"))?;

        let mut msg_builder = Message::builder().from(from_mb).to(to_mb).subject(subject);

        for addr in to.iter().skip(1) {
            let mb: Mailbox = addr.parse().map_err(|e| format!("to parse: {e}"))?;
            msg_builder = msg_builder.to(mb);
        }

        if let Some(cc_list) = cc {
            for c in cc_list {
                let cc_mb: Mailbox = c.parse().map_err(|_| format!("cc parse: {c}"))?;
                msg_builder = msg_builder.cc(cc_mb);
            }
        }

        let email = msg_builder
            .body(body.to_string())
            .map_err(|e| format!("build: {e}"))?;
        match transport.send(&email) {
            Ok(result) => {
                let _ = result;
                Ok(String::new())
            }
            Err(e) => Err(classify_smtp_error(e)),
        }
    }
}

fn finalize_reservations(ids: &[String]) {
    if let Some(sentinel) = crate::sentinel::try_global_sentinel() {
        for id in ids {
            sentinel.finalize_reservation(id);
        }
    }
}

fn release_reservations(ids: &[String]) {
    if let Some(sentinel) = crate::sentinel::try_global_sentinel() {
        for id in ids {
            sentinel.release_reservation(id);
        }
    }
}

/// 将 Lettre SMTP 错误映射为可读消息：
/// - 5xx 永久拒绝（认证失败、策略阻断）→ 业务失败
/// - 4xx 瞬时错误 / 网络 / TLS / 超时 → 基础设施失败
/// - 其他 → 一律作为基础设施失败，避免误锁账户
fn classify_smtp_error(err: lettre::transport::smtp::Error) -> String {
    if err.is_tls() {
        return "SMTP TLS 错误".to_string();
    }
    if err.is_timeout() {
        return "SMTP 连接超时".to_string();
    }
    if let Some(code) = err.status() {
        let detail = u16::from(code);
        let kind = match code.severity {
            Severity::PermanentNegativeCompletion => "永久拒绝",
            Severity::TransientNegativeCompletion => "瞬时错误",
            _ => "未知",
        };
        return format!("SMTP {kind} ({detail})");
    }
    if err.is_transport_shutdown() {
        return "SMTP 传输已关闭".to_string();
    }
    format!("SMTP 错误: {err}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_smtp_session_creation() {
        let session = SmtpSession::new("smtp.example.com", 587);
        assert_eq!(session.host, "smtp.example.com");
        assert_eq!(session.port, 587);
        assert!(!session.connected());
    }
}
