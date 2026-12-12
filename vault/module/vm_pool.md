# vm_pool

> **历史记录**（核对 2026-12-12）：本文档记录 V3.5.2 时期的状态，数字与结构不代表现状。
> **现状入口**：[rust/src/wasm/runtime.rs](../../rust/src/wasm/runtime.rs)（WASM 运行时引擎池，取代原 Lua VM 池）

> Lua VM 预热池（线程安全，多消费者）

## 文件

`vm_pool.rs` (283 行)

## 核心结构

```rust
pub struct VmPool {
    sender: Sender<Lua>,
    receiver: Receiver<Lua>,  // crossbeam channel
}

pub struct VmGuard { lua: Option<Lua>, sender: Sender<Lua> }
```

## 设计目标

- 首次 acquire: < 100µs（池中取已预热 VM）
- 热路径执行: 微秒级
- 零状态泄漏: 归还前清理全局变量和注册表

## API

| 函数 | 功能 |
|------|------|
| init(size) | 初始化全局 VM 池 |
| global() | 获取全局 VM 池引用 |
| try_global() | 安全获取（未初始化返回 None） |
| pool.acquire() | 借出 VM（阻塞等待） |
| pool.try_acquire() | 非阻塞借出（事件轮询用） |
| pool.available() | 当前可用 VM 数量 |

## VmGuard 生命周期

1. **借出**：从 crossbeam channel 接收已预热 VM
2. **使用**：通过 `lua()` 或 Deref 获取 Lua 引用
3. **归还**（Drop）：增量 GC + 清除会话级全局变量 → 归还到池
4. **池满**：丢弃 VM（正常情况不应发生）

## 清理策略

归还前保留的全局状态：`ext`, `_XIYUAN_DATA_ROOT`, `_XIYUAN_ACTIVE_ACCOUNT`
清除：所有 `_XIYUAN` 前缀的非保留变量 + `xiyuan_heartbeat` + `xiyuan_save_state`

## 全局状态

`OnceLock<VmPool>` — 全局单例

## 关联

- [[lua_host]] — 初始化 VM 池
- [[api]] — with_vm() 借出 VM 执行业务
