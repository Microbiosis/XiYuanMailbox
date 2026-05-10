// watchdog.rs — Lua VM 心跳监控
//
// 独立 tokio 任务定时检测 Lua 宿主是否存活。
// 超时后发出重启信号，由 main.rs 的崩溃恢复循环接管。
//
// 架构：
//   main.rs                    watchdog task
//     │                            │
//     │── watchdog.start() ──────► │ 启动定时器
//     │                            │
//     │── watchdog.heartbeat() ──► │ 更新最后心跳时间
//     │   (Lua 每帧调用)            │
//     │                            │
//     │                    [定时检查循环]
//     │                         │
//     │                    超时? ──► restart_signal = true
//     │◄───────────────────────────│
//     │                            │
//     │ 检查 restart_needed()      │
//     │ 是 → 回收 VM，重建启动      │

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

/// Lua VM 看门狗
pub struct Watchdog {
    /// 最后一次心跳时间
    last_heartbeat: Arc<Mutex<Instant>>,
    /// 超时阈值
    timeout: Duration,
    /// 重启信号（主循环读取）
    restart_signal: Arc<AtomicBool>,
    /// 看门狗是否在运行
    running: Arc<AtomicBool>,
    /// 超时次数（用于诊断）
    timeout_count: Arc<std::sync::atomic::AtomicU32>,
}

impl Watchdog {
    /// 创建看门狗
    /// `timeout` — 无心跳超过此时间则触发重启信号
    pub fn new(timeout: Duration) -> Self {
        Self {
            last_heartbeat: Arc::new(Mutex::new(Instant::now())),
            timeout,
            restart_signal: Arc::new(AtomicBool::new(false)),
            running: Arc::new(AtomicBool::new(false)),
            timeout_count: Arc::new(std::sync::atomic::AtomicU32::new(0)),
        }
    }

    /// 记录一次心跳（Lua 宿主每帧或每次命令执行时调用）
    /// Panic 后 Mutex 可能被毒化；使用 recover_with 自动解毒
    pub fn heartbeat(&self) {
        match self.last_heartbeat.lock() {
            Ok(mut last) => *last = Instant::now(),
            Err(poisoned) => {
                // Mutex 被毒化 — 自动恢复（爆雷点⑤缓解）
                tracing::warn!("Watchdog: Mutex 已毒化，自动恢复");
                let mut last = poisoned.into_inner();
                *last = Instant::now();
            }
        }
        // 收到心跳就清除重启信号
        self.restart_signal.store(false, Ordering::SeqCst);
    }

    /// 检查是否需要重启
    pub fn restart_needed(&self) -> bool {
        self.restart_signal.load(Ordering::SeqCst)
    }

    /// 手动触发重启
    pub fn trigger_restart(&self) {
        self.restart_signal.store(true, Ordering::SeqCst);
    }

    /// 获取超时次数
    pub fn timeout_count(&self) -> u32 {
        self.timeout_count.load(Ordering::SeqCst)
    }

    /// 上次心跳距今的时长
    pub fn time_since_last_heartbeat(&self) -> Duration {
        let last = *self.last_heartbeat.lock().unwrap();
        Instant::now().duration_since(last)
    }

    /// 启动后台监控任务（std::thread 版本，无需 tokio 运行时）
    /// 返回 JoinHandle，drop 时不中止线程（线程自行检测 running 标志退出）
    pub fn start_monitoring(self: &Arc<Self>) -> std::thread::JoinHandle<()> {
        self.running.store(true, Ordering::SeqCst);

        let running = Arc::clone(&self.running);
        let last_heartbeat = Arc::clone(&self.last_heartbeat);
        let restart_signal = Arc::clone(&self.restart_signal);
        let timeout_count = Arc::clone(&self.timeout_count);
        let timeout = self.timeout;

        std::thread::spawn(move || {
            while running.load(Ordering::SeqCst) {
                std::thread::sleep(Duration::from_millis(500));

                if !running.load(Ordering::SeqCst) {
                    break;
                }

                // 检查心跳超时（Mutex 毒化时自动恢复）
                let elapsed = {
                    let last = match last_heartbeat.lock() {
                        Ok(guard) => *guard,
                        Err(poisoned) => {
                            let mut inner = poisoned.into_inner();
                            *inner = Instant::now(); // 重置为当前时间，避免误判超时
                            *inner
                        }
                    };
                    Instant::now().duration_since(last)
                };

                if elapsed > timeout {
                    let was_set = restart_signal.swap(true, Ordering::SeqCst);
                    if !was_set {
                        timeout_count.fetch_add(1, Ordering::SeqCst);
                        tracing::warn!(
                            "Watchdog: Lua 心跳超时 {:.1}s > {:.1}s，发出重启信号 (#{})",
                            elapsed.as_secs_f64(),
                            timeout.as_secs_f64(),
                            timeout_count.load(Ordering::SeqCst)
                        );
                    }
                }
            }
            tracing::debug!("Watchdog: 监控任务已停止");
        })
    }

    /// 停止监控
    pub fn stop(&self) {
        self.running.store(false, Ordering::SeqCst);
    }
}

impl Drop for Watchdog {
    fn drop(&mut self) {
        self.running.store(false, Ordering::SeqCst);
    }
}

/// 默认看门狗：60 秒超时（足够长耗时 Rust 原生函数完成）
impl Default for Watchdog {
    fn default() -> Self {
        Self::new(Duration::from_secs(60))
    }
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;
    use std::thread;

    #[test]
    fn test_heartbeat_resets_signal() {
        let wd = Watchdog::new(Duration::from_millis(100));
        wd.trigger_restart();
        assert!(wd.restart_needed());

        wd.heartbeat();
        assert!(!wd.restart_needed());
    }

    #[test]
    fn test_timeout_detection() {
        let wd = Arc::new(Watchdog::new(Duration::from_millis(200)));

        // 初始心跳
        wd.heartbeat();

        // 启动监控
        let _handle = wd.start_monitoring();

        // 等待超时（监控线程每 500ms 检查一次，需等完整周期）
        thread::sleep(Duration::from_millis(1200));

        assert!(wd.restart_needed());
        assert!(wd.timeout_count() >= 1);

        wd.stop();
    }

    #[test]
    fn test_heartbeat_prevents_timeout() {
        let wd = Arc::new(Watchdog::new(Duration::from_millis(200)));
        wd.heartbeat();

        let _handle = wd.start_monitoring();

        // 持续心跳，防止超时
        for _ in 0..6 {
            thread::sleep(Duration::from_millis(100));
            wd.heartbeat();
        }

        assert!(!wd.restart_needed());
        assert_eq!(wd.timeout_count(), 0);

        wd.stop();
    }

    #[test]
    fn test_manual_trigger() {
        let wd = Watchdog::new(Duration::from_secs(60));
        assert!(!wd.restart_needed());

        wd.trigger_restart();
        assert!(wd.restart_needed());
    }
}
