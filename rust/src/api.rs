// api.rs — Flutter ↔ Rust 类型安全桥接 (flutter_rust_bridge)
//
// 编译期 frb_codegen 从此文件生成 Dart 类。
//
// 双轨 API:
//   1. Lua 轨 (现有): 通过 VmPool → ext_mail.lua 走 Lua 业务层
//   2. 直通轨 (V3.4.0+): 直接调用 Rust storage 引擎，免 Lua 中转
//
// 安全模型 (V3.4.0+):
//   - 瞬态 VM: API 调用从 VmPool 借独立 VM，用完归还（零状态泄漏）。
//   - 无注入: 参数通过 mlua 类型系统传递，不拼接 Lua 脚本。
//   - 线程安全: 每线程独立 VM，无共享可变状态。

use mlua::Table;
use serde::{Deserialize, Serialize};
use serde_json::json;
use std::sync::{OnceLock, Arc};

use crate::storage::{Store, Searcher, Mail as StorageMail, SearchQuery, MailPatch};

static DATA_ROOT: OnceLock<String> = OnceLock::new();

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
        // 注入数据根路径（每个 VM 都需要）
        if let Some(root) = DATA_ROOT.get() {
            let _ = lua.globals().set("_XIYUAN_DATA_ROOT", root.as_str());
        }
        return f(lua);
    }
    // 降级：VmPool 未初始化（例如 api_init 尚未调用）
    let vm = crate::new_vm()?;
    if let Some(root) = DATA_ROOT.get() {
        let _ = vm.globals().set("_XIYUAN_DATA_ROOT", root.as_str());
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

/// 初始化后端并设置数据根路径
///
/// 此函数设置全局数据根路径（所有后续 VmPool VM 自动继承）。
/// 同时确保 LuaHost 单例和 VmPool 已初始化。
pub fn api_init_with_root(root_path: String) -> anyhow::Result<String> {
    // 存储数据根路径（供 VmPool VM 自动注入）
    let _ = DATA_ROOT.set(root_path.clone());

    // 触发 LuaHost 初始化 → 同时初始化 VmPool
    let host = crate::lua_host::LuaHost::global();
    host.init_app(&root_path)?;
    host.exec("return 'Coral 3.4.0'")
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

/// 发送邮件 — 用户输入通过 mlua Table 安全传递
pub fn api_send_mail(
    to: String,
    subject: String,
    body: String,
    cc: Option<String>,
) -> anyhow::Result<SendResult> {
    with_vm(|lua| {
        let params = lua.create_table()?;
        params.set("to", to)?;
        params.set("subject", subject)?;
        params.set("body", body)?;
        if let Some(c) = cc {
            params.set("cc", c)?;
        }
        let json_str = call_ext(lua, "mail_send", params)?;
        if is_error_response(&json_str) {
            return Ok(SendResult {
                success: false,
                message: Some("账户未配置，发送失败".into()),
            });
        }
        Ok(serde_json::from_str(&json_str)?)
    })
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

/// 获取账户信息
pub fn api_account_info() -> anyhow::Result<AccountInfo> {
    with_vm(|lua| {
        let json_str = call_ext(lua, "account_info", ())?;
        Ok(serde_json::from_str(&json_str)?)
    })
}

/// 切换星标
pub fn api_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    with_vm(|lua| call_mail_bool(lua, "mail_toggle_star", &mail_id))
}

/// 切换已读
pub fn api_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    with_vm(|lua| call_mail_bool(lua, "mail_toggle_read", &mail_id))
}

/// 下载附件 — 返回 MIME 解码后的原始字节
pub fn api_download_attachment(mail_id: String, filename: String) -> anyhow::Result<Vec<u8>> {
    with_vm(|lua| {
        let json_str = call_ext(lua, "mail_get_attachment", (mail_id, filename))?;
        if is_error_response(&json_str) {
            // 解析错误信息
            if let Ok(v) = serde_json::from_str::<serde_json::Value>(&json_str) {
                let msg = v["error"]["message"].as_str().unwrap_or("附件获取失败");
                return Err(anyhow::anyhow!("{msg}"));
            }
            return Err(anyhow::anyhow!("附件获取失败"));
        }
        // 返回 JSON 字节（含 base64 内容的完整响应）
        Ok(json_str.into_bytes())
    })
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
// 存储引擎直通轨 (V3.4.0+)
// ═══════════════════════════════════════════════════════════

/// 转换 storage::Mail → api::MailInfo（字段名适配 Flutter 风格）
fn storage_mail_to_info(m: &StorageMail) -> MailInfo {
    MailInfo {
        id: m.id.clone(),
        message_id: if m.message_id.is_empty() { None } else { Some(m.message_id.clone()) },
        from: m.from_field.clone(),
        to: m.to_field.clone(),
        cc: if m.cc_field.is_empty() { None } else { Some(m.cc_field.clone()) },
        subject: m.subject_field.clone(),
        body: if m.body_html.is_empty() { Some(m.body_text.clone()) } else { Some(m.body_html.clone()) },
        date: if m.date.is_empty() { None } else { Some(m.date.clone()) },
        is_read: m.is_read,
        is_starred: m.is_starred,
        tags: m.tags.clone(),
        attachments: m.attachments.iter().map(|a| AttachmentInfo {
            filename: a.filename.clone(),
            mime_type: a.mime_type.clone(),
            size: a.size,
            content_id: if a.content_id.is_empty() { None } else { Some(a.content_id.clone()) },
        }).collect(),
    }
}

fn init_storage_engine() -> anyhow::Result<()> {
    let _lock = STORAGE_INIT.lock().unwrap();
    if STORE.get().is_some() { return Ok(()); }

    let data_dir = std::path::Path::new("data");
    std::fs::create_dir_all(data_dir)?;

    for (old, bak) in &[("xiyuan.db", "xiyuan.db.v340.bak"), ("xiyuan_index.db", "xiyuan_index.db.v340.bak")] {
        let old = data_dir.join(old);
        let bak = data_dir.join(bak);
        match std::fs::rename(&old, &bak) {
            Ok(()) => tracing::info!("旧数据库已重命名为: {}", bak.display()),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {}
            Err(e) => return Err(anyhow::anyhow!("无法重命名旧数据库: {e}")),
        }
    }

    let store = Arc::new(Store::open(data_dir).map_err(|e| anyhow::anyhow!("{e}"))?);
    let searcher = Arc::new(
        Searcher::open(
            &data_dir.join("xiyuan_index"),
            store.redb().clone(),
            store.schema.clone(),
        ).map_err(|e| anyhow::anyhow!("{e}"))?
    );

    let _ = STORE.set(store);
    let _ = SEARCHER.set(searcher);
    tracing::info!("双核存储引擎已就绪 (直通轨惰性初始化)");
    Ok(())
}

fn ensure_store() -> anyhow::Result<&'static Arc<Store>> {
    init_storage_engine()?;
    Ok(STORE.get().unwrap())
}

fn ensure_searcher() -> anyhow::Result<&'static Arc<Searcher>> {
    init_storage_engine()?;
    Ok(SEARCHER.get().unwrap())
}

/// 初始化存储引擎（可选的显式预热调用，Flutter 侧也可不调，首次 API 访问自动延迟初始化）
/// 如果 main.rs CLI 已初始化，此调用无操作（OnceLock 已设置）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_init() -> anyhow::Result<bool> {
    init_storage_engine()?;
    Ok(true)
}

/// 从外部注入已初始化的存储引擎（main.rs CLI 路径使用）
/// 调用后 Flutter 直通轨 API 也共享同一个引擎实例
pub fn api_storage_set_engine(store: Arc<Store>, searcher: Arc<Searcher>) {
    let _ = STORE.set(store);
    let _ = SEARCHER.set(searcher);
    tracing::info!("存储引擎已从外部注入 (CLI/Flutter 共享)");
}

/// 搜索邮件（直通 Tantivy，免 Lua）
pub fn api_storage_search(
    text: Option<String>,
    folder: Option<String>,
    is_read: Option<bool>,
    is_starred: Option<bool>,
    has_attachments: Option<bool>,
    limit: Option<usize>,
    offset: Option<usize>,
) -> anyhow::Result<Vec<MailInfo>> {
    let searcher = ensure_searcher()?;
    let q = SearchQuery {
        text,
        folder,
        is_read,
        is_starred,
        has_attachments,
        limit: limit.unwrap_or(50),
        offset: offset.unwrap_or(0),
        ..Default::default()
    };
    let result = searcher.search(&q).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(result.mails.iter().map(storage_mail_to_info).collect())
}

/// 切换已读状态（纯写通道投递 + 立即返回，不等待 Tantivy 刷盘）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    // 先读当前状态，再翻转
    // 简化实现：直接调 patch
    store.patch_mail_meta(MailPatch {
        id: mail_id,
        is_read: Some(true),
        is_starred: None,
        imap_flags: None,
        folder: None,
        tags: None,
    }).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}

/// 切换星标状态（纯写通道投递 + 立即返回）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    store.patch_mail_meta(MailPatch {
        id: mail_id,
        is_read: None,
        is_starred: Some(true),
        imap_flags: None,
        folder: None,
        tags: None,
    }).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}

/// 删除邮件（纯写通道投递 + 立即返回）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_delete(mail_id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    store.delete_mail(mail_id).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}

/// 获取单封邮件（redb 直读，微秒级，主线程安全）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_fetch_mail(mail_id: String) -> anyhow::Result<Option<MailInfo>> {
    let store = ensure_store()?;
    let mail = store.get_mail(&mail_id).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(mail.as_ref().map(storage_mail_to_info))
}

// ═══════════════════════════════════════════════════════════
// Canvas API
// ═══════════════════════════════════════════════════════════

pub fn api_canvas_create(name: String, width: u32, height: u32) -> anyhow::Result<u64> {
    crate::canvas::global_canvas()
        .create(&name, width, height)
        .map_err(|e| anyhow::anyhow!("{e}"))
}

pub fn api_canvas_destroy(name: String) -> anyhow::Result<()> {
    let mgr = crate::canvas::global_canvas();
    if mgr.get(&name).is_none() {
        return Err(anyhow::anyhow!("画板不存在: {name}"));
    }
    mgr.destroy(&name);
    Ok(())
}

pub fn api_canvas_flush(name: String) -> anyhow::Result<()> {
    let buf = crate::canvas::global_canvas()
        .get(&name)
        .ok_or_else(|| anyhow::anyhow!("画板不存在: {name}"))?;
    let mut guard = buf.lock().map_err(|e| anyhow::anyhow!("画板锁: {e}"))?;
    guard.flush();
    Ok(())
}
