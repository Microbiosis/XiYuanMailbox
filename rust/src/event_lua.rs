// event_lua.rs — EventBus ↔ Lua 双向桥接
//
// 注册 ext.bindings.event 模块到 Lua VM，提供：
//   event.on(type, callback)      — 订阅事件
//   event.emit(type, json_data)   — 从 Lua 发布事件到总线
//   event.drain()                 — 拉取挂起事件并触发回调，返回处理数量
//   event.pending_count()         — 查看待处理事件数
//
// 设计原则（避免跨线程直接访问 Lua VM）：
//   后台线程: broadcast::Receiver → Mutex<VecDeque<Event>>    （只写事件队列）
//   Lua 调用: drain() → 锁队列取出事件 → 在当前线程调回调      （只读+回调）
//
// 回调用 mlua::RegistryKey 保存，可跨线程安全持有，drain 时恢复。

use crate::event_bus::{self, Event};
use anyhow;
use mlua::{Function, Lua, RegistryKey, Result as LuaResult, Table, Value};
use std::collections::{HashMap, VecDeque};
use std::sync::Mutex;

/// 全局待处理事件队列（容量上限 8192，防止 OOM）
const MAX_PENDING: usize = 8192;

static PENDING: std::sync::OnceLock<Mutex<VecDeque<Event>>> = std::sync::OnceLock::new();

/// 全局回调注册表: event_type → [RegistryKey, ...]
static CALLBACKS: std::sync::OnceLock<Mutex<HashMap<String, Vec<RegistryKey>>>> =
    std::sync::OnceLock::new();

/// 桥接线程是否已启动
static BRIDGE_STARTED: std::sync::OnceLock<()> = std::sync::OnceLock::new();

/// 因队列溢出而丢弃的事件总数（诊断用）
static DROPPED_COUNT: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);

// ═══════════════════════════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════════════════════════

pub fn register(lua: &Lua) -> LuaResult<()> {
    let event = lua.create_table()?;

    event.set("on", lua.create_function(event_on)?)?;
    event.set("emit", lua.create_function(event_emit)?)?;
    event.set("drain", lua.create_function(event_drain)?)?;
    event.set("pending_count", lua.create_function(event_pending_count)?)?;

    // 挂载到 ext 全局表
    if let Ok(ext) = lua.globals().get::<Table>("ext") {
        ext.set("event", event)?;
    }

    // 惰性初始化事件队列（容量上限 = MAX_PENDING，防止 OOM）
    PENDING.get_or_init(|| Mutex::new(VecDeque::with_capacity(512)));
    CALLBACKS.get_or_init(|| Mutex::new(HashMap::new()));

    BRIDGE_STARTED.get_or_init(start_bridge);

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 桥接线程 — broadcast → 事件队列
// ═══════════════════════════════════════════════════════════

fn start_bridge() {
    let mut rx = match event_bus::try_subscribe() {
        Some(r) => r,
        None => {
            tracing::debug!("EventBus 未初始化，跳过 Lua 事件桥接");
            return;
        }
    };

    std::thread::Builder::new()
        .name("event-bridge".into())
        .spawn(move || {
            tracing::info!("EventBus ↔ Lua 桥接线程已启动 (max_pending={MAX_PENDING})");
            loop {
                match rx.blocking_recv() {
                    Ok(event) => {
                        if let Some(queue) = PENDING.get() {
                            if let Ok(mut q) = queue.lock() {
                                // 容量保护：满时丢弃最旧事件（防 OOM）
                                while q.len() >= MAX_PENDING {
                                    q.pop_front();
                                    DROPPED_COUNT
                                        .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                                }
                                q.push_back(event);
                            }
                        }
                    }
                    Err(tokio::sync::broadcast::error::RecvError::Closed) => {
                        tracing::info!("EventBus 已关闭，桥接线程退出");
                        break;
                    }
                    Err(tokio::sync::broadcast::error::RecvError::Lagged(n)) => {
                        tracing::warn!("事件桥接落后 {} 个事件，注入 FullResync", n);
                        if let Some(queue) = PENDING.get() {
                            if let Ok(mut q) = queue.lock() {
                                // 清空队列，只保留 FullResync（避免旧事件排队）
                                q.clear();
                                q.push_back(Event::FullResync {
                                    lost_count: n + DROPPED_COUNT
                                        .swap(0, std::sync::atomic::Ordering::Relaxed),
                                    reason: format!(
                                        "broadcast overflow: {n} events dropped, queue cleared"
                                    ),
                                });
                            }
                        }
                    }
                }
            }
        })
        .ok();
}

// ═══════════════════════════════════════════════════════════
// Lua API 实现
// ═══════════════════════════════════════════════════════════

/// event.on(event_type, callback)
/// 注册事件回调。callback 接收一个 table 参数（事件内容）。
fn event_on(lua: &Lua, (event_type, callback): (String, Function)) -> LuaResult<()> {
    let key = lua.create_registry_value(callback)?;

    let mut registry = CALLBACKS
        .get()
        .expect("CALLBACKS 未初始化")
        .lock()
        .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?;

    registry.entry(event_type).or_default().push(key);
    Ok(())
}

/// event.emit(event_type, json_data)
/// Lua 侧发布事件到总线。json_data 是事件载荷的 JSON 字符串。
fn event_emit(_lua: &Lua, (event_type, json_str): (String, String)) -> LuaResult<()> {
    // 利用 serde tagged 格式统一反序列化所有事件类型
    let full_json = format!(r#"{{"type":"{}","data":{}}}"#, event_type, json_str);
    let event: Event = serde_json::from_str(&full_json)
        .map_err(|e| mlua::Error::external(format!("事件反序列化失败: {}", e)))?;
    event_bus::publish(event);
    Ok(())
}

/// event.drain() → 处理数量
/// 拉取所有挂起事件，触发对应回调。
fn event_drain(lua: &Lua, _: ()) -> LuaResult<u32> {
    // 第一步：取出所有事件（锁队列，快速操作）
    let events: Vec<Event> = {
        let mut queue = PENDING
            .get()
            .expect("PENDING 未初始化")
            .lock()
            .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?;
        queue.drain(..).collect()
    };

    if events.is_empty() {
        return Ok(0);
    }

    let count = events.len() as u32;
    let mut dead_keys: Vec<(String, usize)> = Vec::new();

    // 第二步：遍历事件，调回调（锁回调表，只读）
    {
        let callbacks = CALLBACKS
            .get()
            .expect("CALLBACKS 未初始化")
            .lock()
            .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?;

        for event in &events {
            let event_type = event.event_type();
            if let Some(keys) = callbacks.get(event_type) {
                let event_table = event_to_lua_table(lua, event)?;

                for (i, key) in keys.iter().enumerate() {
                    match lua.registry_value::<Function>(key) {
                        Ok(func) => {
                            if let Err(e) = func.call::<()>(event_table.clone()) {
                                tracing::warn!("Lua 事件回调执行失败 [{}]: {}", event_type, e);
                            }
                        }
                        Err(_) => {
                            dead_keys.push((event_type.to_string(), i));
                        }
                    }
                }
            }
        }
    }

    // 第三步：清理失效回调（锁回调表，只写）
    if !dead_keys.is_empty() {
        let mut callbacks = CALLBACKS
            .get()
            .expect("CALLBACKS 未初始化")
            .lock()
            .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?;

        // 从后往前删除，避免索引偏移
        dead_keys.sort_by(|a, b| b.1.cmp(&a.1));
        for (event_type, idx) in dead_keys {
            if let Some(keys) = callbacks.get_mut(&event_type) {
                if idx < keys.len() {
                    keys.remove(idx);
                }
            }
        }
    }

    Ok(count)
}

/// event.pending_count() → 待处理事件数
fn event_pending_count(_lua: &Lua, _: ()) -> LuaResult<u32> {
    let queue = PENDING
        .get()
        .expect("PENDING 未初始化")
        .lock()
        .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?;
    Ok(queue.len() as u32)
}

// ═══════════════════════════════════════════════════════════
// 辅助函数 — Event → Lua Table
// ═══════════════════════════════════════════════════════════

fn event_to_lua_table(lua: &Lua, event: &Event) -> LuaResult<Value> {
    let table = lua.create_table()?;
    table.set("type", event.event_type())?;

    match event {
        Event::MailReceived(p) | Event::MailDeleted(p) => {
            table.set("mail_id", p.mail_id.as_str())?;
            table.set("folder", p.folder.as_str())?;
            if let Some(ref from) = p.from {
                table.set("from", from.as_str())?;
            }
            if let Some(ref subject) = p.subject {
                table.set("subject", subject.as_str())?;
            }
        }
        Event::MailUpdated { mail_id, folder } => {
            table.set("mail_id", mail_id.as_str())?;
            table.set("folder", folder.as_str())?;
        }
        Event::MailSent {
            to,
            subject,
            success,
        } => {
            table.set("to", to.as_str())?;
            table.set("subject", subject.as_str())?;
            table.set("success", *success)?;
        }
        Event::FolderSyncStarted(p) => {
            table.set("account", p.account.as_str())?;
            if let Some(ref email) = p.email {
                table.set("email", email.as_str())?;
            }
        }
        Event::FolderSyncComplete(p) => {
            table.set("account", p.account.as_str())?;
            table.set("folder", p.folder.as_str())?;
            table.set("new_count", p.new_count)?;
            table.set("total_count", p.total_count)?;
        }
        Event::AccountStateChanged { account, connected } => {
            table.set("account", account.as_str())?;
            table.set("connected", *connected)?;
        }
        Event::FullResync {
            ref lost_count,
            ref reason,
        } => {
            table.set("lost_count", *lost_count)?;
            table.set("reason", reason.as_str())?;
        }
        Event::SystemShutdown | Event::HealthPing => {}
    }

    Ok(Value::Table(table))
}
