// ai.rs — 本地 + 自建 + 云端 AI 客户端（重构版）
//
// 三维分类：信任等级 × 传输协议 × 隐私保护
//
// 信任等级由 URL 自动判定，协议由探测响应自动识别。
// 用户只需填 URL 和可选 API Key，其余全自动。

use serde::{Deserialize, Serialize};
use std::sync::RwLock;
use std::time::Duration;

// ═══════════════════════════════════════════════════════════
// 信任等级 — 决定隐私保护策略
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum PrivacyLevel {
    /// 用户声明：这是我的服务（本机/我的服务器/我的域名）
    Trusted,
    /// 第三方服务（已知厂商域名自动匹配，或用户声明为第三方）
    ThirdParty,
}

/// 已知云 AI 厂商域名
const CLOUD_DOMAINS: &[&str] = &[
    "api.openai.com",
    "api.anthropic.com",
    "api.deepseek.com",
    "api.moonshot.cn",
    "open.bigmodel.cn",
    "api.baichuan-ai.com",
    "api.minimax.chat",
    "dashscope.aliyuncs.com",
    "api.volcengineapi.com",
    "api.stepfun.com",
    "api.hunyuan.cloud.tencent.com",
    "api.groq.com",
    "api.together.xyz",
    "api.fireworks.ai",
    "api.perplexity.ai",
    "api.cohere.ai",
    "api.mistral.ai",
    "api.gemini.google.com",
    "generativelanguage.googleapis.com",
];

/// 判定隐私等级（辅助提示，用户可覆盖）
///
/// 逻辑：已知厂商域名 → ThirdParty，其余 → Trusted
/// 用户自己的公网域名/IP 不在厂商列表中，自动归为 Trusted
pub fn classify_privacy(url: &str) -> PrivacyLevel {
    let host = extract_host(url);
    let host_lower = host.to_lowercase();

    for domain in CLOUD_DOMAINS {
        if host_lower == *domain || host_lower.ends_with(&format!(".{domain}")) {
            return PrivacyLevel::ThirdParty;
        }
    }
    // localhost、内网 IP、用户自己的公网域名 → 都是 Trusted
    PrivacyLevel::Trusted
}

fn extract_host(url: &str) -> String {
    let without_proto = url
        .strip_prefix("https://")
        .or_else(|| url.strip_prefix("http://"))
        .unwrap_or(url);
    let host_port = without_proto.split('/').next().unwrap_or(without_proto);
    // IPv6: [::1]:port
    if let Some(bracket_end) = host_port.find(']') {
        return host_port[1..bracket_end].to_string();
    }
    host_port.split(':').next().unwrap_or(host_port).to_string()
}

fn is_private_ip(host: &str) -> bool {
    // 10.x.x.x
    if let Some(rest) = host.strip_prefix("10.") {
        return rest.split('.').count() == 3;
    }
    // 172.16-31.x.x
    if let Some(rest) = host.strip_prefix("172.") {
        if let Some(second) = rest.split('.').next() {
            if let Ok(n) = second.parse::<u8>() {
                if (16..=31).contains(&n) {
                    return true;
                }
            }
        }
    }
    // 192.168.x.x
    if host.starts_with("192.168.") {
        return true;
    }
    false
}

// ═══════════════════════════════════════════════════════════
// 传输协议 — 由探测响应自动识别
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Protocol {
    /// Ollama /api/chat 端点
    Ollama,
    /// OpenAI Chat Completions 兼容
    OpenAi,
}

// ═══════════════════════════════════════════════════════════
// 配置
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AiBackend {
    pub endpoint: String,
    pub api_key: Option<String>,
    pub model: String,
    pub protocol: Protocol,
    pub privacy_level: PrivacyLevel,
    /// 用户是否已确认隐私风险（ThirdParty 需要确认）
    pub privacy_confirmed: bool,
}

#[derive(Debug)]
pub struct AiConfig {
    pub backend: RwLock<Option<AiBackend>>,
    pub timeout: Duration,
}

impl Default for AiConfig {
    fn default() -> Self {
        Self {
            backend: RwLock::new(None),
            timeout: Duration::from_secs(60),
        }
    }
}

// ═══════════════════════════════════════════════════════════
// 请求/响应结构
// ═══════════════════════════════════════════════════════════

#[derive(Serialize)]
struct ChatMessage {
    role: String,
    content: String,
}

#[derive(Serialize)]
struct ChatRequest {
    model: String,
    messages: Vec<ChatMessage>,
    #[serde(skip_serializing_if = "Option::is_none")]
    temperature: Option<f32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    max_tokens: Option<u32>,
    stream: bool,
}

#[derive(Deserialize)]
struct ChatResponse {
    choices: Vec<ChatChoice>,
}

#[derive(Deserialize)]
struct ChatChoice {
    message: ChatChoiceMessage,
}

#[derive(Deserialize)]
struct ChatChoiceMessage {
    content: String,
}

#[derive(Deserialize)]
struct OllamaResponse {
    message: OllamaMessage,
}

#[derive(Deserialize)]
struct OllamaMessage {
    content: String,
}

// ═══════════════════════════════════════════════════════════
// AI 客户端
// ═══════════════════════════════════════════════════════════

pub struct AiClient;

impl AiClient {
    /// 发送 Chat 请求（自动按协议分发）
    pub fn chat(
        prompt: &str,
        system_prompt: Option<&str>,
        model: Option<&str>,
    ) -> Result<String, String> {
        let config = global_config();
        let guard = config.backend.read().unwrap();
        let backend = guard
            .as_ref()
            .ok_or("AI 未配置：请先在设置中配置 AI 服务")?;

        // 隐私检查：第三方服务需要用户确认
        if !backend.privacy_confirmed {
            return Err(format!(
                "隐私确认待处理：请在设置中确认将数据发送到 {}（第三方服务）",
                backend.endpoint
            ));
        }

        let model = model.unwrap_or(&backend.model).to_string();

        let mut messages = Vec::new();
        if let Some(sys) = system_prompt {
            messages.push(ChatMessage {
                role: "system".into(),
                content: sys.into(),
            });
        }
        messages.push(ChatMessage {
            role: "user".into(),
            content: prompt.into(),
        });

        match backend.protocol {
            Protocol::Ollama => Self::ollama_chat(&backend.endpoint, &model, prompt),
            Protocol::OpenAi => {
                let req = ChatRequest {
                    model,
                    messages,
                    temperature: Some(0.3),
                    max_tokens: Some(1024),
                    stream: false,
                };
                Self::openai_chat(&backend.endpoint, backend.api_key.as_deref(), &req)
            }
        }
    }

    fn ollama_chat(host: &str, model: &str, prompt: &str) -> Result<String, String> {
        let url = format!("{host}/api/chat");
        let body = serde_json::json!({
            "model": model,
            "messages": [{"role": "user", "content": prompt}],
            "stream": false,
            "options": { "temperature": 0.3 }
        });
        let resp_text = http_post_json(&url, &body.to_string())?;
        let resp: OllamaResponse =
            serde_json::from_str(&resp_text).map_err(|e| format!("Ollama 响应解析失败: {e}"))?;
        Ok(resp.message.content)
    }

    fn openai_chat(
        endpoint: &str,
        api_key: Option<&str>,
        req: &ChatRequest,
    ) -> Result<String, String> {
        let body = serde_json::to_string(req).map_err(|e| format!("序列化请求: {e}"))?;
        let resp_text = if let Some(key) = api_key {
            http_post_json_with_auth(endpoint, &body, key)?
        } else {
            http_post_json(endpoint, &body)?
        };
        let resp: ChatResponse =
            serde_json::from_str(&resp_text).map_err(|e| format!("API 响应解析失败: {e}"))?;
        resp.choices
            .first()
            .map(|c| c.message.content.clone())
            .ok_or("API 返回了空响应".into())
    }
}

// ═══════════════════════════════════════════════════════════
// 协议探测 — 自动识别 Ollama / OpenAI
// ═══════════════════════════════════════════════════════════

/// 探测端点协议类型
/// 发送一个最小请求，根据响应格式判断
pub fn detect_protocol(endpoint: &str, _api_key: Option<&str>) -> Result<Protocol, String> {
    // 如果 URL 包含 /api/chat → Ollama
    if endpoint.contains("/api/chat") {
        return Ok(Protocol::Ollama);
    }
    // 如果 URL 包含 /v1/chat/completions → OpenAI
    if endpoint.contains("/v1/chat/completions") || endpoint.contains("/chat/completions") {
        return Ok(Protocol::OpenAi);
    }

    // 尝试 Ollama /api/tags 端点（无认证，轻量探测）
    let ollama_url = format!("{}/api/tags", endpoint.trim_end_matches('/'));
    if let Ok(resp) = http_post_json(&ollama_url, "{}") {
        if serde_json::from_str::<serde_json::Value>(&resp)
            .map(|v| v.get("models").is_some())
            .unwrap_or(false)
        {
            return Ok(Protocol::Ollama);
        }
    }

    // 默认按 OpenAI 兼容处理（绝大多数自建服务兼容 OpenAI 协议）
    Ok(Protocol::OpenAi)
}

// ═══════════════════════════════════════════════════════════
// HTTP POST 辅助
// ═══════════════════════════════════════════════════════════

fn http_post_json(url: &str, body: &str) -> Result<String, String> {
    let rt = tokio::runtime::Handle::current();
    rt.block_on(tokio::time::timeout(Duration::from_secs(60), async {
        let rest = url
            .strip_prefix("http://")
            .or_else(|| url.strip_prefix("https://"))
            .unwrap_or(url);
        let (host_port, path) = rest
            .split_once('/')
            .map(|(h, p)| (h, format!("/{p}")))
            .unwrap_or((rest, "/".into()));
        let (host, port) = if let Some((h, p)) = host_port.split_once(':') {
            (h.to_string(), p.parse::<u16>().map_err(|_| "端口")?)
        } else {
            (host_port.to_string(), 80u16)
        };
        let req = format!(
            "POST {path} HTTP/1.1\r\nHost: {host}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",
            body.len()
        );
        let addr = format!("{host}:{port}");
        let mut stream = tokio::net::TcpStream::connect(&addr)
            .await.map_err(|e| format!("连接 {addr}: {e}"))?;
        tokio::io::AsyncWriteExt::write_all(&mut stream, req.as_bytes())
            .await.map_err(|e| format!("发送: {e}"))?;
        let mut buf = Vec::new();
        tokio::io::AsyncReadExt::read_to_end(&mut stream, &mut buf)
            .await.map_err(|e| format!("接收: {e}"))?;
        let header_end = buf.windows(4).position(|w| w == b"\r\n\r\n")
            .ok_or("HTTP: 响应头")?;
        Ok(String::from_utf8_lossy(&buf[header_end + 4..]).to_string())
    }))
    .map_err(|_| "AI HTTP 请求超时 (60s)".to_string())?
}

fn http_post_json_with_auth(url: &str, body: &str, api_key: &str) -> Result<String, String> {
    let rt = tokio::runtime::Handle::current();
    rt.block_on(tokio::time::timeout(Duration::from_secs(60), async {
        let rest = url
            .strip_prefix("https://")
            .or_else(|| url.strip_prefix("http://"))
            .unwrap_or(url);
        let (host_port, path) = rest
            .split_once('/')
            .map(|(h, p)| (h, format!("/{p}")))
            .unwrap_or((rest, "/".into()));
        let (host, port) = if let Some((h, p)) = host_port.split_once(':') {
            (h.to_string(), p.parse::<u16>().map_err(|_| "端口")?)
        } else {
            (host_port.to_string(), 443u16)
        };
        let req = format!(
            "POST {path} HTTP/1.1\r\nHost: {host}\r\nContent-Type: application/json\r\nAuthorization: Bearer {api_key}\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",
            body.len()
        );
        let addr = format!("{host}:{port}");
        let tcp = tokio::net::TcpStream::connect(&addr)
            .await.map_err(|e| format!("连接 {addr}: {e}"))?;
        let connector = tokio_rustls::TlsConnector::from(std::sync::Arc::new(
            crate::tls::client_config()
        ));
        let domain = rustls_pki_types::ServerName::try_from(host.as_str())
            .map(|s| s.to_owned())
            .map_err(|e| format!("域名: {e}"))?;
        let mut stream = connector.connect(domain, tcp)
            .await.map_err(|e| format!("TLS: {e}"))?;
        tokio::io::AsyncWriteExt::write_all(&mut stream, req.as_bytes())
            .await.map_err(|e| format!("发送: {e}"))?;
        let mut buf = Vec::new();
        tokio::io::AsyncReadExt::read_to_end(&mut stream, &mut buf)
            .await.map_err(|e| format!("接收: {e}"))?;
        let header_end = buf.windows(4).position(|w| w == b"\r\n\r\n")
            .ok_or("HTTP: 响应头")?;
        Ok(String::from_utf8_lossy(&buf[header_end + 4..]).to_string())
    }))
    .map_err(|_| "AI HTTPS 请求超时 (60s)".to_string())?
}

// ═══════════════════════════════════════════════════════════
// 全局单例
// ═══════════════════════════════════════════════════════════

use std::sync::OnceLock;
static AI_CONFIG: OnceLock<AiConfig> = OnceLock::new();

pub fn global_config() -> &'static AiConfig {
    AI_CONFIG.get_or_init(AiConfig::default)
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_classify_privacy_trusted() {
        // 本机
        assert_eq!(classify_privacy("http://localhost:11434"), PrivacyLevel::Trusted);
        assert_eq!(classify_privacy("http://127.0.0.1:8080"), PrivacyLevel::Trusted);
        // 内网
        assert_eq!(classify_privacy("http://192.168.1.5:11434"), PrivacyLevel::Trusted);
        assert_eq!(classify_privacy("http://10.0.0.1:8080"), PrivacyLevel::Trusted);
        // 用户自己的公网域名
        assert_eq!(classify_privacy("https://ai.mycompany.com/v1/chat"), PrivacyLevel::Trusted);
        assert_eq!(classify_privacy("http://my-server.com:8080/v1/chat"), PrivacyLevel::Trusted);
    }

    #[test]
    fn test_classify_privacy_third_party() {
        assert_eq!(classify_privacy("https://api.openai.com/v1/chat/completions"), PrivacyLevel::ThirdParty);
        assert_eq!(classify_privacy("https://api.deepseek.com/v1/chat"), PrivacyLevel::ThirdParty);
        assert_eq!(classify_privacy("https://api.anthropic.com/v1"), PrivacyLevel::ThirdParty);
    }

    #[test]
    fn test_detect_protocol_ollama_url() {
        assert_eq!(detect_protocol("http://localhost:11434/api/chat", None).unwrap(), Protocol::Ollama);
    }

    #[test]
    fn test_detect_protocol_openai_url() {
        assert_eq!(detect_protocol("https://api.openai.com/v1/chat/completions", None).unwrap(), Protocol::OpenAi);
    }

    #[test]
    fn test_ai_disabled_by_default() {
        let config = AiConfig::default();
        assert!(config.backend.read().unwrap().is_none());
    }

    #[test]
    fn test_chat_request_serialization() {
        let req = ChatRequest {
            model: "llama3".into(),
            messages: vec![ChatMessage {
                role: "user".into(),
                content: "Hello".into(),
            }],
            temperature: Some(0.3),
            max_tokens: None,
            stream: false,
        };
        let json = serde_json::to_string(&req).unwrap();
        assert!(json.contains("\"model\":\"llama3\""));
        assert!(!json.contains("max_tokens"));
    }

    #[test]
    fn test_extract_host() {
        assert_eq!(extract_host("http://localhost:11434/api/chat"), "localhost");
        assert_eq!(extract_host("https://api.openai.com/v1"), "api.openai.com");
        assert_eq!(extract_host("http://192.168.1.5:8080"), "192.168.1.5");
    }

    #[test]
    fn test_privacy_confirmed_blocks_chat() {
        let config = global_config();
        *config.backend.write().unwrap() = Some(AiBackend {
            endpoint: "http://localhost:11434".into(),
            api_key: None,
            model: "llama3".into(),
            protocol: Protocol::Ollama,
            privacy_level: PrivacyLevel::Trusted,
            privacy_confirmed: false,
        });
        let result = AiClient::chat("test", None, None);
        assert!(result.is_err());
        assert!(result.unwrap_err().contains("隐私确认"));
    }
}
