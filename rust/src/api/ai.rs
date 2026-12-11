// api/ai.rs — AI 集成 API (Flutter → Rust)
//
// 三维分类：信任等级 × 传输协议 × 隐私保护
// 用户只需填 URL + 可选 API Key，协议自动探测，信任等级自动判定。

use serde::{Deserialize, Serialize};

/// AI 后端配置结果
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AiBackendInfo {
    pub endpoint: String,
    pub model: String,
    pub protocol: String,
    pub privacy_level: String,
    pub privacy_confirmed: bool,
}

/// AI 状态（frb codegen 后会被正确生成）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AiStatus {
    pub backend_type: String,
    pub model: String,
    pub available: bool,
    pub privacy_level: String,
    pub privacy_confirmed: bool,
    pub privacy_warning: Option<String>,
}

/// 配置 AI 后端（自动探测协议 + 自动判定信任等级）
///
/// endpoint: 服务地址（可以是 Ollama、OpenAI 兼容、或任何自建服务）
/// api_key:  可选，本地服务通常不需要
/// model:    可选，留空则使用服务端默认模型
pub fn api_ai_setup(
    endpoint: String,
    api_key: Option<String>,
    model: Option<String>,
) -> anyhow::Result<AiBackendInfo> {
    // 自动判定信任等级
    let privacy_level = crate::ai::classify_privacy(&endpoint);

    // 自动探测协议
    let protocol = crate::ai::detect_protocol(&endpoint, api_key.as_deref())
        .map_err(|e| anyhow::anyhow!("协议探测失败: {e}"))?;

    // 本地服务自动确认隐私，其他等级需要用户手动确认
    let privacy_confirmed = privacy_level == crate::ai::PrivacyLevel::Trusted;

    let model_val = model.unwrap_or_else(|| "llama3".into());
    let backend = crate::ai::AiBackend {
        endpoint: endpoint.clone(),
        api_key,
        model: model_val.clone(),
        protocol: protocol.clone(),
        privacy_level: privacy_level.clone(),
        privacy_confirmed,
    };

    let config = crate::ai::global_config();
    *crate::write_or_recover(&config.backend, "AiConfig.backend") = Some(backend);

    Ok(AiBackendInfo {
        endpoint,
        model: model_val,
        protocol: format!("{protocol:?}"),
        privacy_level: format!("{privacy_level:?}"),
        privacy_confirmed,
    })
}

/// 确认隐私风险（用于 selfhost/cloud 等级）
pub fn api_ai_confirm_privacy() -> anyhow::Result<bool> {
    let config = crate::ai::global_config();
    let mut guard = crate::write_or_recover(&config.backend, "AiConfig.backend");
    if let Some(ref mut backend) = *guard {
        backend.privacy_confirmed = true;
        Ok(true)
    } else {
        Err(anyhow::anyhow!("AI 未配置"))
    }
}

/// 获取 AI 状态
pub fn api_ai_status() -> anyhow::Result<AiStatus> {
    let config = crate::ai::global_config();
    let guard = crate::read_or_recover(&config.backend, "AiConfig.backend");
    match guard.as_ref() {
        Some(backend) => {
            let warning = if !backend.privacy_confirmed {
                Some(format!("数据将发送到 {}，请确认隐私风险", backend.endpoint))
            } else if backend.privacy_level == crate::ai::PrivacyLevel::ThirdParty {
                Some("注意：邮件内容将发送到第三方服务".into())
            } else {
                None
            };
            Ok(AiStatus {
                backend_type: format!("{:?}", backend.protocol),
                model: backend.model.clone(),
                available: true,
                privacy_level: format!("{:?}", backend.privacy_level),
                privacy_confirmed: backend.privacy_confirmed,
                privacy_warning: warning,
            })
        }
        None => Ok(AiStatus {
            backend_type: "none".into(),
            model: String::new(),
            available: false,
            privacy_level: "unknown".into(),
            privacy_confirmed: false,
            privacy_warning: None,
        }),
    }
}

/// 检查 AI 是否可用
pub fn api_ai_is_available() -> anyhow::Result<bool> {
    let config = crate::ai::global_config();
    let guard = crate::read_or_recover(&config.backend, "AiConfig.backend");
    Ok(guard.as_ref().map(|b| b.privacy_confirmed).unwrap_or(false))
}

/// 通用 Chat 请求
pub fn api_ai_chat(
    prompt: String,
    system_prompt: Option<String>,
    model: Option<String>,
) -> anyhow::Result<String> {
    crate::ai::AiClient::chat(&prompt, system_prompt.as_deref(), model.as_deref())
        .map_err(|e| anyhow::anyhow!("{e}"))
}

/// 邮件摘要
pub fn api_ai_summarize(text: String) -> anyhow::Result<String> {
    let system = "你是邮件助手。请用简洁的中文总结以下邮件内容，不超过3句话。保留关键信息：发件人意图、重要日期、需要的行动。";
    crate::ai::AiClient::chat(&text, Some(system), None).map_err(|e| anyhow::anyhow!("{e}"))
}

/// 邮件翻译
pub fn api_ai_translate(text: String, target_lang: Option<String>) -> anyhow::Result<String> {
    let lang = target_lang.unwrap_or_else(|| "中文".into());
    let system = format!("你是专业翻译。请将以下内容翻译为{lang}。保持原文格式，不添加解释。");
    crate::ai::AiClient::chat(&text, Some(&system), None).map_err(|e| anyhow::anyhow!("{e}"))
}

/// AI 回复草稿
pub fn api_ai_reply_draft(original_email: String, tone: Option<String>) -> anyhow::Result<String> {
    let tone = tone.unwrap_or_else(|| "专业礼貌".into());
    let system = format!(
        "你是邮件助手。请根据以下邮件内容生成一封回复草稿。语气：{tone}。直接输出回复正文，不要加引号或前缀。"
    );
    crate::ai::AiClient::chat(&original_email, Some(&system), None)
        .map_err(|e| anyhow::anyhow!("{e}"))
}
