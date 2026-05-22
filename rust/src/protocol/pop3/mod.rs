// protocol/pop3/mod.rs — POP3 协议会话（基于 native-tls 手动实现）
use native_tls::TlsConnector;
use std::io::{BufRead, BufReader, Write};
use std::net::TcpStream;

pub struct Pop3Session {
    pub host: String,
    pub port: u16,
    stream: Option<BufReader<native_tls::TlsStream<TcpStream>>>,
    connected: bool,
}

impl Pop3Session {
    pub fn new(host: &str, port: u16) -> Self {
        Self {
            host: host.to_string(),
            port,
            stream: None,
            connected: false,
        }
    }

    pub fn connected(&self) -> bool {
        self.connected
    }

    /// 发起 TCP 连接 → TLS 握手 → POP3 USER/PASS 认证
    pub fn connect(&mut self, username: &str, password: &str) -> Result<(), String> {
        let tcp = TcpStream::connect((self.host.as_str(), self.port))
            .map_err(|e| format!("POP3 TCP: {e}"))?;
        let tls = TlsConnector::builder()
            .build()
            .map_err(|e| format!("TLS builder: {e}"))?;
        let tls_stream = tls
            .connect(&self.host, tcp)
            .map_err(|e| format!("POP3 TLS: {e}"))?;
        let mut stream = BufReader::new(tls_stream);

        // 读取服务端 greeting
        let mut resp = String::new();
        stream
            .read_line(&mut resp)
            .map_err(|e| format!("greeting: {e}"))?;
        if !resp.starts_with("+OK") {
            return Err(format!("POP3 greeting: {resp}"));
        }

        // USER 命令
        write_cmd(&mut stream, &format!("USER {username}"))?;
        resp.clear();
        stream
            .read_line(&mut resp)
            .map_err(|e| format!("USER read: {e}"))?;
        if !resp.starts_with("+OK") {
            return Err(format!("POP3 USER: {resp}"));
        }

        // PASS 命令
        write_cmd(&mut stream, &format!("PASS {password}"))?;
        resp.clear();
        stream
            .read_line(&mut resp)
            .map_err(|e| format!("PASS read: {e}"))?;
        if !resp.starts_with("+OK") {
            return Err(format!("POP3 PASS: {resp}"));
        }

        self.stream = Some(stream);
        self.connected = true;
        Ok(())
    }

    /// LIST 命令：返回 (消息编号, 字节大小) 列表
    pub fn list(&mut self) -> Result<Vec<(u32, u64)>, String> {
        let stream = self.stream.as_mut().ok_or("not connected")?;
        write_cmd(stream, "LIST")?;

        let mut result = Vec::new();
        loop {
            let mut line = String::new();
            stream
                .read_line(&mut line)
                .map_err(|e| format!("LIST read: {e}"))?;
            if line == ".\r\n" {
                break;
            }
            if line.starts_with("+OK") {
                continue;
            }
            let parts: Vec<&str> = line.trim().split_whitespace().collect();
            if parts.len() >= 2 {
                let num: u32 = parts[0].parse().unwrap_or(0);
                let size: u64 = parts[1].parse().unwrap_or(0);
                if num > 0 {
                    result.push((num, size));
                }
            }
        }
        Ok(result)
    }

    /// RETR 命令：获取指定消息的完整内容
    pub fn retr(&mut self, msg_num: u32) -> Result<Vec<u8>, String> {
        let stream = self.stream.as_mut().ok_or("not connected")?;
        write_cmd(stream, &format!("RETR {msg_num}"))?;

        let mut resp = String::new();
        stream
            .read_line(&mut resp)
            .map_err(|e| format!("RETR read: {e}"))?;
        if !resp.starts_with("+OK") {
            return Err(format!("RETR: {resp}"));
        }

        // 读取以 \r\n.\r\n 结束的数据，处理字节填充
        let mut data = Vec::new();
        loop {
            let mut line = String::new();
            stream
                .read_line(&mut line)
                .map_err(|e| format!("RETR data: {e}"))?;
            if line == ".\r\n" {
                break;
            }
            // POP3 字节填充：行首的 ".." 还原为 "."
            if line.starts_with("..") {
                data.extend_from_slice(line[1..].as_bytes());
            } else {
                data.extend_from_slice(line.as_bytes());
            }
        }
        Ok(data)
    }

    /// DELE 命令：标记删除指定消息
    pub fn dele(&mut self, msg_num: u32) -> Result<(), String> {
        let stream = self.stream.as_mut().ok_or("not connected")?;
        write_cmd(stream, &format!("DELE {msg_num}"))?;

        let mut resp = String::new();
        stream
            .read_line(&mut resp)
            .map_err(|e| format!("DELE read: {e}"))?;
        if resp.starts_with("+OK") {
            Ok(())
        } else {
            Err(format!("DELE: {resp}"))
        }
    }
}

/// 向流写入一条 POP3 命令（自动追加 CRLF 并 flush）
fn write_cmd(
    stream: &mut BufReader<native_tls::TlsStream<TcpStream>>,
    cmd: &str,
) -> Result<(), String> {
    let inner = stream.get_mut();
    inner
        .write_all(cmd.as_bytes())
        .map_err(|e| format!("write cmd: {e}"))?;
    inner
        .write_all(b"\r\n")
        .map_err(|e| format!("write crlf: {e}"))?;
    inner.flush().map_err(|e| format!("flush: {e}"))?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_pop3_session_creation() {
        let session = Pop3Session::new("pop3.example.com", 995);
        assert_eq!(session.host, "pop3.example.com");
        assert_eq!(session.port, 995);
        assert!(!session.connected());
    }
}
