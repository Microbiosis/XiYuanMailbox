// protocol/pop3/mod.rs (skeleton)
pub struct Pop3Session {
    pub host: String,
    pub port: u16,
    pub connected: bool,
}

impl Pop3Session {
    pub fn new(host: &str, port: u16) -> Self {
        Self {
            host: host.to_string(),
            port,
            connected: false,
        }
    }
}
