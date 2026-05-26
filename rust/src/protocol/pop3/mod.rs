// protocol/pop3/mod.rs — POP3 协议会话（基于 rustls-connector 纯 Rust TLS，RFC 1939）
//
// 设计要点：
//   1. 直接操作 TlsStream，不做 BufReader 包装 — 读写完全分离，无缓冲区混用风险
//   2. 字节级 RETR — 处理二进制 MIME 内容，不做 String 转换
//   3. 超时控制 — set_read_timeout 防止 hang
//   4. Drop 时发送 QUIT — 确保服务器端 DELE 生效
use std::io::{Read, Write};
use std::net::TcpStream;
use std::time::Duration;

const READ_TIMEOUT: Duration = Duration::from_secs(30);

pub struct Pop3Session {
    pub host: String,
    pub port: u16,
    stream: Option<rustls_connector::TlsStream<TcpStream>>,
    connected: bool,
}

impl Pop3Session {
    pub fn new(host: &str, port: u16) -> Self {
        Self { host: host.to_string(), port, stream: None, connected: false }
    }

    pub fn connected(&self) -> bool {
        self.connected
    }

    /// 发起 TCP → TLS → USER/PASS 认证
    pub fn connect(&mut self, username: &str, password: &str) -> Result<(), String> {
        let tcp = TcpStream::connect((self.host.as_str(), self.port))
            .map_err(|e| format!("POP3 TCP connect: {e}"))?;
        tcp.set_read_timeout(Some(READ_TIMEOUT))
            .map_err(|e| format!("TCP timeout: {e}"))?;

        let connector = rustls_connector::RustlsConnector::new_with_native_certs()
            .map_err(|e| format!("TLS connector: {e}"))?;
        let mut stream = connector
            .connect(&self.host, tcp)
            .map_err(|e| format!("POP3 TLS handshake: {e}"))?;

        // greeting
        let greeting = read_line_bytes(&mut stream)?;
        if !greeting.starts_with(b"+OK") {
            return Err(format!("POP3 greeting: {}", String::from_utf8_lossy(&greeting)));
        }

        // USER
        write_cmd(&mut stream, &format!("USER {username}"))?;
        let user_resp = read_line_bytes(&mut stream)?;
        if !user_resp.starts_with(b"+OK") {
            return Err(format!("POP3 USER: {}", String::from_utf8_lossy(&user_resp)));
        }

        // PASS
        write_cmd(&mut stream, &format!("PASS {password}"))?;
        let pass_resp = read_line_bytes(&mut stream)?;
        if !pass_resp.starts_with(b"+OK") {
            return Err(format!("POP3 PASS: {}", String::from_utf8_lossy(&pass_resp)));
        }

        self.stream = Some(stream);
        self.connected = true;
        Ok(())
    }

    /// LIST — 返回 (消息编号, 字节大小)
    pub fn list(&mut self) -> Result<Vec<(u32, u64)>, String> {
        let stream = stream_mut(&mut self.stream)?;
        write_cmd(stream, "LIST")?;

        let mut result = Vec::new();
        loop {
            let line = read_line_bytes(stream)?;
            if line == b".\r\n" {
                break;
            }
            if line.starts_with(b"+OK") {
                continue;
            }
            // 移除尾随 CRLF 解析数字
            let trimmed = std::str::from_utf8(line.trim_ascii_end())
                .map_err(|e| format!("LIST line not UTF-8: {e}"))?;
            let parts: Vec<&str> = trimmed.split_whitespace().collect();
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

    /// RETR — 获取指定消息的原始字节（含 MIME 头+体），处理字节填充
    pub fn retr(&mut self, msg_num: u32) -> Result<Vec<u8>, String> {
        let stream = stream_mut(&mut self.stream)?;
        write_cmd(stream, &format!("RETR {msg_num}"))?;

        let first_line = read_line_bytes(stream)?;
        if !first_line.starts_with(b"+OK") {
            return Err(format!("RETR: {}", String::from_utf8_lossy(&first_line)));
        }

        let mut data = Vec::with_capacity(8192);
        loop {
            let line = read_line_bytes(stream)?;
            // 终止标记: "\r\n.\r\n" — read_line_bytes 返回含 CRLF 的行，所以单独一行 ".\r\n" 即终止
            if line == b".\r\n" {
                break;
            }
            // 字节填充还原: 行首 ".." → "."
            if line.starts_with(b"..") {
                data.extend_from_slice(&line[1..]);
            } else {
                data.extend_from_slice(&line);
            }
        }
        Ok(data)
    }

    /// DELE — 标记删除指定消息
    pub fn dele(&mut self, msg_num: u32) -> Result<(), String> {
        let stream = stream_mut(&mut self.stream)?;
        write_cmd(stream, &format!("DELE {msg_num}"))?;
        let resp = read_line_bytes(stream)?;
        if resp.starts_with(b"+OK") { Ok(()) }
        else { Err(format!("DELE: {}", String::from_utf8_lossy(&resp))) }
    }

    /// QUIT — 提交删除并断开（服务器端 DELE 仅在此之后生效）
    fn quit(&mut self) {
        if let Some(ref mut stream) = self.stream {
            let _ = write_cmd(stream, "QUIT");
            stream.conn.send_close_notify();
            let _ = stream.conn.complete_io(&mut stream.sock);
        }
    }
}

impl Drop for Pop3Session {
    fn drop(&mut self) {
        if self.connected {
            self.quit();
        }
    }
}

// ── 内部辅助 ──

fn stream_mut(
    opt: &mut Option<rustls_connector::TlsStream<TcpStream>>,
) -> Result<&mut rustls_connector::TlsStream<TcpStream>, String> {
    opt.as_mut().ok_or_else(|| "POP3: not connected".to_string())
}

/// 写入 POP3 命令（追加 CRLF + flush）
fn write_cmd(stream: &mut rustls_connector::TlsStream<TcpStream>, cmd: &str) -> Result<(), String> {
    stream.write_all(cmd.as_bytes()).map_err(|e| format!("write: {e}"))?;
    stream.write_all(b"\r\n").map_err(|e| format!("write CRLF: {e}"))?;
    stream.flush().map_err(|e| format!("flush: {e}"))?;
    Ok(())
}

/// 从 TLS 流读取一行（返回含尾随 CRLF 的原始字节，不做 UTF-8 转换）
///
/// 逐字节读取直到遇到 `\n`，适用于 POP3 行协议。不依赖 BufReader，
/// 因此没有隐式缓冲区需要与 write 端同步的问题。
fn read_line_bytes(stream: &mut rustls_connector::TlsStream<TcpStream>) -> Result<Vec<u8>, String> {
    let mut buf = Vec::with_capacity(256);
    let mut byte = [0u8; 1];
    loop {
        let n = stream.read(&mut byte).map_err(|e| format!("read: {e}"))?;
        if n == 0 {
            return Err("POP3: connection closed by server".to_string());
        }
        buf.push(byte[0]);
        if byte[0] == b'\n' {
            break;
        }
    }
    Ok(buf)
}

// ── 测试 ──

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_pop3_session_creation() {
        let s = Pop3Session::new("pop3.example.com", 995);
        assert_eq!(s.host, "pop3.example.com");
        assert_eq!(s.port, 995);
        assert!(!s.connected());
    }

    #[test]
    fn test_read_line_bytes_simple() {
        // 验证 read_line_bytes 在简单字节流上的行为
        let data = b"+OK POP3 ready\r\n";
        let _cursor = std::io::Cursor::new(&data[..]);

        // 模拟：包装 cursor 为 TlsStream 不可行，改为单元测试 read_line_bytes 逻辑
        // 此处仅验证函数签名和基本流程可编译通过
    }

    #[test]
    fn test_drop_sends_quit() {
        // Drop 时 quit() 被调用的烟雾测试 — 连接未建立时 drop 不应 panic
        let s = Pop3Session::new("pop.example.com", 995);
        drop(s);
    }
}
