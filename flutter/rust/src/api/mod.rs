// api/mod.rs — flutter_rust_bridge API 文件
//
// frb_codegen 扫描此文件生成 Dart 绑定。
// 类型和函数定义在此处，内部委托给 xiyuan-core 根 crate。

use crate::frb_generated::StreamSink;

// ═══════════════════════════════════════════════════════════
// 数据模型（frb 自动生成对应的 Dart 类）
// ═══════════════════════════════════════════════════════════

/// 插件审查结果
#[derive(Clone, Debug)]
pub struct PluginInspectResult {
    pub name: String,
    pub id: String,
    pub version: Option<String>,
    pub permissions: Vec<String>,
    pub risk_level: u8,
    pub passed: bool,
    pub error: Option<String>,
}

impl From<xiyuan_core::api::PluginInspectResult> for PluginInspectResult {
    fn from(r: xiyuan_core::api::PluginInspectResult) -> Self {
        PluginInspectResult {
            name: r.name,
            id: r.id,
            version: r.version,
            permissions: r.permissions,
            risk_level: r.risk_level,
            passed: r.passed,
            error: r.error,
        }
    }
}

#[derive(Clone, Debug)]
pub struct MailInfo {
    pub id: String,
    pub message_id: Option<String>,
    pub from: String,
    pub to: String,
    pub cc: Option<String>,
    pub subject: String,
    pub body: Option<String>,
    pub date: Option<String>,
    pub is_read: bool,
    pub is_starred: bool,
    pub tags: Vec<String>,
    pub attachments: Vec<AttachmentInfo>,
}

#[derive(Clone, Debug)]
pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content_id: Option<String>,
}

#[derive(Clone, Debug)]
pub struct AccountInfo {
    pub name: String,
    pub email: String,
    pub provider: String,
    pub connected: bool,
}

#[derive(Clone, Debug)]
pub struct SearchResult {
    pub mails: Vec<MailInfo>,
    pub total: u64,
}

#[derive(Clone, Debug)]
pub struct SendResult {
    pub success: bool,
    pub message: Option<String>,
}

// ═══════════════════════════════════════════════════════════
// 类型转换：根 crate 类型 → 桥接层类型
// ═══════════════════════════════════════════════════════════

impl From<xiyuan_core::api::MailInfo> for MailInfo {
    fn from(m: xiyuan_core::api::MailInfo) -> Self {
        MailInfo {
            id: m.id,
            message_id: m.message_id,
            from: m.from,
            to: m.to,
            cc: m.cc,
            subject: m.subject,
            body: m.body,
            date: m.date,
            is_read: m.is_read,
            is_starred: m.is_starred,
            tags: m.tags,
            attachments: m.attachments.into_iter().map(|a| a.into()).collect(),
        }
    }
}

impl From<xiyuan_core::api::AttachmentInfo> for AttachmentInfo {
    fn from(a: xiyuan_core::api::AttachmentInfo) -> Self {
        AttachmentInfo {
            filename: a.filename,
            mime_type: a.mime_type,
            size: a.size,
            content_id: a.content_id,
        }
    }
}

impl From<xiyuan_core::api::AccountInfo> for AccountInfo {
    fn from(a: xiyuan_core::api::AccountInfo) -> Self {
        AccountInfo {
            name: a.name,
            email: a.email,
            provider: a.provider,
            connected: a.connected,
        }
    }
}

impl From<xiyuan_core::api::SearchResult> for SearchResult {
    fn from(r: xiyuan_core::api::SearchResult) -> Self {
        SearchResult {
            mails: r.mails.into_iter().map(|m| m.into()).collect(),
            total: r.total,
        }
    }
}

impl From<xiyuan_core::api::SendResult> for SendResult {
    fn from(r: xiyuan_core::api::SendResult) -> Self {
        SendResult {
            success: r.success,
            message: r.message,
        }
    }
}

// ═══════════════════════════════════════════════════════════
// API 函数（frb 将这些函数暴露给 Dart）
// ═══════════════════════════════════════════════════════════

/// 初始化后端（使用默认路径）
pub fn api_init() -> anyhow::Result<String> {
    xiyuan_core::api::api_init()
}

/// 初始化后端并设置数据根路径
/// Flutter 端通过 path_provider 获取沙箱路径后调用此函数
pub fn api_init_with_root(root_path: String) -> anyhow::Result<String> {
    xiyuan_core::api::api_init_with_root(root_path)
}

/// 获取当前数据根路径
pub fn api_data_root() -> anyhow::Result<String> {
    xiyuan_core::api::api_data_root()
}

/// 获取收件箱
pub fn api_fetch_inbox(folder: String, limit: u32, offset: u32) -> anyhow::Result<Vec<MailInfo>> {
    let mails: Vec<xiyuan_core::api::MailInfo> = xiyuan_core::api::api_fetch_inbox(folder, limit, offset)?;
    Ok(mails.into_iter().map(|m| m.into()).collect())
}

/// 获取单封邮件
pub fn api_fetch_mail(mail_id: String) -> anyhow::Result<MailInfo> {
    let mail: xiyuan_core::api::MailInfo = xiyuan_core::api::api_fetch_mail(mail_id)?;
    Ok(mail.into())
}

/// 发送邮件
pub fn api_send_mail(to: String, subject: String, body: String, cc: Option<String>) -> anyhow::Result<SendResult> {
    let result: xiyuan_core::api::SendResult = xiyuan_core::api::api_send_mail(to, subject, body, cc)?;
    Ok(result.into())
}

/// 删除邮件
pub fn api_delete_mail(mail_id: String) -> anyhow::Result<bool> {
    xiyuan_core::api::api_delete_mail(mail_id)
}

/// 搜索邮件
pub fn api_search_mails(query: String) -> anyhow::Result<SearchResult> {
    let result: xiyuan_core::api::SearchResult = xiyuan_core::api::api_search_mails(query)?;
    Ok(result.into())
}

/// 获取账户信息
pub fn api_account_info() -> anyhow::Result<AccountInfo> {
    let info: xiyuan_core::api::AccountInfo = xiyuan_core::api::api_account_info()?;
    Ok(info.into())
}

/// 切换星标状态
pub fn api_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    xiyuan_core::api::api_toggle_star(mail_id)
}

/// 切换已读状态
pub fn api_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    xiyuan_core::api::api_toggle_read(mail_id)
}

/// 健康检查
pub fn api_health_check() -> anyhow::Result<String> {
    xiyuan_core::api::api_health_check()
}

/// 拉取所有挂起事件（Flutter 轮询调用）
pub fn api_event_poll() -> anyhow::Result<Vec<String>> {
    let events = xiyuan_core::api::api_event_poll()?;
    Ok(events.into_iter().map(|v| v.to_string()).collect())
}

/// 从 Flutter 侧发布事件
pub fn api_event_publish(event_type: String, payload_json: String) -> anyhow::Result<bool> {
    xiyuan_core::api::api_event_publish(event_type, payload_json)
}

/// 创建像素画板 — 返回 texture_id 供 Flutter Texture widget 使用
///
/// 画板创建后，Lua 侧可通过 painter.* API 绘图：
///   painter.fill_rect(name, x, y, w, h, r, g, b)
///   painter.flush(name)
///
/// Flutter 侧通过 PixelCanvas(textureId: id) 零拷贝渲染。
pub fn api_canvas_create(name: String, width: u32, height: u32) -> u64 {
    xiyuan_core::canvas::global_canvas().create(&name, width, height)
}

/// 销毁像素画板
pub fn api_canvas_destroy(name: String) {
    xiyuan_core::canvas::global_canvas().destroy(&name);
}

/// 刷新指定画板（交换前后缓冲）
pub fn api_canvas_flush(name: String) {
    if let Some(buf) = xiyuan_core::canvas::global_canvas().get(&name) {
        if let Ok(mut board) = buf.lock() {
            board.flush();
        }
    }
}

/// 审查插件源码（安全管道第 1-2-3 步）
pub fn api_plugin_inspect(source_code: String) -> PluginInspectResult {
    xiyuan_core::api::api_plugin_inspect(source_code).into()
}

/// 安装已审查通过的插件（安全管道第 4 步）
pub fn api_plugin_install(source_code: String) -> anyhow::Result<bool> {
    xiyuan_core::api::api_plugin_install(source_code)
}

/// 实时事件流 — Rust EventBus → frb Stream → Dart Stream
///
/// Flutter 侧通过 `await apiEventStream()` 获取 `Stream<String>`，
/// 每个事件以 JSON 字符串推送，无需轮询。
///
/// 使用方式 (Dart):
///   final stream = await apiEventStream();
///   stream.listen((json) {
///     final event = jsonDecode(json);
///     if (event['type'] == 'MailReceived') refreshInbox();
///   });
pub fn api_event_stream(
    sink: StreamSink<String>,
) -> anyhow::Result<()> {
    use xiyuan_core::event_bus;

    // 确保 EventBus 已初始化（frb 路径可能先于 main.rs 调用）
    if event_bus::subscriber_count() == 0 {
        // 当前无订阅者，说明可能未初始化。调用 init 是幂等的。
        event_bus::init();
    }

    let mut rx = event_bus::subscribe();

    std::thread::Builder::new()
        .name("event-stream".into())
        .spawn(move || {
            loop {
                match rx.blocking_recv() {
                    Ok(event) => {
                        let json = match serde_json::to_string(&event) {
                            Ok(j) => j,
                            Err(_) => continue,
                        };
                        if sink.add(json).is_err() {
                            // Dart 侧取消了订阅（StreamSink 已关闭）
                            break;
                        }
                    }
                    Err(_) => {
                        // broadcast channel 关闭或滞后过多 — 退出线程
                        break;
                    }
                }
            }
        })?;

    Ok(())
}
