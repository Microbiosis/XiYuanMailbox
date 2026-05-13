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
