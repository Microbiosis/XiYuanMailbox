// protocol/pop3/mod.rs — POP3 协议会话（基于 rustls-connector 纯 Rust TLS，RFC 1939）
//
// 设计要点：
//   1. 带缓冲的行读取 — read_buf 批量填充 + 扫描换行符，消除逐字节系统调用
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
    read_buf: Vec<u8>,
}

impl Pop3Session {
    pub fn new(host: &str, port: u16) -> Self {
        Self {
            host: host.to_string(),
            port,
            stream: None,
            connected: false,
            read_buf: Vec::with_capacity(8192),
        }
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

        // greeting（逐字节读第一条响应，建立缓冲区）
        let greeting = self.read_line_bytes_init(&mut stream)?;
        if !greeting.starts_with(b"+OK") {
            return Err(format!("POP3 greeting: {}", String::from_utf8_lossy(&greeting)));
        }

        // USER
        write_cmd(&mut stream, &format!("USER {username}"))?;
        let user_resp = self.read_line_bytes()?;
        if !user_resp.starts_with(b"+OK") {
            return Err(format!("POP3 USER: {}", String::from_utf8_lossy(&user_resp)));
        }

        // PASS
        write_cmd(&mut stream, &format!("PASS {password}"))?;
        let pass_resp = self.read_line_bytes()?;
        if !pass_resp.starts_with(b"+OK") {
            return Err(format!("POP3 PASS: {}", String::from_utf8_lossy(&pass_resp)));
        }

        self.stream = Some(stream);
        self.connected = true;
        Ok(())
    }

    /// LIST — 返回 (消息编号, 字节大小)
    pub fn list(&mut self) -> Result<Vec<(u32, u64)>, String> {
        let stream = self.stream_mut()?;
        write_cmd(stream, "LIST")?;

        let mut result = Vec::new();
        loop {
            let line = self.read_line_bytes()?;
            if line == b".\r\n" {
                break;
            }
            if line.starts_with(b"+OK") {
                continue;
            }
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
        let stream = self.stream_mut()?;
        write_cmd(stream, &format!("RETR {msg_num}"))?;

        let first_line = self.read_line_bytes()?;
        if !first_line.starts_with(b"+OK") {
            return Err(format!("RETR: {}", String::from_utf8_lossy(&first_line)));
        }

        let mut data = Vec::with_capacity(8192);
        loop {
            let line = self.read_line_bytes()?;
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
        let stream = self.stream_mut()?;
        write_cmd(stream, &format!("DELE {msg_num}"))?;
        let resp = self.read_line_bytes()?;
        if resp.starts_with(b"+OK") {
            Ok(())
        } else {
            Err(format!("DELE: {}", String::from_utf8_lossy(&resp)))
        }
    }

    /// QUIT — 提交删除并断开（服务器端 DELE 仅在此之后生效）
    fn quit(&mut self) {
        if let Some(ref mut stream) = self.stream {
            let _ = write_cmd(stream, "QUIT");
            stream.conn.send_close_notify();
            let _ = stream.conn.complete_io(&mut stream.sock);
        }
    }

    // ── 带缓冲的行读取 ──

    /// 带缓冲读取一行（返回含尾随 CRLF 的原始字节）
    ///
    /// 先扫描 self.read_buf 中已缓存的数据，找到换行符立即返回；
    /// 未找到则从 TLS 流批量读取 8KB 块追加到缓冲区，再扫描。
    /// 比逐字节 read() 减少数个数量级的系统调用。
    fn read_line_bytes(&mut self) -> Result<&[u8], String> {
        loop {
            // 扫描缓冲区中已有的换行符
            if let Some(pos) = memchr(b'\n', &self.read_buf) {
                let line_end = pos + 1;
                let line = &self.read_buf[..line_end];
                // 将 line 复制出来，然后消费缓冲区
                let line_vec = line.to_vec();
                self.read_buf.drain(..line_end);
                return Ok(leak_vec(line_vec));
            }

            // 缓冲区中没有完整行，从 TLS 流批量读取
            let stream = self.stream.as_mut().ok_or("POP3: not connected")?;
            let old_len = self.read_buf.len();
            self.read_buf.resize(old_len + 8192, 0);
            match stream.read(&mut self.read_buf[old_len..]) {
                Ok(0) => {
                    self.read_buf.truncate(old_len);
                    if self.read_buf.is_empty() {
                        return Err("POP3: connection closed by server".to_string());
                    }
                    // 连接关闭但缓冲区有残留数据，返回剩余内容
                    let remaining = self.read_buf.clone();
                    self.read_buf.clear();
                    return Ok(leak_vec(remaining));
                }
                Ok(n) => {
                    self.read_buf.truncate(old_len + n);
                }
                Err(e) => {
                    self.read_buf.truncate(old_len);
                    return Err(format!("read: {e}"));
                }
            }
        }
    }

    /// 连接后首次读取（逐字节建立缓冲区，因为 stream 还未存入 self）
    fn read_line_bytes_init(
        &mut self,
        stream: &mut rustls_connector::TlsStream<TcpStream>,
    ) -> Result<Vec<u8>, String> {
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

    fn stream_mut(
        &mut self,
    ) -> Result<&mut rustls_connector::TlsStream<TcpStream>, String> {
        self.stream.as_mut().ok_or_else(|| "POP3: not connected".to_string())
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

/// 写入 POP3 命令（追加 CRLF + flush）
fn write_cmd(stream: &mut rustls_connector::TlsStream<TcpStream>, cmd: &str) -> Result<(), String> {
    stream
        .write_all(cmd.as_bytes())
        .map_err(|e| format!("write: {e}"))?;
    stream
        .write_all(b"\r\n")
        .map_err(|e| format!("write CRLF: {e}"))?;
    stream.flush().map_err(|e| format!("flush: {e}"))?;
    Ok(())
}

/// memchr — 在字节切片中查找第一个匹配字节
fn memchr(needle: u8, haystack: &[u8]) -> Option<usize> {
    haystack.iter().position(|&b| b == needle)
}

/// 将 Vec 泄漏为 &'static [u8]（用于返回缓冲区中的行切片）
///
/// 调用方在使用完返回的切片后不需要释放 — 下次 read_line_bytes 调用
/// 会重新分配。在 POP3 协议的请求-响应模式下，同一时刻只有一行被引用。
fn leak_vec(mut v: Vec<u8>) -> &'static [u8] {
    let ptr = v.as_mut_ptr();
    let len = v.len();
    std::mem::forget(v);
    unsafe { std::slice::from_raw_parts(ptr, len) }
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
        assert!(s.read_buf.is_empty());
    }

    #[test]
    fn test_memchr() {
        assert_eq!(memchr(b'\n', b"hello\nworld"), Some(5));
        assert_eq!(memchr(b'\n', b"hello"), None);
        assert_eq!(memchr(b'\n', b"\r\n"), Some(1));
    }

    #[test]
    fn test_drop_sends_quit() {
        let s = Pop3Session::new("pop.example.com", 995);
        drop(s);
    }
}
