// webdav — WebDAV 同步客户端
//
// 多端配置同步的物理基础。
// 不依赖私有云——用户填入任意 WebDAV 服务商（坚果云、NextCloud、自建 NAS）。
//
// 模块拆分:
//   - http.rs:    HTTP/1.1 微型实现
//   - client.rs:  WebDavClient 结构体 + 操作方法
//   - propfind.rs: PROPFIND XML 响应解析
//   - lua.rs:     Lua 绑定 (ext.webdav.*)

mod client;
mod http;
mod lua;
mod propfind;

pub use client::WebDavClient;
pub use lua::create_module;
pub use propfind::WebDavEntry;

// ═══════════════════════════════════════════════════════════
// TLS 配置
// ═══════════════════════════════════════════════════════════

pub(crate) fn tls_config() -> rustls::ClientConfig {
    let mut roots = rustls::RootCertStore::empty();
    let certs_result = rustls_native_certs::load_native_certs();
    for cert in certs_result.certs {
        roots.add(cert).ok();
    }
    rustls::ClientConfig::builder()
        .with_root_certificates(roots)
        .with_no_client_auth()
}

// ═══════════════════════════════════════════════════════════
// Base64 编码
// ═══════════════════════════════════════════════════════════

pub(crate) fn base64_encode(data: &[u8]) -> String {
    const CHARS: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(data.len() * 4 / 3 + 4);
    for chunk in data.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = *chunk.get(1).unwrap_or(&0) as u32;
        let b2 = *chunk.get(2).unwrap_or(&0) as u32;
        let n = (b0 << 16) | (b1 << 8) | b2;
        out.push(CHARS[((n >> 18) & 0x3F) as usize] as char);
        out.push(CHARS[((n >> 12) & 0x3F) as usize] as char);
        out.push(if chunk.len() > 1 {
            CHARS[((n >> 6) & 0x3F) as usize] as char
        } else {
            '='
        });
        out.push(if chunk.len() > 2 {
            CHARS[(n & 0x3F) as usize] as char
        } else {
            '='
        });
    }
    out
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_webdav_config_parse() {
        let c =
            WebDavClient::new("https://dav.example.com/remote.php/webdav", "user", "pass").unwrap();
        assert_eq!(c.host, "dav.example.com");
        assert_eq!(c.port, 443);
        assert!(c.use_tls);
        assert_eq!(c.root_path, "/remote.php/webdav");
    }
}
