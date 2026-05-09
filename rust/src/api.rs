// api.rs — Flutter ↔ Rust 类型安全桥接 (flutter_rust_bridge)
//
// 编译期 frb_codegen 从此文件生成 Dart 类。
// Flutter 侧调用 Rust 函数如同调用本地 Dart 方法，强类型编译期校验。

use crate::lua_host::LuaHost;
use serde::{Deserialize, Serialize};

// frb codegen 需要 serde_json::Value 在 api 模块作用域内
#[doc(hidden)]
pub use serde_json::Value;

// ═══════════════════════════════════════════════════════════
// 数据模型（frb 自动生成对应的 Dart 类）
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

#[derive(Clone, Debug, Serialize, Deserialize)]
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
// API 函数（frb 将这些函数暴露给 Dart）
// ═══════════════════════════════════════════════════════════
//
// 每个函数在 Lua 沙箱线程中执行，Lua 不知道 Flutter 存在。

/// 初始化后端（使用默认路径）
pub fn api_init() -> anyhow::Result<String> {
    api_init_with_root(".".to_string())
}

/// 初始化后端并设置数据根路径（Android 沙箱 / PC 用户目录）
///
/// Flutter 端通过 path_provider 获取路径后调用此函数。
/// 所有数据（SQLite、日志、缓存）将存储在此路径下。
pub fn api_init_with_root(root_path: String) -> anyhow::Result<String> {
    let host = LuaHost::global();
    // 将根路径注入 Lua 全局，供 XiYuanPaths 等服务使用
    host.exec(&format!("_XIYUAN_DATA_ROOT = '{}'", root_path))?;
    host.exec("return 'Coral 3.4.0'")
}

/// 获取当前数据根路径
pub fn api_data_root() -> anyhow::Result<String> {
    let host = LuaHost::global();
    host.exec("return _XIYUAN_DATA_ROOT or '.'")
}

/// 获取收件箱
pub fn api_fetch_inbox(folder: String, limit: u32, offset: u32) -> anyhow::Result<Vec<MailInfo>> {
    let host = LuaHost::global();
    let json: String = host.exec(&format!(
        "return ext.mail_list('{}', {}, {})", folder, limit, offset
    ))?;
    // ext_mail.lua 可能返回错误对象 `{"error":{...}}`，此时返回空数组
    if json.contains("\"error\"") {
        return Ok(Vec::new());
    }
    let mails: Vec<MailInfo> = serde_json::from_str(&json)?;
    Ok(mails)
}

/// 获取单封邮件
pub fn api_fetch_mail(mail_id: String) -> anyhow::Result<MailInfo> {
    let host = LuaHost::global();
    let json: String = host.exec(&format!("return ext.mail_get('{}')", mail_id))?;
    if json.contains("\"error\"") {
        return Err(anyhow::anyhow!("邮件不存在或账户未配置"));
    }
    let mail: MailInfo = serde_json::from_str(&json)?;
    Ok(mail)
}

/// 发送邮件
pub fn api_send_mail(to: String, subject: String, body: String, cc: Option<String>) -> anyhow::Result<SendResult> {
    let host = LuaHost::global();
    let cc_json = cc.map(|c| format!("\"{}\"", c)).unwrap_or_else(|| "nil".to_string());
    let json: String = host.exec(&format!(
        "return ext.mail_send({{ to = '{}', subject = '{}', body = '{}', cc = {} }})",
        to, subject, body, cc_json
    ))?;
    if json.contains("\"error\"") {
        return Ok(SendResult { success: false, message: Some("账户未配置，发送失败".into()) });
    }
    let result: SendResult = serde_json::from_str(&json)?;
    Ok(result)
}

/// 删除邮件
pub fn api_delete_mail(mail_id: String) -> anyhow::Result<bool> {
    let host = LuaHost::global();
    let result: String = host.exec(&format!("return tostring(ext.mail_delete('{}'))", mail_id))?;
    Ok(result == "true")
}

/// 搜索邮件
pub fn api_search_mails(query: String) -> anyhow::Result<SearchResult> {
    let host = LuaHost::global();
    let json: String = host.exec(&format!("return ext.mail_search('{}')", query))?;
    if json.contains("\"error\"") {
        return Ok(SearchResult { mails: Vec::new(), total: 0 });
    }
    let result: SearchResult = serde_json::from_str(&json)?;
    Ok(result)
}

/// 获取账户信息
pub fn api_account_info() -> anyhow::Result<AccountInfo> {
    let host = LuaHost::global();
    let json: String = host.exec("return ext.account_info()")?;
    let info: AccountInfo = serde_json::from_str(&json)?;
    Ok(info)
}

/// 切换星标状态
pub fn api_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    let host = LuaHost::global();
    let result: String = host.exec(&format!("return tostring(ext.mail_toggle_star('{}'))", mail_id))?;
    Ok(result == "true")
}

/// 切换已读状态
pub fn api_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    let host = LuaHost::global();
    let result: String = host.exec(&format!("return tostring(ext.mail_toggle_read('{}'))", mail_id))?;
    Ok(result == "true")
}

/// 健康检查
pub fn api_health_check() -> anyhow::Result<String> {
    let host = LuaHost::global();
    host.exec("return 'ok'")
}

/// 插件审查结果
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

/// 审查插件源码（安全管道第 1-2-3 步）— 只解析不执行
///
/// Flutter 端应先调用此函数获取插件信息和权限列表，
/// 展示权限弹窗给用户确认，确认后再调用 api_plugin_install。
pub fn api_plugin_inspect(source_code: String) -> PluginInspectResult {
    match crate::plugin_loader::inspect_plugin_source(&source_code) {
        Ok(info) => PluginInspectResult {
            name: info.name,
            id: info.id.unwrap_or_default(),
            version: info.version,
            permissions: info.permissions,
            risk_level: info.risk,
            passed: true,
            error: None,
        },
        Err(e) => PluginInspectResult {
            name: String::new(),
            id: String::new(),
            version: None,
            permissions: vec![],
            risk_level: 10,
            passed: false,
            error: Some(e),
        },
    }
}

/// 安装已审查通过的插件（安全管道第 4 步）
///
/// 调用前必须确保 api_plugin_inspect 返回 passed=true，
/// 且用户在 Flutter UI 中已确认授权。
pub fn api_plugin_install(source_code: String) -> anyhow::Result<bool> {
    let host = LuaHost::global();
    let lua = host.lua();
    crate::plugin_loader::install_plugin_source(lua, &source_code)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}

// ═══════════════════════════════════════════════════════════
// 事件总线 API（Flutter 拉取模式 → 后续改为 frb Stream）
// ═══════════════════════════════════════════════════════════

/// 拉取所有挂起事件（Flutter 轮询调用）
///
/// 当检测到 Lagged（消息丢失超过 256 条缓冲区上限）时，
/// 在返回结果中前置一个 FullResync 事件，通知 Flutter 侧执行全量刷新。
pub fn api_event_poll() -> anyhow::Result<Vec<serde_json::Value>> {
    let mut rx = crate::event_bus::subscribe();
    let mut events = Vec::new();
    let mut lagged_count: u64 = 0;

    loop {
        match rx.try_recv() {
            Ok(event) => {
                events.push(serde_json::to_value(&event)?);
            }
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

/// 从 Flutter 侧发布事件（例如：用户操作触发）
pub fn api_event_publish(event_type: String, payload_json: String) -> anyhow::Result<bool> {
    let full_json = format!(r#"{{"type":"{}","data":{}}}"#, event_type, payload_json);
    let event: crate::event_bus::Event = serde_json::from_str(&full_json)?;
    crate::event_bus::publish(event);
    Ok(true)
}

// ═══════════════════════════════════════════════════════════
// Canvas API（Lua 绘图 → Rust 双缓冲 → Flutter Texture）
// ═══════════════════════════════════════════════════════════

/// 创建像素画板 — 返回 texture_id 供 Flutter Texture widget 使用
pub fn api_canvas_create(name: String, width: u32, height: u32) -> u64 {
    crate::canvas::global_canvas().create(&name, width, height)
}

/// 销毁像素画板
pub fn api_canvas_destroy(name: String) {
    crate::canvas::global_canvas().destroy(&name);
}

/// 刷新指定画板（交换前后缓冲）
pub fn api_canvas_flush(name: String) {
    if let Some(buf) = crate::canvas::global_canvas().get(&name) {
        if let Ok(mut guard) = buf.lock() {
            guard.flush();
        }
    }
}
