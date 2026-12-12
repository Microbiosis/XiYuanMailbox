# ADR-0014: 安全哨兵系统 (Sentinel)

> 最后核对：2026-12-12（依据：`rust/src/sentinel.rs`、`rust/src/storage/schema.rs` 的 `sentinel_activities` / `sentinel_policies` 表、`CHANGELOG.md` 未发布章节；决策正文不改写）

**状态**: 已采纳 (Accepted)
**日期**: 2026-07-07
**作者**: XiYuan Agent (基于 Logto Sentinel 架构移植)
**关联 PRD**: [logto-analysis-report.md](../archive/logto-analysis-report.md)

---

## 摘要

引入 **Sentinel 安全哨兵系统**，实现双组件安全机制：
1. **BasicSentinel** — 失败尝试计数锁定（IMAP/SMTP/Vault/Plugin 密码等）
2. **MessageRateGuard** — 成功发送速率限制（防邮件滥发）

设计直接移植自 [logto-io/logto](https://github.com/logto-io/logto) `packages/core/src/sentinel/`，适配 redb KV 存储和 XiYuan 双层架构。

---

## 背景与动机

当前 XiYuanMailbox V3.5.3 缺乏以下安全机制：
- **暴力破解防护**：IMAP/SMTP 密码错误无次数限制，Vault 主密码错误无锁定
- **滥发防护**：向同一收件人发送邮件无速率限制
- **审计盲区**：无结构化失败/锁定事件记录

Logto 的 Sentinel 系统在 OAuth 2.1 / OIDC 身份基础设施中经受生产验证，其 **"Fail Open"** 和 **"池化隔离"** 设计特别适合移植到本地桌面邮件客户端。

---

## 决策

### 采用 Logto Sentinel 双组件架构

| 组件 | 职责 | 设计来源 |
|------|------|----------|
| `BasicSentinel` | 失败尝试计数 → 锁定 | `basic-sentinel.ts` |
| `MessageRateGuard` | 成功发送速率限制 | `message-rate-guard.ts` |

### 关键设计原则（强制）

1. **Fail Open（故障开放）**：任何 Sentinel 内部异常（redb 错误、序列化失败）均返回 `Allowed` 或 `Ok(())`，绝不阻塞合法用户路径。
2. **目标哈希隐私**：所有目标标识（邮箱、账户）经 SHA-256 哈希后落盘，原始值不存储。
3. **池化隔离**：`ImapConnect` 与 `SmtpSend` 各自独立失败计数池，避免跨协议误伤。
4. **最佳 effort 记录**：发送后 `record_send` 失败不阻塞、不回滚已发送邮件。
5. **规范化防绕过**：邮箱统一小写，手机号统一纯数字，防止通过大小写变化绕过限制。

---

## 架构

```
┌─────────────────────────────────────────────────────────┐
│  协议层 (IMAP/SMTP) / Vault / Plugin                     │
│     │                                                    │
│     ▼                                                    │
│  ┌──────────────────────────────────────────────────┐   │
│  │ Sentinel (rust/src/sentinel.rs)                   │   │
│  │  ├─ is_blocked() → 检查现有锁定                   │   │
│  │  ├─ report_activity() → 记录并判定                  │   │
│  │  ├─ guard_send() → 发送前速率检查                   │   │
│  │  └─ record_send() → 发送后记录（最佳 effort）      │   │
│  │                                                   │   │
│  │  全局单例: global_sentinel() / init_sentinel()     │   │
│  └──────────────────────────────────────────────────┘   │
│     │                                                    │
│     ▼ 读/写 (MVCC 读不阻塞，写事务互斥)                  │
│  ┌──────────────────────────────────────────────────┐   │
│  │ redb KV 存储                                       │   │
│  │  TABLE_SENTINEL_ACTIVITIES (key=id, value=活动)   │   │
│  │  TABLE_SENTINEL_POLICIES (key=default, value=JSON)│   │
│  └──────────────────────────────────────────────────┘   │
│     │                                                    │
│     ▼                                                    │
│  EventBus ── SentinelBlocked / SentinelActivityReported │
└─────────────────────────────────────────────────────────┘
```

---

## 数据模型

### `SentinelActivity`（活动记录）

```rust
pub struct SentinelActivity {
    pub id: String,                 // 唯一标识
    pub target_hash: String,        // SHA-256(规范化目标)
    pub action: SentinelAction,     // ImapConnect / SmtpSend / VaultUnlock / PluginCall / PasswordAuth
    pub action_result: SentinelActionResult, // Success / Failed
    pub decision: SentinelDecision, // Allowed / Blocked
    pub decision_expires_at: i64,   // Unix 秒，锁定过期时间
    pub created_at: i64,            // Unix 秒
}
```

### `SentinelPolicy`（策略配置）

```rust
pub struct SentinelPolicy {
    pub max_attempts: u32,              // 默认 5
    pub lockout_duration_min: u32,    // 默认 60 分钟
    pub send_window_sec: u32,         // 默认 3600 秒
    pub max_sends_per_recipient: u32, // 默认 50
}
```

---

## 集成点

### 1. IMAP 连接 (`protocol/imap/mod.rs`)

```rust
// 协议层不直接 panic：Sentinel 未初始化或内部错误走 Fail Open。
if let Some(sentinel) = try_global_sentinel() {
    match sentinel.is_blocked(&target, SentinelAction::ImapConnect) {
        Ok(Some(expires_at)) => return Err(format!("账户暂时被锁定，请 {} 秒后重试", ...)),
        _ => {}
    }
}

let kind = self.do_connect(password).map_or_else(classify_connect_error, |_| ConnectOutcome::Success);

if let Some(sentinel) = try_global_sentinel() {
    // 仅认证失败计入锁定；TCP/TLS/超时等基础设施故障视为成功结果，不消耗配额。
    let result = match kind {
        ConnectOutcome::Success => SentinelActionResult::Success,
        ConnectOutcome::AuthFailure => SentinelActionResult::Failed,
        ConnectOutcome::Infrastructure => SentinelActionResult::Success,
    };
    let _ = sentinel.report_activity(&target, SentinelAction::ImapConnect, result);
}
```

### 2. SMTP 发送 (`protocol/smtp/mod.rs`)

```rust
// To + CC 合并去重（按 normalize_target）后逐个 reserve_send，
// reserve 内部以单次 redb 写事务完成"检查 + 预留"，避免并发超额。
let effective = collect_recipients([to.iter().map(String::as_str), cc.unwrap_or(&[]).iter().map(String::as_str)].concat());
let mut reservations = Vec::with_capacity(effective.len());
for addr in &effective {
    match sentinel.reserve_send(SentinelAction::SmtpSend, addr) {
        Ok(id) => reservations.push(id),
        Err(SentinelError::RateLimited) => { release_reservations(&reservations); return Err("rate limited"); }
        Err(_) => { /* Sentinel 内部错误：Fail Open 放行 */ }
    }
}

let result = self.do_send(...);
match result {
    Ok(_) => finalize_reservations(&reservations), // 升级为有效成功记录
    Err(_) => release_reservations(&reservations), // 立即回收预留
}
```

### 3. Vault 解锁 (`vault.rs`) — 后续工作

`vault.rs` 已实现 `verify_password`，但当前应用尚无主密码解锁 UI 或解锁入口 API。
在引入解锁流程时，应在该流程入口处调用：

```rust
let salt = vault.get_salt().unwrap_or([0u8; SALT_LEN]);
if !vault.verify_password(pw, &salt)? {
    sentinel.report_activity("vault", SentinelAction::VaultUnlock, Failed);
    return Err("主密码错误");
}
sentinel.report_activity("vault", SentinelAction::VaultUnlock, Success);
vault.init_with_salt(pw, &salt);
```

### 4. 主程序初始化 (`main.rs` 与 Flutter 桥接)

```rust
// CLI 入口（main.rs）
let store = Store::open(&data_dir)?;
xiyuan_core::sentinel::init_sentinel(store.redb().clone());
xiyuan_core::event_bus::init();

// Flutter 入口（api_init_with_root）
let _ = ensure_store();
if try_global_sentinel().is_none() {
    if let Some(store) = STORE.get() {
        init_sentinel(store.redb().clone());
    }
}
crate::event_bus::init();
```

---

## 存储实现

redb 表定义（`schema.rs`）：

```rust
pub const TABLE_SENTINEL_ACTIVITIES: TableDefinition<&str, &[u8]> = TableDefinition::new("sentinel_activities");
pub const TABLE_SENTINEL_POLICIES: TableDefinition<&str, &str> = TableDefinition::new("sentinel_policies");
```

查询策略：
- `is_blocked`：全表扫描，筛选 `target_hash + action + decision=Blocked + expires_at > now`
- `count_failed_attempts`：全表扫描，筛选 `target_hash + action + result=Failed + decision!=Blocked + created_at > window_start`
- `count_successful_sends`：全表扫描，筛选 `target_hash + action + result=Success + created_at > window_start`

**性能评估**：本地桌面邮件客户端，Sentinel 活动记录量极低（每天 <1000 条）。redb 全表扫描在 <10ms 内完成，满足交互延迟要求。

---

## 事件总线扩展

新增 `Event` 变体：

```rust
SentinelBlocked {
    target: String,
    action: String,
    expires_at: i64,
},
SentinelActivityReported {
    target: String,
    action: String,
    blocked: bool,
},
```

Flutter 层可订阅 `SentinelBlocked` 事件显示toast通知。

---

## 测试策略

| 测试 | 目标 | 验证点 |
|------|------|--------|
| `test_normalize_email` / `test_normalize_phone` | 规范化 | 大小写/字符过滤 |
| `test_collect_recipients_dedup` | To+CC 合并去重 | 不重复触发限流 |
| `test_report_and_block` | 5 次失败触发锁定 | 阈值精确性 |
| `test_success_does_not_block` | 10 次成功不锁定 | 正向行为 |
| `test_reserve_and_finalize_respects_threshold` | reserve+release 闭环 | 限流原子性、释放回退 |
| `test_isolated_actions` | IMAP 锁定不影响 SMTP | 池化隔离 |
| `test_fail_open_internal_error_does_not_panic` | try_global_sentinel 未初始化放行 | Fail Open |
| IMAP `test_classify_connect_error_distinguishes_auth` | TCP/TLS/超时与登录失败分离 | 不误锁 |

> 性能评估：redb 在本地桌面 Sentinel 活动量（< 1000 条/天）下全表扫描
> 通常落在亚毫秒量级；ADR 不再给出 `<10ms` 之类的硬性数字，避免无基准承诺。

---

## 影响分析

| 模块 | 影响 | 状态 |
|------|------|------|
| `rust/src/sentinel.rs` | 新增（reserve/finalize/release 原子限流） | 已实现 |
| `rust/src/storage/schema.rs` | 新增 2 个表定义 | 已实现 |
| `rust/src/storage/store.rs` | 建表初始化 | 已实现 |
| `rust/src/lib.rs` | 注册模块 | 已实现 |
| `rust/src/event_bus.rs` | 新增 2 事件变体 | 已实现 |
| `rust/src/vault.rs` | 新增 `verify_password` | 已实现（**未接入**主密码解锁入口） |
| `rust/src/protocol/imap/mod.rs` | 集成锁定检查 + 错误分类 | 已实现 |
| `rust/src/protocol/smtp/mod.rs` | 集成原子限流（reserve/release） | 已实现 |
| `rust/src/main.rs` | CLI 初始化 Sentinel | 已实现 |
| `rust/src/api/mod.rs` | Flutter 桥接初始化 Sentinel | 已实现 |

**未在本次范围内**：Vault `verify_password` 真实解锁入口、Plugin 调用点的 Sentinel 钩子。详见"未来工作"。

**无外部依赖新增**：`sha2` 已在 `vault.rs` 中使用，`serde` 和 `bincode` 已全局使用。

---

## 未来工作

1. **过期记录清理**：`cleanup.rs` 可定期删除 `decision_expires_at < now - 30d` 的历史记录
2. **策略持久化**：通过 `TABLE_SENTINEL_POLICIES` 存储用户自定义阈值
3. **UI 配置**：Flutter 设置页增加 "安全锁定" 面板，修改 `max_attempts` 和 `lockout_duration`
4. **Vault 集成**：增加主密码解锁 UI 与 FFI 入口，调用 `verify_password` + `SentinelAction::VaultUnlock`
5. **Plugin 集成**：`wasm/imports.rs` 在 `mail_list` / `mail_get` 前调用 `reserve_send`/`report_activity(SentinelAction::PluginCall)`

---

## 参考

- Logto `basic-sentinel.ts`: https://github.com/logto-io/logto/blob/master/packages/core/src/sentinel/basic-sentinel.ts
- Logto `message-rate-guard.ts`: https://github.com/logto-io/logto/blob/master/packages/core/src/sentinel/message-rate-guard.ts
- Logto `sentinel_activities.sql`: https://github.com/logto-io/logto/blob/master/packages/schemas/tables/sentinel_activities.sql
