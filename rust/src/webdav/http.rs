// HTTP/1.1 微型实现（仅覆盖 WebDAV 所需的 5 个方法）

use std::collections::HashMap;

/// HTTP 响应
#[derive(Debug)]
#[allow(dead_code)]
pub(crate) struct HttpResponse {
    pub(crate) status: u16,
    pub(crate) headers: HashMap<String, String>,
    pub(crate) body: Vec<u8>,
}

/// 解析 HTTP 响应
pub(crate) fn parse_response(raw: &[u8]) -> Result<HttpResponse, String> {
    let header_end = raw
        .windows(4)
        .position(|w| w == b"\r\n\r\n")
        .ok_or("未找到 HTTP 头部结束标记")?;

    let header_bytes = &raw[..header_end];
    let body = raw[header_end + 4..].to_vec();

    let header_str = String::from_utf8_lossy(header_bytes);
    let mut lines = header_str.lines();

    let status_line = lines.next().ok_or("空响应")?;
    let parts: Vec<&str> = status_line.splitn(3, ' ').collect();
    if parts.len() < 2 {
        return Err(format!("无效状态行: {status_line}"));
    }
    let status: u16 = parts[1]
        .parse()
        .map_err(|_| format!("无效状态码: {}", parts[1]))?;

    let mut headers = HashMap::new();
    for line in lines {
        if let Some((k, v)) = line.split_once(": ") {
            headers.insert(k.to_lowercase(), v.to_string());
        }
    }

    Ok(HttpResponse {
        status,
        headers,
        body,
    })
}

/// 构建 HTTP/1.1 请求
pub(crate) fn build_request(
    method: &str,
    path: &str,
    host: &str,
    auth: Option<&str>,
    content_type: Option<&str>,
    body: Option<&[u8]>,
    depth: Option<&str>,
) -> Vec<u8> {
    let mut req = format!("{method} {path} HTTP/1.1\r\nHost: {host}\r\n");
    if let Some(a) = auth {
        req.push_str(&format!("Authorization: Basic {a}\r\n"));
    }
    if let Some(ct) = content_type {
        req.push_str(&format!("Content-Type: {ct}\r\n"));
    }
    if let Some(d) = depth {
        req.push_str(&format!("Depth: {d}\r\n"));
    }
    if let Some(b) = body {
        req.push_str(&format!("Content-Length: {}\r\n", b.len()));
    }
    req.push_str("Connection: close\r\n\r\n");

    let mut req_bytes = req.into_bytes();
    if let Some(b) = body {
        req_bytes.extend_from_slice(b);
    }
    req_bytes
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_response_200() {
        let raw = b"HTTP/1.1 200 OK\r\nContent-Length: 13\r\n\r\nHello, World!";
        let resp = parse_response(raw).unwrap();
        assert_eq!(resp.status, 200);
        assert_eq!(resp.headers.get("content-length").unwrap(), "13");
        assert_eq!(resp.body, b"Hello, World!");
    }

    #[test]
    fn test_build_request() {
        let req = build_request(
            "GET",
            "/remote.php/webdav/",
            "example.com",
            Some("dXNlcjpwYXNz"),
            None,
            None,
            None,
        );
        let s = String::from_utf8_lossy(&req);
        assert!(s.contains("GET /remote.php/webdav/ HTTP/1.1"));
        assert!(s.contains("Host: example.com"));
        assert!(s.contains("Authorization: Basic dXNlcjpwYXNz"));
    }
}
