// api/app.rs — 应用初始化、账户信息与邮件发送

use super::models::{AccountInfo, SendResult};
use super::{MailInfo, storage};
use std::sync::Mutex;

/// 活跃账户配置 JSON — init_app 从 config 注入
/// V3.5.3+: Mutex 支持多次设置（账户切换/更新）
pub(crate) static ACTIVE_ACCOUNT: Mutex<Option<String>> = Mutex::new(None);

/// 初始化后端
pub fn api_init() -> anyhow::Result<String> {
    api_init_with_root(".".to_string())
}

/// 设置活跃账户（存入 Rust 全局）
///
/// V3.5.3: 通常由 init_app 自动从 config 注入，此函数保留供外部覆盖。
pub fn api_set_active_account(account_json: String) -> anyhow::Result<bool> {
    *crate::lock_or_recover(&ACTIVE_ACCOUNT, "ACTIVE_ACCOUNT") = Some(account_json);
    Ok(true)
}

/// 初始化后端并设置数据根路径
///
/// V3.5.3: 纯 Rust 初始化。
/// 设置全局数据根路径，从 config 加载账户配置注入 ACTIVE_ACCOUNT。
pub fn api_init_with_root(root_path: String) -> anyhow::Result<String> {
    // 存储数据根路径（paths 模块的 DATA_ROOT 被所有持久化层共享）
    let _ = crate::paths::set_data_root(&root_path);

    // 纯 Rust 配置加载
    let config_path = crate::paths::config_dir().join("default.toml");
    if let Err(e) = crate::config::config_load_file(config_path.to_string_lossy().as_ref()) {
        tracing::warn!("配置加载失败: {e}");
    }

    // 注入账户信息到 ACTIVE_ACCOUNT
    if let Some(account_json) = crate::config::config_get_string("accounts") {
        *crate::lock_or_recover(&ACTIVE_ACCOUNT, "ACTIVE_ACCOUNT") = Some(account_json);
    }

    // 初始化双核存储引擎（redb + Tantivy）。失败时仅记录警告，
    // 让调用方仍然可以查询账户信息等不依赖存储的能力；
    // 依赖存储的 API 在首次访问时报错。
    if let Err(e) = storage::ensure_store() {
        tracing::warn!("存储引擎初始化失败: {e}");
    }

    // 初始化 Sentinel — 复用同一 redb 实例，避免重复创建表。
    // 仅在存储已成功初始化时设置；Sentinel 不可用时协议层走 Fail Open。
    if crate::sentinel::try_global_sentinel().is_none() {
        if let Ok(store) = storage::ensure_store() {
            crate::sentinel::init_sentinel(store.redb().clone());
            tracing::info!("Sentinel 已初始化（共享 redb 实例）");
        }
    }

    // 初始化事件总线（Flutter 模式不经过 main.rs，需在此处启动）
    crate::event_bus::init();

    Ok(format!("Pearl {}", env!("CARGO_PKG_VERSION")))
}

/// 获取数据根路径
pub fn api_data_root() -> anyhow::Result<String> {
    Ok(crate::paths::data_root().to_string_lossy().into_owned())
}

/// 获取账户信息（直通轨，从 Rust 全局 ACTIVE_ACCOUNT 解析）
pub fn api_account_info() -> anyhow::Result<AccountInfo> {
    let guard = crate::lock_or_recover(&ACTIVE_ACCOUNT, "ACTIVE_ACCOUNT");
    match guard.as_ref() {
        Some(json_str) => {
            let v: serde_json::Value = serde_json::from_str(json_str)?;
            Ok(AccountInfo {
                name: v["name"].as_str().unwrap_or("未命名").to_string(),
                email: v["email"].as_str().unwrap_or("").to_string(),
                provider: v["provider"].as_str().unwrap_or("unknown").to_string(),
                connected: true,
            })
        }
        None => Ok(AccountInfo {
            name: "未配置".to_string(),
            email: String::new(),
            provider: "none".to_string(),
            connected: false,
        }),
    }
}

/// 健康检查
pub fn api_health_check() -> anyhow::Result<String> {
    Ok("ok".to_string())
}

/// 发送邮件（直通轨，通过 Rust SmtpSession 直连 SMTP 服务器）
pub fn api_send_mail(
    to: String,
    subject: String,
    body: String,
    cc: Option<String>,
    encrypt: Option<bool>,
) -> anyhow::Result<SendResult> {
    // 读取 SMTP 配置
    let smtp_host = crate::config::config_get_string("accounts.smtp_host")
        .or_else(|| crate::config::config_get_string("server.smtp.host"))
        .unwrap_or_default();
    let smtp_port = crate::config::config_get_int("accounts.smtp_port")
        .or_else(|| crate::config::config_get_int("server.smtp.port"))
        .unwrap_or(587) as u16;
    let username = crate::config::config_get_string("accounts.username")
        .or_else(|| crate::config::config_get_string("accounts.email"))
        .unwrap_or_default();
    let password = {
        let vault = crate::vault::global_vault();
        let acct_id = crate::config::config_get_string("accounts.id").unwrap_or_default();
        if vault.is_initialized() && !acct_id.is_empty() {
            vault
                .get(&format!("account:{acct_id}:password"))
                .unwrap_or_default()
        } else {
            String::new()
        }
    };
    let from_email =
        crate::config::config_get_string("accounts.email").unwrap_or_else(|| username.clone());

    if smtp_host.is_empty() || username.is_empty() {
        return Ok(SendResult {
            success: false,
            message: Some("SMTP 未配置，请在设置中配置发件服务器".into()),
        });
    }

    // 连接 SMTP 服务器
    let mut session = crate::protocol::smtp::SmtpSession::new(&smtp_host, smtp_port);
    if let Err(e) = session.connect(&username, &password) {
        return Ok(SendResult {
            success: false,
            message: Some(format!("SMTP 连接失败: {e}")),
        });
    }

    // 解析收件人列表
    let to_list: Vec<String> = to
        .split(',')
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .collect();
    let cc_list: Option<Vec<String>> = cc.map(|c| {
        c.split(',')
            .map(|s| s.trim().to_string())
            .filter(|s| !s.is_empty())
            .collect()
    });

    // PGP 加密处理
    let final_body = if encrypt == Some(true) {
        let first_recipient = to_list.first().cloned().unwrap_or_default();
        match super::e2ee::api_e2ee_encrypt_mail(body.clone(), first_recipient) {
            Ok(encrypted) => encrypted,
            Err(e) => {
                return Ok(SendResult {
                    success: false,
                    message: Some(format!("加密失败: {e}")),
                });
            }
        }
    } else {
        body.clone()
    };

    // 发送
    match session.send(
        &from_email,
        &to_list,
        cc_list.as_deref(),
        &subject,
        &final_body,
    ) {
        Ok(_) => Ok(SendResult {
            success: true,
            message: Some("发送成功".into()),
        }),
        Err(e) => Ok(SendResult {
            success: false,
            message: Some(format!("发送失败: {e}")),
        }),
    }
}

/// 下载附件（直通轨，从 storage 读取附件内容，返回 JSON 含 base64）
pub fn api_download_attachment(mail_id: String, filename: String) -> anyhow::Result<Vec<u8>> {
    let store = storage::ensure_store()?;
    let mail = store
        .get_mail(&mail_id)
        .map_err(|e| anyhow::anyhow!("{e}"))?
        .ok_or_else(|| anyhow::anyhow!("邮件不存在: {mail_id}"))?;

    // 按文件名匹配附件
    let attachment = mail
        .attachments
        .iter()
        .find(|a| a.filename == filename)
        .ok_or_else(|| anyhow::anyhow!("附件 '{filename}' 不存在"))?;

    if attachment.content.is_empty() {
        return Err(anyhow::anyhow!("附件内容为空（旧数据未存储二进制内容）"));
    }

    // base64 编码内容
    let content_b64 = crate::encoding::base64_encode(&attachment.content);

    let response = serde_json::json!({
        "filename": attachment.filename,
        "mime_type": attachment.mime_type,
        "content_base64": content_b64,
        "size": attachment.size,
    });
    Ok(response.to_string().into_bytes())
}

// 让 MailInfo 参与本模块的类型解析（保留原有签名可见性）
#[allow(dead_code)]
fn _mail_info_marker(_: MailInfo) {}
