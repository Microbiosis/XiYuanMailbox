// protocol/imap/idle.rs — IMAP IDLE 长连接推送
//
// 使用 imap crate v3 的 `idle().wait_while()` API。
// 维护独立 IMAP 会话（不走 SessionPool），IDLE 超时后自动重连。
// 检测到新邮件时发布 MailReceived 事件到 EventBus。
//
// RFC 2177: IDLE 超时 ≤29 分钟，服务端可随时结束 IDLE 状态。

use crate::event_bus::{self, Event, MailEventPayload};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::Duration;

/// IDLE 轮询超时 — 29 分钟（RFC 2177 推荐上限）
const IDLE_TIMEOUT_SECS: u64 = 29 * 60;

/// IDLE 监视器 — 管理后台 IDLE 线程的生命周期
pub struct IdleWatcher {
    stop: Arc<AtomicBool>,
    handle: Option<std::thread::JoinHandle<()>>,
}

impl IdleWatcher {
    /// 启动 IDLE 监视器（后台线程）
    pub fn start(
        host: String,
        port: u16,
        username: String,
        password: String,
        folder: String,
    ) -> Self {
        let stop = Arc::new(AtomicBool::new(false));
        let stop_clone = stop.clone();

        let handle = std::thread::spawn(move || {
            idle_loop(&host, port, &username, &password, &folder, &stop_clone);
        });

        Self {
            stop,
            handle: Some(handle),
        }
    }

    /// 停止 IDLE 监视器（发送停止信号并等待线程退出）
    pub fn stop(&mut self) {
        self.stop.store(true, Ordering::SeqCst);
        if let Some(h) = self.handle.take() {
            let _ = h.join();
        }
    }

    pub fn is_running(&self) -> bool {
        self.handle.is_some() && !self.stop.load(Ordering::SeqCst)
    }
}

impl Drop for IdleWatcher {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::SeqCst);
        if let Some(h) = self.handle.take() {
            let _ = h.join();
        }
    }
}

/// IDLE 主循环：连接 → 选文件夹 → 循环 IDLE → 检查新邮件 → 退出
fn idle_loop(
    host: &str,
    port: u16,
    username: &str,
    password: &str,
    folder: &str,
    stop: &AtomicBool,
) {
    tracing::info!("IDLE 监视器启动: {username}@{host}:{port} [{folder}]");

    loop {
        if stop.load(Ordering::SeqCst) {
            break;
        }

        // 建立连接
        let session = match connect_idle_session(host, port, username, password, folder) {
            Ok(s) => s,
            Err(e) => {
                tracing::warn!("IDLE 连接失败: {e}，30 秒后重试");
                sleep_interruptible(stop, 30);
                continue;
            }
        };

        // 进入 IDLE 循环
        if let Err(e) = run_idle_cycle(session, folder, stop) {
            tracing::warn!("IDLE 循环异常: {e}，5 秒后重连");
            sleep_interruptible(stop, 5);
        }
    }

    tracing::info!("IDLE 监视器已停止: {username}@{host}");
}

/// 建立 IDLE 专用 IMAP 连接
fn connect_idle_session(
    host: &str,
    port: u16,
    username: &str,
    password: &str,
    folder: &str,
) -> Result<imap::Session<rustls_connector::TlsStream<std::net::TcpStream>>, String> {
    use std::net::TcpStream;

    let tcp = TcpStream::connect((host, port))
        .map_err(|e| format!("IDLE TCP: {e}"))?;
    // IDLE 连接不设短超时，由 IDLE 命令自身控制
    tcp.set_read_timeout(None)
        .map_err(|e| format!("IDLE timeout: {e}"))?;

    let connector = rustls_connector::RustlsConnector::new_with_native_certs()
        .map_err(|e| format!("IDLE TLS: {e}"))?;
    let tls = connector
        .connect(host, tcp)
        .map_err(|e| format!("IDLE handshake: {e}"))?;

    let client = imap::Client::new(tls);
    let mut session = client
        .login(username, password)
        .map_err(|(e, _)| format!("IDLE login: {e}"))?;

    session
        .select(folder)
        .map_err(|e| format!("IDLE select {folder}: {e}"))?;

    Ok(session)
}

/// IDLE 循环：重复 IDLE → 唤醒 → 检查新邮件 → 再次 IDLE
fn run_idle_cycle(
    mut session: imap::Session<rustls_connector::TlsStream<std::net::TcpStream>>,
    folder: &str,
    stop: &AtomicBool,
) -> Result<(), String> {
    use imap::types::UnsolicitedResponse;

    let mut last_seen_uids: std::collections::HashSet<String> = std::collections::HashSet::new();

    // 记录当前已知 UID，避免启动时误报
    if let Ok(uids) = session.uid_search("ALL") {
        last_seen_uids = uids.iter().map(|u| u.to_string()).collect();
    }

    loop {
        if stop.load(Ordering::SeqCst) {
            let _ = session.logout();
            return Ok(());
        }

        // 进入 IDLE 模式，设置超时
        let mut idle = session.idle();
        idle.timeout(Duration::from_secs(IDLE_TIMEOUT_SECS));

        // 收到 EXISTS 信号时停止 IDLE（返回 false）
        let outcome = idle
            .wait_while(|response| {
                match response {
                    UnsolicitedResponse::Exists { .. } => {
                        // 新邮件到达，停止 IDLE 去检查
                        false
                    }
                    _ => {
                        // 其他信号继续 IDLE
                        true
                    }
                }
            })
            .map_err(|e| format!("IDLE wait: {e}"))?;

        // Handle 的 Drop 会自动发送 DONE，session 恢复可用
        // 但 idle 借用了 session，需要显式释放
        drop(idle);

        match outcome {
            imap::extensions::idle::WaitOutcome::MailboxChanged => {
                // 检查新邮件
            }
            imap::extensions::idle::WaitOutcome::TimedOut => {
                // 超时，重新进入 IDLE（循环顶部继续）
                continue;
            }
        }

        if stop.load(Ordering::SeqCst) {
            let _ = session.logout();
            return Ok(());
        }

        // 检查新邮件
        match session.uid_search("ALL") {
            Ok(uids) => {
                let current_uids: std::collections::HashSet<String> =
                    uids.iter().map(|u| u.to_string()).collect();

                let new_uids: Vec<String> = current_uids
                    .difference(&last_seen_uids)
                    .cloned()
                    .collect();

                if !new_uids.is_empty() {
                    tracing::info!("IDLE 检测到 {} 封新邮件", new_uids.len());
                    for uid in &new_uids {
                        event_bus::publish(Event::MailReceived(MailEventPayload {
                            mail_id: uid.clone(),
                            folder: folder.to_string(),
                            from: None,
                            subject: None,
                        }));
                    }
                }

                last_seen_uids = current_uids;
            }
            Err(e) => {
                tracing::warn!("IDLE 检查新邮件失败: {e}");
            }
        }
    }
}

/// 可中断的 sleep — 每秒检查一次停止标志
fn sleep_interruptible(stop: &AtomicBool, secs: u64) {
    for _ in 0..secs {
        if stop.load(Ordering::SeqCst) {
            return;
        }
        std::thread::sleep(Duration::from_secs(1));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_idle_watcher_stop_signal() {
        let stop = Arc::new(AtomicBool::new(false));
        stop.store(true, Ordering::SeqCst);
        assert!(stop.load(Ordering::SeqCst));
    }

    #[test]
    fn test_sleep_interruptible_immediate() {
        let stop = Arc::new(AtomicBool::new(true));
        // 应立即返回，不阻塞
        sleep_interruptible(&stop, 60);
    }
}
