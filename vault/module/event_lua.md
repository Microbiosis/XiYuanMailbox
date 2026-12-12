# event_lua

> **历史记录**（核对 2026-12-12）：本文档记录 V3.5.2 时期的状态，数字与结构不代表现状。
> **现状入口**：[rust/src/event_bus.rs](../../rust/src/event_bus.rs)（当前事件总线；Lua 运行时已随 V3.5.2 移除）

> EventBus ↔ Lua 双向桥接

## 文件

`event_lua.rs` (287 行)

## 设计原则

避免跨线程直接访问 Lua VM：
- **后台线程**：broadcast::Receiver → Mutex<VecDeque<Event>>（只写事件队列）
- **Lua 调用**：drain() → 锁队列取出事件 → 在当前线程调回调（只读+回调）

## Lua API

```lua
ext.event.on(event_type, callback)    -- 订阅事件（callback 接收 table）
ext.event.emit(event_type, json)      -- Lua 发布事件到总线
ext.event.drain()                     -- 拉取挂起事件，触发回调，返回处理数量
ext.event.pending_count()             -- 查看待处理事件数
```

## 容量保护

- 事件队列上限 8192，满时丢弃最旧事件（防 OOM）
- Lagged 时清空队列，注入 FullResync 事件
- 回调用 RegistryKey 保存，可跨线程安全持有
- 失效回调自动清理（dead_keys 从后往前删除）

## 全局状态

- `OnceLock<Mutex<VecDeque<Event>>>` — 待处理事件队列
- `OnceLock<Mutex<HashMap<String, Vec<RegistryKey>>>>` — 回调注册表
- `AtomicU64` — DROPPED_COUNT 诊断计数器

## 关联

- [[event_bus]] — 事件源
- [[EventStream]] — Flutter 侧并行消费者
