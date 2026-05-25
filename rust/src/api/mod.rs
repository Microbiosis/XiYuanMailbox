// api/mod.rs — Flutter ↔ Rust 桥接层 (flutter_rust_bridge 生成入口)
//
// 编译期 frb_codegen 从此文件生成 Dart 类。
//
// 调用路径:
//   直通轨 (已迁移): Dart → FRB → api/storage.rs → storage/store.rs (redb)
//     - fetch_inbox, fetch_mail, toggle_read, toggle_star, delete, search, search_query
//     - account_info (从 ACTIVE_ACCOUNT 全局解析)
//   直通轨 (已迁移): 所有函数均走 Rust 直调，无 Lua 中转
//
// 安全模型:
//   - 瞬态 VM: API 调用从 VmPool 借独立 VM，用完归还（零状态泄漏）。
//   - 无注入: 参数通过 mlua 类型系统传递，不拼接 Lua 脚本。
//   - 线程安全: 每线程独立 VM，无共享可变状态。

use mlua::Table;
use serde::{Deserialize, Serialize};
use serde_json::json;
use std::sync::{Arc, OnceLock};

// storage 子模块在 api/storage.rs 中导入，此处保留全局句柄类型引用
use crate::storage::{Searcher, Store};

static DATA_ROOT: OnceLock<String> = OnceLock::new();
/// 活跃账户配置 JSON — init_app 从 config 注入, with_vm 注入到每个瞬态 VM
/// V3.5.2: 纯 Rust 初始化，不再依赖 init.lua
pub(crate) static ACTIVE_ACCOUNT: OnceLock<String> = OnceLock::new();

/// 双核存储引擎全局句柄（首次访问时惰性初始化，Flutter/CLI 共享）
static STORE: OnceLock<Arc<Store>> = OnceLock::new();
static SEARCHER: OnceLock<Arc<Searcher>> = OnceLock::new();
static STORAGE_INIT: std::sync::Mutex<()> = std::sync::Mutex::new(());

// frb_generated.rs 生成代码需要此类型在 api 模块作用域内
#[doc(hidden)]
pub use serde_json::Value;

// ═══════════════════════════════════════════════════════════
// 瞬态 VM 获取（VmPool 优先，未初始化时降级创建）
// ═══════════════════════════════════════════════════════════

fn with_vm<R>(f: impl FnOnce(&mlua::Lua) -> anyhow::Result<R>) -> anyhow::Result<R> {
    // VmPool 已初始化 → 借用瞬态 VM（零状态泄漏）
    if let Some(pool) = crate::vm_pool::try_global() {
        let guard = pool.acquire();
        let lua = guard.lua();
        // 注入全局状态（每个 VM 共享的 Rust 侧数据）
        if let Some(root) = DATA_ROOT.get() {
            let _ = lua.globals().set("_XIYUAN_DATA_ROOT", root.as_str());
        }
        if let Some(acct) = ACTIVE_ACCOUNT.get() {
            let _ = lua.globals().set("_XIYUAN_ACTIVE_ACCOUNT", acct.as_str());
        }
        return f(lua);
    }
    // 降级：VmPool 未初始化（例如 api_init 尚未调用）
    let vm = crate::new_vm()?;
    if let Some(root) = DATA_ROOT.get() {
        let _ = vm.globals().set("_XIYUAN_DATA_ROOT", root.as_str());
    }
    if let Some(acct) = ACTIVE_ACCOUNT.get() {
        let _ = vm.globals().set("_XIYUAN_ACTIVE_ACCOUNT", acct.as_str());
    }
    f(&vm)
}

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
// Lua ext 函数调用辅助（无脚本拼接，防注入）
// ═══════════════════════════════════════════════════════════

/// 获取 ext 表中的函数并调用，参数通过 mlua 安全传递
fn call_ext(
    lua: &mlua::Lua,
    fn_name: &str,
    args: impl mlua::IntoLuaMulti,
) -> anyhow::Result<String> {
    let ext: Table = lua.globals().get("ext")?;
    let func: mlua::Function = ext.get(fn_name)?;
    let result: mlua::Value = func.call(args)?;
    Ok(crate::vm_pool::value_to_string_pub(&result))
}

/// 检测 ext 函数返回的 JSON 是否包含错误对象 `{"error": {...}}`
fn is_error_response(json_str: &str) -> bool {
    if let Ok(v) = serde_json::from_str::<serde_json::Value>(json_str) {
        v.get("error").is_some()
    } else {
        false
    }
}

/// 从 JSON 反序列化，自动处理错误响应（错误时返回 Err）
fn parse_or_error<T: serde::de::DeserializeOwned>(
    json_str: &str,
    err_msg: &str,
) -> anyhow::Result<T> {
    if is_error_response(json_str) {
        return Err(anyhow::anyhow!("{err_msg}"));
    }
    Ok(serde_json::from_str(json_str)?)
}

/// 从 JSON 反序列化，错误时返回默认值
fn parse_or_default<T: serde::de::DeserializeOwned + Default>(json_str: &str) -> T {
    if is_error_response(json_str) {
        return T::default();
    }
    serde_json::from_str(json_str).unwrap_or_default()
}

// ═══════════════════════════════════════════════════════════
// API 函数
// ═══════════════════════════════════════════════════════════

/// 初始化后端
pub fn api_init() -> anyhow::Result<String> {
    api_init_with_root(".".to_string())
}

/// 设置活跃账户（存入 Rust 全局 → 所有 VM 可见）
///
/// V3.5.2: 通常由 init_app 自动从 config 注入，此函数保留供外部覆盖。
pub fn api_set_active_account(account_json: String) -> anyhow::Result<bool> {
    let _ = ACTIVE_ACCOUNT.set(account_json);
    Ok(true)
}

/// 初始化后端并设置数据根路径
///
/// V3.5.2: 纯 Rust 初始化（跳过 init.lua）。
/// 设置全局数据根路径，从 config 加载账户配置注入 ACTIVE_ACCOUNT。
pub fn api_init_with_root(root_path: String) -> anyhow::Result<String> {
    // 存储数据根路径（供 VmPool VM 自动注入）
    let _ = DATA_ROOT.set(root_path.clone());

    // 触发 LuaHost 初始化 → 同时初始化 VmPool + 注入账户
    let host = crate::lua_host::LuaHost::global();
    host.init_app(&root_path)?;

    Ok(format!("Pearl {}", env!("CARGO_PKG_VERSION")))
}

/// 获取数据根路径
pub fn api_data_root() -> anyhow::Result<String> {
    Ok(DATA_ROOT.get().cloned().unwrap_or_else(|| ".".to_string()))
}

/// 获取收件箱
pub fn api_fetch_inbox(folder: String, limit: u32, offset: u32) -> anyhow::Result<Vec<MailInfo>> {
    with_vm(|lua| {
        let json_str = call_ext(lua, "mail_list", (folder, limit, offset))?;
        Ok(parse_or_default(&json_str))
    })
}

/// 获取单封邮件
pub fn api_fetch_mail(mail_id: String) -> anyhow::Result<MailInfo> {
    with_vm(|lua| {
        let json_str = call_ext(lua, "mail_get", (mail_id,))?;
        parse_or_error(&json_str, "邮件不存在或账户未配置")
    })
}

/// 发送邮件（直通轨，通过 Rust SmtpSession 直连 SMTP 服务器）
pub fn api_send_mail(
    to: String,
    subject: String,
    body: String,
    cc: Option<String>,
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

    // 发送
    match session.send(
        &from_email,
        &to_list,
        cc_list.as_deref(),
        &subject,
        &body,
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

/// 调用 Lua mail 函数，返回布尔结果
fn call_mail_bool(lua: &mlua::Lua, fn_name: &str, mail_id: &str) -> anyhow::Result<bool> {
    let s = call_ext(lua, fn_name, (mail_id,))?;
    Ok(s == "true")
}

/// 删除邮件
pub fn api_delete_mail(mail_id: String) -> anyhow::Result<bool> {
    with_vm(|lua| call_mail_bool(lua, "mail_delete", &mail_id))
}

/// 搜索邮件
pub fn api_search_mails(query: String) -> anyhow::Result<SearchResult> {
    with_vm(|lua| {
        let json_str = call_ext(lua, "mail_search", (query,))?;
        Ok(parse_or_default(&json_str))
    })
}

/// 获取账户信息（直通轨，从 Rust 全局 ACTIVE_ACCOUNT 解析，免 Lua 中转）
pub fn api_account_info() -> anyhow::Result<AccountInfo> {
    match ACTIVE_ACCOUNT.get() {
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

/// 切换星标
pub fn api_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    with_vm(|lua| call_mail_bool(lua, "mail_toggle_star", &mail_id))
}

/// 切换已读
pub fn api_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    with_vm(|lua| call_mail_bool(lua, "mail_toggle_read", &mail_id))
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
    with_vm(|_lua| Ok("ok".to_string()))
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

/// 安装已审查通过的插件（使用瞬态沙箱 VM）
pub fn api_plugin_install(source_code: String) -> anyhow::Result<bool> {
    with_vm(|lua| {
        crate::plugin_loader::install_plugin_source(lua, &source_code)
            .map_err(|e| anyhow::anyhow!("{e}"))?;
        Ok(true)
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

static CONTACTS: std::sync::RwLock<Option<Vec<ContactInfo>>> =
    std::sync::RwLock::new(None);

fn init_default_contacts() -> Vec<ContactInfo> {
    vec![
        ContactInfo {
            id: "contact-1".into(),
            name: "张三".into(),
            email: "zhangsan@example.com".into(),
            phone: None,
            group_name: Some("工作".into()),
            avatar_url: None,
        },
        ContactInfo {
            id: "contact-2".into(),
            name: "李四".into(),
            email: "lisi@example.com".into(),
            phone: Some("13800138000".into()),
            group_name: Some("朋友".into()),
            avatar_url: None,
        },
        ContactInfo {
            id: "contact-3".into(),
            name: "王五".into(),
            email: "wangwu@example.com".into(),
            phone: None,
            group_name: None,
            avatar_url: None,
        },
    ]
}

/// 获取联系人列表
pub fn api_fetch_contacts() -> anyhow::Result<Vec<ContactInfo>> {
    let mut guard = CONTACTS.write().unwrap();
    if guard.is_none() {
        *guard = Some(init_default_contacts());
    }
    Ok(guard.as_ref().unwrap().clone())
}

/// 添加联系人
pub fn api_add_contact(name: String, email: String, phone: Option<String>, group_name: Option<String>) -> anyhow::Result<ContactInfo> {
    let mut guard = CONTACTS.write().unwrap();
    let contacts = guard.get_or_insert_with(init_default_contacts);
    let id = format!("contact-{}", std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos());
    let contact = ContactInfo {
        id,
        name,
        email,
        phone,
        group_name,
        avatar_url: None,
    };
    contacts.push(contact.clone());
    Ok(contact)
}

/// 更新联系人
pub fn api_update_contact(id: String, name: Option<String>, email: Option<String>, phone: Option<String>, group_name: Option<String>) -> anyhow::Result<bool> {
    let mut guard = CONTACTS.write().unwrap();
    let contacts = guard.get_or_insert_with(init_default_contacts);
    if let Some(c) = contacts.iter_mut().find(|c| c.id == id) {
        if let Some(n) = name { c.name = n; }
        if let Some(e) = email { c.email = e; }
        if let Some(p) = phone { c.phone = Some(p); }
        if let Some(g) = group_name { c.group_name = Some(g); }
        Ok(true)
    } else {
        Err(anyhow::anyhow!("联系人不存在: {id}"))
    }
}

/// 删除联系人
pub fn api_delete_contact(id: String) -> anyhow::Result<bool> {
    let mut guard = CONTACTS.write().unwrap();
    let contacts = guard.get_or_insert_with(init_default_contacts);
    let len_before = contacts.len();
    contacts.retain(|c| c.id != id);
    Ok(contacts.len() < len_before)
}

// ═══════════════════════════════════════════════════════════
// 子模块声明 — 按子系统拆分，消除 589 行单文件
// ═══════════════════════════════════════════════════════════

pub mod canvas;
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

/// 按文件夹获取邮件列表（直通轨，免 Lua 中转）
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
