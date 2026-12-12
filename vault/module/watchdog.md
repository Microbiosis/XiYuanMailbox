# watchdog

> 最后核对：2026-12-12（依据：`rust/src/watchdog.rs`、`rust/src/main.rs`）

> 插件运行时心跳监控（原 Lua VM 监控已迁移至 WASM）

## 文件

`rust/src/watchdog.rs` (223 行)

## 核心结构

```rust
pub struct Watchdog {
    last_heartbeat: Arc<Mutex<Instant>>,
    timeout: Duration,
    restart_signal: Arc<AtomicBool>,
    running: Arc<AtomicBool>,
    timeout_count: Arc<AtomicU32>,
}
```

## 工作流程

```
main.rs                    watchdog task
  │                            │
  │── watchdog.start() ──────► │ 启动定时器 (500ms 间隔)
  │                            │
  │── watchdog.heartbeat() ──► │ 更新最后心跳时间
  │   (主循环 / panic 清理路径)  │
  │                            │
  │                    [定时检查循环]
  │                         │
  │                    超时? ──► restart_signal = true
  │◄───────────────────────────│
  │                            │
  │ 检查 restart_needed()      │
  │ 是 → 崩溃恢复循环接管        │
```

> 需复核：原笔记写「回收 VM，重建启动」；当前 `rust/src/main.rs` 的崩溃恢复循环是 `catch_unwind` + 指数退避（`BACKOFF_BASE_SECS = 1`，最多 `MAX_RESTARTS = 3` 次）。

## API

| 方法 | 功能 |
|------|------|
| new(timeout) | 创建看门狗（默认 60s） |
| heartbeat() | 记录心跳（清除重启信号） |
| restart_needed() | 检查是否需要重启 |
| trigger_restart() | 手动触发重启 |
| timeout_count() | 超时次数（诊断） |
| time_since_last_heartbeat() | 上次心跳距今时长 |
| start_monitoring() | 启动后台监控线程 |
| stop() | 停止监控 |

## 容错

- Mutex 毒化自动恢复（爆雷点⑤缓解）
- 收到心跳即清除重启信号
- Drop 时自动停止监控

## 全局状态

无全局单例（由 main.rs 持有 Arc<Watchdog>）

## 关联

- [[event_bus]] — HealthPing 事件
- [[wasm]] — 与插件运行时相关；实际心跳来源是 `rust/src/main.rs`（主循环与 panic 清理路径，原 lua_host 已废弃）
