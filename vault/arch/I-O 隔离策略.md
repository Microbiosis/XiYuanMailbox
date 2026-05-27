# I/O 隔离策略

> 阻塞协议 I/O 不饿死异步宿主线程

## 问题

[[IMAP]]/[[SMTP]]/[[POP3]] 均为同步阻塞 I/O。直接在 Tokio 异步线程执行会：
- 恶劣网速下 hang 住整个 runtime
- UI 假死（Flutter 通过 flutter_rust_bridge 调用）

## 方案：spawn_blocking

```rust
// 1. 从 Mutex<HashMap> 取出 session
let mut imap = pool.imap_sessions.lock().unwrap().remove(sid);

// 2. 移入阻塞线程执行
let (imap, result) = tokio::task::spawn_blocking(move || {
    let r = imap.fetch_messages(&folder, &opts);
    (imap, r)  // 归还 session
}).await?;

// 3. 放回池中
pool.imap_sessions.lock().unwrap().insert(sid, imap);
```

## Extract → Spawn → Restore 模式

[[SessionPool]] 中所有操作遵循同一模式：

| 操作 | 函数 |
|------|------|
| 连接 | connect → spawn_blocking(IMAP + SMTP 并行) |
| 获取 | fetch → spawn_blocking |
| 发送 | send → spawn_blocking |
| 搜索 | search → spawn_blocking |
| 标记 | set_flags → spawn_blocking |
| 同步 | sync → spawn_blocking |

## Lua 侧桥接

```rust
// rt() 获取 Tokio runtime handle
pub async fn fetch(lua, pool, sid, folder, opts) -> LuaResult<Value> {
    let mut imap = pool.imap_sessions.lock()?.remove(sid)?;
    let result = tokio::task::spawn_blocking(move || {
        imap.fetch_messages(folder, opts)
    }).await?;
    pool.imap_sessions.lock()?.insert(sid, imap);
    // ... 构建 Lua table
}
```

## 关联

- [[SessionPool]] — 会话池实现
- [[protocol]] — 协议层总览
- [[Lua 绑定模型]] — async 回调注册
