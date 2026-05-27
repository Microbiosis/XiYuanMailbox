// ai.rs — 本地 + 云端大语言模型客户端
//
// 混合流水线第三道防线（Layer 3: 语义流）
//
// 支持两种后端：
//   1. 本地 Ollama（localhost:11434）— 零隐私风险，零 Token 成本
//   2. 云端 OpenAI/DeepSeek — 需用户填入 API Key（从 vault 读取）
//
// 设计原则：
//   - AI 不参与底层分类（那是 Bayes + Rules 的职责）
//   - AI 只处理复杂语义：摘要、翻译、情绪分析、辅助写作
//   - 如果不填 API Key 且没有本地 Ollama，不启用（优雅降级）

use mlua::{Lua, Result as LuaResult, Table};
use serde::{Deserialize, Serialize};
use std::sync::RwLock;
use std::time::Duration;
use tracing::info;

// ═══════════════════════════════════════════════════════════
// 配置
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug)]
pub enum AiBackend {
    /// 本地 Ollama: http://localhost:11434
    Ollama { host: String },
    /// OpenAI 兼容 API
    OpenAi {
        endpoint: String,
        api_key: String,
        model: String,
    },
}

#[derive(Debug)]
pub struct AiConfig {
    pub backend: RwLock<Option<AiBackend>>,
    pub default_model: RwLock<String>,
    pub timeout: Duration,
}

impl Default for AiConfig {
    fn default() -> Self {
        Self {
            backend: RwLock::new(None),
            default_model: RwLock::new("llama3".into()),
            timeout: Duration::from_secs(60),
        }
    }
}

// ═══════════════════════════════════════════════════════════
// OpenAI 兼容的 Chat Completion 请求/响应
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
    /// 发送 Chat Completion 请求（非流式）
    pub fn chat(
        prompt: &str,
        system_prompt: Option<&str>,
        model: Option<&str>,
    ) -> Result<String, String> {
        let config = global_config();

        let backend = config
            .backend
            .read()
            .unwrap()
            .clone()
            .ok_or("AI 未配置：请先设置 API Key 或本地 Ollama 地址")?;

        let model = model
            .unwrap_or(&config.default_model.read().unwrap())
            .to_string();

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

        match &backend {
            AiBackend::Ollama { host } => Self::ollama_chat(host, &model, prompt),
            AiBackend::OpenAi {
                endpoint,
                api_key,
                model: _,
            } => {
                let req = ChatRequest {
                    model: model.clone(),
                    messages,
                    temperature: Some(0.3),
                    max_tokens: Some(1024),
                    stream: false,
                };
                Self::openai_chat(endpoint, api_key, &req)
            }
        }
    }

    /// Ollama API 调用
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

    /// OpenAI 兼容 API 调用
    fn openai_chat(endpoint: &str, api_key: &str, req: &ChatRequest) -> Result<String, String> {
        let body = serde_json::to_string(req).map_err(|e| format!("序列化请求: {e}"))?;

        let resp_text = http_post_json_with_auth(endpoint, &body, api_key)?;
        let resp: ChatResponse =
            serde_json::from_str(&resp_text).map_err(|e| format!("API 响应解析失败: {e}"))?;

        resp.choices
            .first()
            .map(|c| c.message.content.clone())
            .ok_or("API 返回了空响应".into())
    }
}

// ═══════════════════════════════════════════════════════════
// HTTP POST 辅助
// ═══════════════════════════════════════════════════════════

fn http_post_json(url: &str, body: &str) -> Result<String, String> {
    let rt = tokio::runtime::Handle::current();
    rt.block_on(tokio::time::timeout(Duration::from_secs(60), async {
        // 解析 URL
        let rest = url.strip_prefix("http://")
            .or_else(|| url.strip_prefix("https://"))
            .unwrap_or(url);
        let (host_port, path) = rest.split_once('/')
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
        let rest = url.strip_prefix("https://")
            .or_else(|| url.strip_prefix("http://"))
            .unwrap_or(url);
        let (host_port, path) = rest.split_once('/')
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

        // TLS for HTTPS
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
// Lua 绑定：ext.ai.*
// ═══════════════════════════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 6)?;
    let config = global_config();

    // ai.setup_ollama(host) → true
    m.set(
        "setup_ollama",
        lua.create_function(move |_, host: Option<String>| {
            let h = host.unwrap_or_else(|| "http://localhost:11434".into());
            *config.backend.write().unwrap() = Some(AiBackend::Ollama { host: h.clone() });
            info!("AI 后端: Ollama @ {h}");
            Ok(true)
        })?,
    )?;

    // ai.setup_openai(endpoint, api_key, model) → true
    m.set(
        "setup_openai",
        lua.create_function(
            move |_, (endpoint, api_key, model): (String, String, Option<String>)| {
                let m = model.unwrap_or_else(|| "gpt-4o-mini".into());
                *config.backend.write().unwrap() = Some(AiBackend::OpenAi {
                    endpoint: endpoint.clone(),
                    api_key,
                    model: m.clone(),
                });
                info!("AI 后端: OpenAI @ {endpoint} (model={m})");
                Ok(true)
            },
        )?,
    )?;

    // ai.ask(prompt, system?, model?) → response_text
    m.set(
        "ask",
        lua.create_function(
            move |_, (prompt, system_prompt, model): (String, Option<String>, Option<String>)| {
                AiClient::chat(&prompt, system_prompt.as_deref(), model.as_deref())
                    .map_err(mlua::Error::external)
            },
        )?,
    )?;

    // ai.summarize(text) → 3 条核心结论
    m.set("summarize", lua.create_function(move |_, text: String| {
        let sys = "你是一个专业的邮件摘要助手。请用中文总结以下邮件线程的核心内容，输出 3 条要点，每条不超过 50 字。";
        AiClient::chat(&text, Some(sys), None)
            .map_err(mlua::Error::external)
    })?)?;

    // ai.translate(text, target_lang?) → translated_text
    m.set(
        "translate",
        lua.create_function(move |_, (text, target): (String, Option<String>)| {
            let lang = target.unwrap_or_else(|| "Chinese".into());
            let sys = format!(
                "你是一个专业翻译。请将以下内容翻译为{lang}，保持原文格式和专业术语准确性。"
            );
            AiClient::chat(&text, Some(&sys), None).map_err(mlua::Error::external)
        })?,
    )?;

    // ai.reply_draft(original_email) → suggested_reply
    m.set(
        "reply_draft",
        lua.create_function(move |_, email: String| {
            let sys =
                "你是一个邮件助手。根据以下邮件内容，起草一封礼貌、专业的回复。直接输出回复内容。";
            AiClient::chat(&email, Some(sys), None).map_err(mlua::Error::external)
        })?,
    )?;

    // ai.is_available() → bool
    m.set(
        "is_available",
        lua.create_function(move |_, (): ()| Ok(config.backend.read().unwrap().is_some()))?,
    )?;

    Ok(m)
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_ai_disabled_by_default() {
        let config = AiConfig::default();
        assert!(config.backend.read().unwrap().is_none());
    }

    #[test]
    fn test_setup_ollama() {
        let config = AiConfig::default();
        *config.backend.write().unwrap() = Some(AiBackend::Ollama {
            host: "http://localhost:11434".into(),
        });
        assert!(config.backend.read().unwrap().is_some());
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
        assert!(json.contains("\"content\":\"Hello\""));
        assert!(!json.contains("max_tokens"));
    }
}
