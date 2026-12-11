// net/http.rs — 基于 reqwest::blocking 的 HTTP 助手
//
// 统一状态码检查、超时、User-Agent 与重定向跟随。
// 同步阻塞实现，可在任意线程调用（不依赖 Tokio 运行时）。

use std::time::Duration;

const DEFAULT_TIMEOUT: Duration = Duration::from_secs(60);
const DEFAULT_UA: &str = "XiYuanMailbox/3.5";

fn client(timeout: Duration, user_agent: &str) -> Result<reqwest::blocking::Client, String> {
    reqwest::blocking::Client::builder()
        .timeout(timeout)
        .user_agent(user_agent)
        .build()
        .map_err(|e| format!("HTTP 客户端创建失败: {e}"))
}

fn check(
    resp: reqwest::blocking::Response,
    url: &str,
) -> Result<reqwest::blocking::Response, String> {
    if resp.status().is_success() {
        Ok(resp)
    } else {
        Err(format!("HTTP {}: {url}", resp.status()))
    }
}

/// GET 文本
pub fn get_text(url: &str) -> Result<String, String> {
    get_text_with(url, DEFAULT_TIMEOUT, DEFAULT_UA)
}

/// GET 文本（自定义超时与 User-Agent）
pub fn get_text_with(url: &str, timeout: Duration, user_agent: &str) -> Result<String, String> {
    let client = client(timeout, user_agent)?;
    let resp = client
        .get(url)
        .send()
        .map_err(|e| format!("HTTP 请求失败: {e}"))?;
    check(resp, url)?
        .text()
        .map_err(|e| format!("读取响应失败: {e}"))
}

/// GET JSON 文本（自定义 Accept 头，用于 GitHub API）
pub fn get_json(url: &str, accept: &str) -> Result<String, String> {
    let client = client(DEFAULT_TIMEOUT, "XiYuanMailbox-PluginRegistry/1.0")?;
    let resp = client
        .get(url)
        .header("Accept", accept)
        .send()
        .map_err(|e| format!("HTTP 请求失败: {e}"))?;
    check(resp, url)?
        .text()
        .map_err(|e| format!("读取响应失败: {e}"))
}

/// GET 字节
pub fn get_bytes(url: &str) -> Result<Vec<u8>, String> {
    let client = client(DEFAULT_TIMEOUT, DEFAULT_UA)?;
    let resp = client
        .get(url)
        .send()
        .map_err(|e| format!("HTTP 请求失败: {e}"))?;
    check(resp, url)?
        .bytes()
        .map(|b| b.to_vec())
        .map_err(|e| format!("读取响应失败: {e}"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_invalid_url_errors() {
        assert!(get_text("not-a-url").is_err());
    }

    #[test]
    fn test_client_builds() {
        assert!(client(DEFAULT_TIMEOUT, DEFAULT_UA).is_ok());
    }
}
