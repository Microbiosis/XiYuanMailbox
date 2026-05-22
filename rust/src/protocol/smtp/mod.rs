// protocol/smtp/mod.rs (skeleton)
pub struct SmtpSession {
    pub host: String,
    pub port: u16,
    pub connected: bool,
}

impl SmtpSession {
    pub fn new(host: &str, port: u16) -> Self {
        Self {
            host: host.to_string(),
            port,
            connected: false,
        }
    }
}
