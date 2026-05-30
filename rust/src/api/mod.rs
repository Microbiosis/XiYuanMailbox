// api/mod.rs — Flutter ↔ Rust 桥接层 (flutter_rust_bridge 生成入口)
//
// 编译期 frb_codegen 从此文件生成 Dart 类。
//
// 调用路径:
//   直通轨 (已迁移): Dart → FRB → api/storage.rs → storage/store.rs (redb)
//     - fetch_inbox, fetch_mail, toggle_read, toggle_star, delete, search, search_query
//     - account_info (从 ACTIVE_ACCOUNT 全局解析)
//   直通轨: 所有函数均走 Rust 直调

use serde::{Deserialize, Serialize};
use serde_json::json;
use std::sync::{Arc, Mutex, OnceLock};

// storage 子模块在 api/storage.rs 中导入，此处保留全局句柄类型引用
use crate::storage::{Searcher, Store};

static DATA_ROOT: OnceLock<String> = OnceLock::new();
/// 活跃账户配置 JSON — init_app 从 config 注入
/// V3.5.2+: Mutex 支持多次设置（账户切换/更新）
pub(crate) static ACTIVE_ACCOUNT: Mutex<Option<String>> = Mutex::new(None);

/// 双核存储引擎全局句柄（首次访问时惰性初始化，Flutter/CLI 共享）
static STORE: OnceLock<Arc<Store>> = OnceLock::new();
static SEARCHER: OnceLock<Arc<Searcher>> = OnceLock::new();
static STORAGE_INIT: std::sync::Mutex<()> = std::sync::Mutex::new(());

// frb_generated.rs 生成代码需要此类型在 api 模块作用域内
#[doc(hidden)]
pub use serde_json::Value;

// ═══════════════════════════════════════════════════════════
// 数据模型
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct MailInfo {
    pub id: String,
    #[serde(default)]
    pub message_id: Option<String>,
    pub from: String,
    pub to: String,
    #[serde(default)]
    pub cc: Option<String>,
    pub subject: String,
    #[serde(default)]
    pub body: Option<String>,
    #[serde(default)]
    pub date: Option<String>,
    #[serde(default)]
    pub is_read: bool,
    #[serde(default)]
    pub is_starred: bool,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub attachments: Vec<AttachmentInfo>,
    #[serde(default)]
    pub is_encrypted: bool,
    #[serde(default)]
    pub is_signed: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    #[serde(default)]
    pub content_id: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AccountInfo {
    pub name: String,
    pub email: String,
    pub provider: String,
    pub connected: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize, Default)]
pub struct SearchResult {
    #[serde(default)]
    pub mails: Vec<MailInfo>,
    pub total: u64,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SendResult {
    pub success: bool,
    pub message: Option<String>,
}

// ═══════════════════════════════════════════════════════════
// API 函数
// ═══════════════════════════════════════════════════════════

/// 初始化后端
pub fn api_init() -> anyhow::Result<String> {
    api_init_with_root(".".to_string())
}

/// 设置活跃账户（存入 Rust 全局）
///
/// V3.5.2: 通常由 init_app 自动从 config 注入，此函数保留供外部覆盖。
pub fn api_set_active_account(account_json: String) -> anyhow::Result<bool> {
    *ACTIVE_ACCOUNT.lock().unwrap() = Some(account_json);
    Ok(true)
}

/// 初始化后端并设置数据根路径
///
/// V3.5.2: 纯 Rust 初始化。
/// 设置全局数据根路径，从 config 加载账户配置注入 ACTIVE_ACCOUNT。
pub fn api_init_with_root(root_path: String) -> anyhow::Result<String> {
    // 存储数据根路径
    let _ = DATA_ROOT.set(root_path.clone());

    // 纯 Rust 配置加载
    let config_path = format!("{}/config/default.toml", root_path);
    if let Err(e) = crate::config::config_load_file(&config_path) {
        tracing::warn!("配置加载失败: {e}");
    }

    // 注入账户信息到 ACTIVE_ACCOUNT
    if let Some(account_json) = crate::config::config_get_string("accounts") {
        *ACTIVE_ACCOUNT.lock().unwrap() = Some(account_json);
    }

    Ok(format!("Pearl {}", env!("CARGO_PKG_VERSION")))
}

/// 获取数据根路径
pub fn api_data_root() -> anyhow::Result<String> {
    Ok(DATA_ROOT.get().cloned().unwrap_or_else(|| ".".to_string()))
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
    let password = crate::config::config_get_string("accounts.password")
        .unwrap_or_default();
    let from_email = crate::config::config_get_string("accounts.email")
        .unwrap_or_else(|| username.clone());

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
    let to_list: Vec<String> = to.split(',').map(|s| s.trim().to_string()).filter(|s| !s.is_empty()).collect();
    let cc_list: Option<Vec<String>> = cc.map(|c| c.split(',').map(|s| s.trim().to_string()).filter(|s| !s.is_empty()).collect());

    // PGP 加密处理
    let final_body = if encrypt == Some(true) {
        let first_recipient = to_list.first().cloned().unwrap_or_default();
        match e2ee::api_e2ee_encrypt_mail(body.clone(), first_recipient) {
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

/// 获取账户信息（直通轨，从 Rust 全局 ACTIVE_ACCOUNT 解析）
pub fn api_account_info() -> anyhow::Result<AccountInfo> {
    let guard = ACTIVE_ACCOUNT.lock().unwrap();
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

/// 健康检查
pub fn api_health_check() -> anyhow::Result<String> {
    Ok("ok".to_string())
}

// ═══════════════════════════════════════════════════════════
// 插件 API
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginInspectResult {
    pub name: String,
    pub id: String,
    pub version: Option<String>,
    pub permissions: Vec<String>,
    pub risk_level: u8,
    pub passed: bool,
    pub error: Option<String>,
}

/// 审查插件源码（解析 manifest，不执行代码）
pub fn api_plugin_inspect(source_code: String) -> anyhow::Result<PluginInspectResult> {
    let info = crate::plugin_loader::inspect_plugin_source(&source_code)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(PluginInspectResult {
        name: info.name,
        id: info.id.unwrap_or_default(),
        version: info.version,
        permissions: info.permissions,
        risk_level: info.risk,
        passed: true,
        error: None,
    })
}

/// 安装 WASM 插件
///
/// source_code 为 plugin.toml 清单内容。
/// WASM 二进制文件需已存在于清单同目录下（由 Flutter 下载后传入路径）。
///
/// 流程：
///   1. 解析清单，校验权限
///   2. 扫描插件目录找到对应 WASM 文件
///   3. 加载到 WASM 运行时
pub fn api_plugin_install(source_code: String) -> anyhow::Result<PluginInspectResult> {
    // 1. 解析清单
    let manifest = crate::wasm::manifest::parse_manifest(&source_code)
        .map_err(|e| anyhow::anyhow!("清单解析失败: {e}"))?;

    // 2. 校验 ID 格式
    if let Err(e) = crate::wasm::manifest::validate_plugin_id(&manifest.plugin.id) {
        return Err(anyhow::anyhow!("插件 ID 无效: {e}"));
    }

    // 3. 计算风险评分
    let risk = crate::wasm::manifest::risk_assessment(&manifest);

    // 4. 提取权限列表
    let permissions: Vec<String> = manifest.permissions.iter().map(|p| p.name.clone()).collect();

    // 5. 查找 WASM 文件
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    let mut wasm_path = None;
    for dir in &plugin_dirs {
        let candidate = dir.join(&manifest.plugin.id).join(
            manifest.entry.wasm.as_deref().unwrap_or("plugin.wasm"),
        );
        if candidate.exists() {
            wasm_path = Some(candidate);
            break;
        }
    }

    let wasm_file = wasm_path.ok_or_else(|| {
        anyhow::anyhow!("未找到 WASM 文件，请先下载插件包到 plugins/ 目录")
    })?;

    // 6. 加载到运行时
    let data_dir = format!("data/plugins/{}", manifest.plugin.id);
    let rt = crate::wasm::get_wasm_runtime();
    let guard = rt.read().map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;
    guard
        .load_plugin(&manifest.plugin.id, &wasm_file, &manifest, &data_dir)
        .map_err(|e| anyhow::anyhow!("插件加载失败: {e}"))?;

    Ok(PluginInspectResult {
        name: manifest.plugin.name,
        id: manifest.plugin.id,
        version: Some(manifest.plugin.version),
        permissions,
        risk_level: risk,
        passed: true,
        error: None,
    })
}

// ═══════════════════════════════════════════════════════════
// 事件总线 API
// ═══════════════════════════════════════════════════════════

/// 事件推送流 — frb 将此 StreamSink 映射为 Dart `Stream<Uint8List>`。
///
/// Flutter 端通过 `apiEventStream().listen(...)` 消费事件，
/// 无需定时轮询。线程通过 blocking_recv 阻塞等待新事件，
/// Sink 关闭（Flutter 取消订阅）时自动退出。
pub fn api_event_stream(s: crate::frb_generated::StreamSink<Vec<u8>>) {
    let mut rx = crate::event_bus::subscribe();
    std::thread::spawn(move || loop {
        match rx.blocking_recv() {
            Ok(event) => {
                let json = serde_json::to_vec(&event).unwrap_or_default();
                if s.add(json).is_err() {
                    break; // Sink 已关闭
                }
            }
            Err(tokio::sync::broadcast::error::RecvError::Closed) => break,
            Err(tokio::sync::broadcast::error::RecvError::Lagged(n)) => {
                let resync = crate::event_bus::Event::FullResync {
                    lost_count: n,
                    reason: format!("broadcast lagged {} events", n),
                };
                let json = serde_json::to_vec(&resync).unwrap_or_default();
                if s.add(json).is_err() {
                    break;
                }
            }
        }
    });
}

pub fn api_event_poll() -> anyhow::Result<Vec<serde_json::Value>> {
    let mut rx = crate::event_bus::subscribe();
    let mut events = Vec::new();
    let mut lagged_count: u64 = 0;

    loop {
        match rx.try_recv() {
            Ok(event) => events.push(serde_json::to_value(&event)?),
            Err(tokio::sync::broadcast::error::TryRecvError::Empty) => break,
            Err(tokio::sync::broadcast::error::TryRecvError::Closed) => break,
            Err(tokio::sync::broadcast::error::TryRecvError::Lagged(n)) => {
                lagged_count += n;
                continue;
            }
        }
    }

    if lagged_count > 0 {
        let resync = crate::event_bus::Event::FullResync {
            lost_count: lagged_count,
            reason: format!("broadcast buffer overflow: {} events dropped", lagged_count),
        };
        events.insert(0, serde_json::to_value(&resync)?);
    }

    Ok(events)
}

/// 发布事件 — event_type 白名单校验 + payload 合法性校验
pub fn api_event_publish(event_type: String, payload_json: String) -> anyhow::Result<bool> {
    if !crate::event_bus::Event::is_valid_event_type(&event_type) {
        return Err(anyhow::anyhow!("未知事件类型: {}", event_type));
    }
    // 校验 payload 为合法 JSON（防止结构注）
    let payload: serde_json::Value = serde_json::from_str(&payload_json)
        .map_err(|e| anyhow::anyhow!("payload_json 不是有效 JSON: {e}"))?;

    let full_json = json!({
        "type": event_type,
        "data": payload,
    });
    let event: crate::event_bus::Event = serde_json::from_value(full_json)?;
    crate::event_bus::publish(event);
    Ok(true)
}

// ═══════════════════════════════════════════════════════════
// 联系人 API
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ContactInfo {
    pub id: String,
    pub name: String,
    pub email: String,
    #[serde(default)]
    pub phone: Option<String>,
    #[serde(default)]
    pub group_name: Option<String>,
    #[serde(default)]
    pub avatar_url: Option<String>,
}

// ═══════════════════════════════════════════════════════════
// 联系人 API — 委托 contact 子模块 (redb 持久化)
// ═══════════════════════════════════════════════════════════

/// 获取联系人列表
pub fn api_fetch_contacts() -> anyhow::Result<Vec<ContactInfo>> {
    contact::api_contact_fetch_all()
}

/// 添加联系人
pub fn api_add_contact(
    name: String,
    email: String,
    phone: Option<String>,
    group_name: Option<String>,
) -> anyhow::Result<ContactInfo> {
    contact::api_contact_add(name, email, phone, group_name)
}

/// 更新联系人
pub fn api_update_contact(
    id: String,
    name: Option<String>,
    email: Option<String>,
    phone: Option<String>,
    group_name: Option<String>,
) -> anyhow::Result<bool> {
    contact::api_contact_update(id, name, email, phone, group_name)
}

/// 删除联系人
pub fn api_delete_contact(id: String) -> anyhow::Result<bool> {
    contact::api_contact_delete(id)
}

// ═══════════════════════════════════════════════════════════
// 子模块声明 — 按子系统拆分，消除 589 行单文件
// ═══════════════════════════════════════════════════════════

pub mod account;
pub mod ai;
pub mod canvas;
pub mod cleanup;
pub mod contact;
pub mod e2ee;
pub mod export;
pub mod offline;
pub mod rule;
pub mod storage;

// Canvas 像素画布 API
pub use canvas::*;

// ═══════════════════════════════════════════════════════════
// 存储引擎直通轨 — 薄包装函数 (FRB codegen 扫描入口)
//
// FRB 只扫描 rust_input (crate::api) 中直接定义的 pub fn，
// 子模块函数需在此处显式委托，Dart 侧才能生成绑定。
// Rust 内部仍可直接调用 storage::* 函数。
// ═══════════════════════════════════════════════════════════

/// 初始化存储引擎（直通轨惰性初始化）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_init() -> anyhow::Result<bool> {
    storage::api_storage_init()
}

/// 搜索邮件（直通轨，支持多条件过滤）
pub fn api_storage_search(
    text: Option<String>,
    folder: Option<String>,
    is_read: Option<bool>,
    is_starred: Option<bool>,
    has_attachments: Option<bool>,
    limit: Option<usize>,
    offset: Option<usize>,
) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_search(text, folder, is_read, is_starred, has_attachments, limit, offset)
}

/// 切换已读状态（直通轨）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_read(mail_id)
}

/// 切换星标状态（直通轨）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_star(mail_id)
}

/// 删除邮件（直通轨）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_delete(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_delete(mail_id)
}

/// 获取单封邮件（直通轨）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_fetch_mail(mail_id: String) -> anyhow::Result<Option<MailInfo>> {
    storage::api_storage_fetch_mail(mail_id)
}

/// 按文件夹获取邮件列表（直通轨）
pub fn api_storage_fetch_inbox(
    folder: String,
    limit: u32,
    offset: u32,
) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_fetch_inbox(folder, limit, offset)
}

/// IMAP 风格查询字符串搜索（直通轨）
pub fn api_storage_search_query(query: String) -> anyhow::Result<SearchResult> {
    storage::api_storage_search_query(query)
}

// ═══════════════════════════════════════════════════════════
// 兼容层 — FRB 生成代码仍引用旧函数名，委托到直通轨
// ═══════════════════════════════════════════════════════════

/// 获取收件箱（兼容旧名，委托 storage 直通轨）
pub fn api_fetch_inbox(folder: String, limit: u32, offset: u32) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_fetch_inbox(folder, limit, offset)
}

/// 获取单封邮件（兼容旧名，委托 storage 直通轨）
pub fn api_fetch_mail(mail_id: String) -> anyhow::Result<MailInfo> {
    storage::api_storage_fetch_mail(mail_id)?
        .ok_or_else(|| anyhow::anyhow!("邮件不存在"))
}

/// 删除邮件（兼容旧名，委托 storage 直通轨）
pub fn api_delete_mail(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_delete(mail_id)
}

/// 搜索邮件（兼容旧名，委托 storage 直通轨）
pub fn api_search_mails(query: String) -> anyhow::Result<SearchResult> {
    storage::api_storage_search_query(query)
}

/// 切换星标（兼容旧名，委托 storage 直通轨）
pub fn api_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_star(mail_id)
}

/// 切换已读（兼容旧名，委托 storage 直通轨）
pub fn api_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_read(mail_id)
}

// ═══════════════════════════════════════════════════════════
// 账户管理直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 保存账户（直通轨）
pub fn api_account_save(
    name: String,
    email: String,
    password: String,
    imap_host: String,
    imap_port: u16,
    smtp_host: String,
    smtp_port: u16,
    auth_type: String,
) -> anyhow::Result<account::AccountListItem> {
    account::api_account_save(name, email, password, imap_host, imap_port, smtp_host, smtp_port, auth_type)
}

/// 列出所有账户（直通轨）
pub fn api_account_list() -> anyhow::Result<Vec<account::AccountListItem>> {
    account::api_account_list()
}

/// 删除账户（直通轨）
pub fn api_account_delete(id: String) -> anyhow::Result<bool> {
    account::api_account_delete(id)
}

/// 测试账户连接（直通轨）
pub fn api_account_test_connection(id: String) -> anyhow::Result<account::ConnectionTestResult> {
    account::api_account_test_connection(id)
}

/// 切换活跃账户（直通轨）
pub fn api_account_set_active(id: String) -> anyhow::Result<bool> {
    account::api_account_set_active(id)
}

// ═══════════════════════════════════════════════════════════
// E2EE 直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 生成 PGP 密钥对
pub fn api_e2ee_generate_keypair(
    user_id: String,
    passphrase: String,
) -> anyhow::Result<e2ee::E2EEKeyInfo> {
    e2ee::api_e2ee_generate_keypair(user_id, passphrase)
}

/// 导出公钥
pub fn api_e2ee_export_public_key(fingerprint: String) -> anyhow::Result<String> {
    e2ee::api_e2ee_export_public_key(fingerprint)
}

/// 导入公钥
pub fn api_e2ee_import_public_key(armored_key: String) -> anyhow::Result<e2ee::E2EEKeyInfo> {
    e2ee::api_e2ee_import_public_key(armored_key)
}

/// 加载私钥
pub fn api_e2ee_load_private_key(
    fingerprint: String,
    passphrase: String,
) -> anyhow::Result<e2ee::E2EEOperationResult> {
    e2ee::api_e2ee_load_private_key(fingerprint, passphrase)
}

/// 列出密钥
pub fn api_e2ee_list_keys() -> anyhow::Result<Vec<e2ee::E2EEKeyInfo>> {
    e2ee::api_e2ee_list_keys()
}

/// 删除密钥
pub fn api_e2ee_delete_key(fingerprint: String) -> anyhow::Result<e2ee::E2EEOperationResult> {
    e2ee::api_e2ee_delete_key(fingerprint)
}

/// 加密邮件
pub fn api_e2ee_encrypt_mail(
    plaintext: String,
    recipient_email: String,
) -> anyhow::Result<String> {
    e2ee::api_e2ee_encrypt_mail(plaintext, recipient_email)
}

/// 解密邮件
pub fn api_e2ee_decrypt_mail(ciphertext: String) -> anyhow::Result<String> {
    e2ee::api_e2ee_decrypt_mail(ciphertext)
}

// ═══════════════════════════════════════════════════════════
// 离线队列直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 入队离线操作
pub fn api_offline_enqueue(
    op_type: String,
    params: std::collections::HashMap<String, String>,
    priority: Option<u8>,
) -> anyhow::Result<bool> {
    offline::api_offline_enqueue(op_type, params, priority)
}

/// 列出所有离线操作
pub fn api_offline_list() -> anyhow::Result<Vec<offline::OfflineOpInfo>> {
    offline::api_offline_list()
}

/// 获取队列大小
pub fn api_offline_size() -> anyhow::Result<u32> {
    offline::api_offline_size()
}

/// 清空队列
pub fn api_offline_clear() -> anyhow::Result<bool> {
    offline::api_offline_clear()
}

/// 设置网络状态
pub fn api_offline_set_network(status: String) -> anyhow::Result<bool> {
    offline::api_offline_set_network(status)
}

/// 手动触发重放
pub fn api_offline_replay() -> anyhow::Result<u32> {
    offline::api_offline_replay()
}

// ═══════════════════════════════════════════════════════════
// 规则引擎直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 添加规则
pub fn api_rule_add(rule_info: rule::RuleInfo) -> anyhow::Result<String> {
    rule::api_rule_add(rule_info)
}

/// 获取规则
pub fn api_rule_get(id: String) -> anyhow::Result<Option<rule::RuleInfo>> {
    rule::api_rule_get(id)
}

/// 列出规则 ID
pub fn api_rule_list() -> anyhow::Result<Vec<String>> {
    rule::api_rule_list()
}

/// 删除规则
pub fn api_rule_delete(id: String) -> anyhow::Result<bool> {
    rule::api_rule_delete(id)
}

/// 更新规则
pub fn api_rule_update(
    id: String,
    patch: std::collections::HashMap<String, String>,
) -> anyhow::Result<bool> {
    rule::api_rule_update(id, patch)
}

/// 设置启用状态
pub fn api_rule_set_enabled(id: String, enabled: bool) -> anyhow::Result<bool> {
    rule::api_rule_set_enabled(id, enabled)
}

/// 复制规则
pub fn api_rule_duplicate(id: String, new_name: Option<String>) -> anyhow::Result<Option<String>> {
    rule::api_rule_duplicate(id, new_name)
}

/// 执行规则匹配 + 动作
pub fn api_rule_execute(
    fields: std::collections::HashMap<String, String>,
    folder: Option<String>,
    mode: Option<String>,
    mail_id: String,
) -> anyhow::Result<rule::RuleExecuteResult> {
    rule::api_rule_execute(fields, folder, mode, mail_id)
}

/// 规则统计
pub fn api_rule_stats() -> anyhow::Result<std::collections::HashMap<String, u32>> {
    rule::api_rule_stats()
}

/// 导出规则 JSON
pub fn api_rule_export() -> anyhow::Result<String> {
    rule::api_rule_export()
}

/// 导入规则 JSON
pub fn api_rule_import(json: String) -> anyhow::Result<u32> {
    rule::api_rule_import(json)
}

/// 清空规则
pub fn api_rule_clear() -> anyhow::Result<bool> {
    rule::api_rule_clear()
}

// ═══════════════════════════════════════════════════════════
// 数据导出直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 导出邮件为 CSV
pub fn api_export_mails_csv(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_csv(folder, limit)
}

/// 导出邮件为 HTML
pub fn api_export_mails_html(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_html(folder, limit)
}

/// 导出邮件为 JSON
pub fn api_export_mails_json(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_json(folder, limit)
}

/// 导出联系人为 vCard
pub fn api_export_contacts_vcf() -> anyhow::Result<String> {
    export::api_export_contacts_vcf()
}

/// 导出联系人为 CSV
pub fn api_export_contacts_csv() -> anyhow::Result<String> {
    export::api_export_contacts_csv()
}

/// 导出联系人为 JSON
pub fn api_export_contacts_json() -> anyhow::Result<String> {
    export::api_export_contacts_json()
}

// ═══════════════════════════════════════════════════════════
// 清理向导直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 获取清理预设列表
pub fn api_cleanup_presets() -> anyhow::Result<Vec<cleanup::CleanupPresetInfo>> {
    cleanup::api_cleanup_presets()
}

/// 分析存储
pub fn api_cleanup_analyze(preset_name: String) -> anyhow::Result<cleanup::CleanupAnalysisResult> {
    cleanup::api_cleanup_analyze(preset_name)
}

/// 执行清理
pub fn api_cleanup_execute(preset_name: String) -> anyhow::Result<u32> {
    cleanup::api_cleanup_execute(preset_name)
}

/// 估算可释放空间
pub fn api_cleanup_estimate(preset_name: String) -> anyhow::Result<u64> {
    cleanup::api_cleanup_estimate(preset_name)
}

// ═══════════════════════════════════════════════════════════
// AI 集成直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 配置 AI 后端（自动探测协议 + 自动判定信任等级）
pub fn api_ai_setup(
    endpoint: String,
    api_key: Option<String>,
    model: Option<String>,
) -> anyhow::Result<ai::AiBackendInfo> {
    ai::api_ai_setup(endpoint, api_key, model)
}

/// 确认隐私风险
pub fn api_ai_confirm_privacy() -> anyhow::Result<bool> {
    ai::api_ai_confirm_privacy()
}

/// 获取 AI 状态
pub fn api_ai_status() -> anyhow::Result<ai::AiStatus> {
    ai::api_ai_status()
}

/// 检查 AI 是否可用
pub fn api_ai_is_available() -> anyhow::Result<bool> {
    ai::api_ai_is_available()
}

/// 通用 Chat 请求
pub fn api_ai_chat(
    prompt: String,
    system_prompt: Option<String>,
    model: Option<String>,
) -> anyhow::Result<String> {
    ai::api_ai_chat(prompt, system_prompt, model)
}

/// 邮件摘要
pub fn api_ai_summarize(text: String) -> anyhow::Result<String> {
    ai::api_ai_summarize(text)
}

/// 邮件翻译
pub fn api_ai_translate(text: String, target_lang: Option<String>) -> anyhow::Result<String> {
    ai::api_ai_translate(text, target_lang)
}

/// AI 回复草稿
pub fn api_ai_reply_draft(
    original_email: String,
    tone: Option<String>,
) -> anyhow::Result<String> {
    ai::api_ai_reply_draft(original_email, tone)
}

// 向后兼容包装（frb_generated.rs 旧版引用，codegen 后删除）
pub fn api_ai_setup_ollama(host: String) -> anyhow::Result<bool> {
    ai::api_ai_setup(host, None, None).map(|_| true)
}
pub fn api_ai_setup_openai(
    endpoint: String,
    api_key: String,
    model: Option<String>,
) -> anyhow::Result<bool> {
    ai::api_ai_setup(endpoint, Some(api_key), model).map(|_| true)
}
