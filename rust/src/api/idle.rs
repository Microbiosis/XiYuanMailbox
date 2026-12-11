// api/idle.rs — IMAP IDLE 推送控制

use std::sync::Mutex;

/// IDLE 监视器全局句柄（每账户一个，启动/停止由 API 控制）
static IDLE_WATCHER: Mutex<Option<crate::protocol::imap::idle::IdleWatcher>> = Mutex::new(None);

/// 启动 IMAP IDLE 推送监听
///
/// 从配置读取 IMAP 连接信息，启动后台 IDLE 线程。
/// 新邮件到达时通过 EventBus 发布 MailReceived 事件。
pub fn api_idle_start(folder: Option<String>) -> anyhow::Result<bool> {
    let mut watcher = crate::lock_or_recover(&IDLE_WATCHER, "IDLE_WATCHER");

    // 先停止已有监视器
    if let Some(w) = watcher.as_mut() {
        w.stop();
    }

    let imap_host = crate::config::config_get_string("accounts.imap_host")
        .or_else(|| crate::config::config_get_string("server.imap.host"))
        .unwrap_or_default();
    let imap_port = crate::config::config_get_int("accounts.imap_port")
        .or_else(|| crate::config::config_get_int("server.imap.port"))
        .unwrap_or(993) as u16;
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
    let folder = folder.unwrap_or_else(|| "INBOX".to_string());

    if imap_host.is_empty() || username.is_empty() {
        return Err(anyhow::anyhow!("IMAP 未配置，无法启动 IDLE"));
    }

    let w = crate::protocol::imap::idle::IdleWatcher::start(
        imap_host, imap_port, username, password, folder,
    );
    *watcher = Some(w);
    Ok(true)
}

/// 停止 IMAP IDLE 推送监听
pub fn api_idle_stop() -> anyhow::Result<bool> {
    let mut watcher = crate::lock_or_recover(&IDLE_WATCHER, "IDLE_WATCHER");
    if let Some(w) = watcher.as_mut() {
        w.stop();
    }
    *watcher = None;
    Ok(true)
}

/// 查询 IDLE 是否正在运行
pub fn api_idle_is_running() -> anyhow::Result<bool> {
    let watcher = crate::lock_or_recover(&IDLE_WATCHER, "IDLE_WATCHER");
    Ok(watcher.as_ref().is_some_and(|w| w.is_running()))
}
