// protocol/smtp/mod.rs — SMTP 协议会话（基于 lettre v0.11 同步 transport）
use lettre::{
    message::Mailbox, transport::smtp::authentication::Credentials, Message, SmtpTransport,
    Transport,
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
        // 验证连接可用性
        transport
            .test_connection()
            .map_err(|e| format!("SMTP test: {e}"))?;
        self.transport = Some(transport);
        self.connected = true;
        Ok(())
    }

    pub fn send(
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

        // 添加其余收件人
        for addr in to.iter().skip(1) {
            let mb: Mailbox = addr.parse().map_err(|e| format!("to parse: {e}"))?;
            msg_builder = msg_builder.to(mb);
        }

        if let Some(cc_list) = cc {
            for c in cc_list {
                let cc_mb: Mailbox = c.parse().map_err(|e| format!("cc parse: {e}"))?;
                msg_builder = msg_builder.cc(cc_mb);
            }
        }

        let email = msg_builder
            .body(body.to_string())
            .map_err(|e| format!("build: {e}"))?;
        let result = transport.send(&email).map_err(|e| format!("send: {e}"))?;
        // lettre v0.11 Response 不直接暴露 message_id，返回空字符串表示成功
        let _ = result;
        Ok(String::new())
    }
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
