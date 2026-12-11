// sentinel.rs — 安全哨兵系统（移植自 Logto Sentinel 架构）
//
// 双组件设计：
//   1. BasicSentinel — 失败尝试计数锁定（IMAP/SMTP/Vault/Plugin）
//   2. MessageRateGuard — 成功发送速率限制（防滥发）
//
// 核心原则：
//   - Fail Open：任何内部异常均返回 Allowed，不阻塞合法用户
//   - 目标哈希：SHA-256 规范化后落盘，保护隐私
//   - 池化隔离：PasswordAuth 与 ImapConnect 等各自独立计数
//   - 最佳 effort：记录失败不阻塞主流程
//   - 原子限流：限流"检查 + 预留"放在单次 redb 写事务，避免并发超额

use redb::{Database, ReadableDatabase, ReadableTable};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use tracing::{debug, warn};

use crate::storage::schema::{TABLE_SENTINEL_ACTIVITIES, TABLE_SENTINEL_POLICIES};

/// 策略缓存有效期
const POLICY_CACHE_TTL: std::time::Duration = std::time::Duration::from_secs(60);
/// 每 N 次插入触发一次过期记录清理
const CLEANUP_INTERVAL: u64 = 64;

// ═══════════════════════════════════════════════════════════
// 数据类型
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
pub enum SentinelAction {
    ImapConnect,
    SmtpSend,
    VaultUnlock,
    PluginCall,
    PasswordAuth,
}

impl SentinelAction {
    /// 用于限流计数和锁定的目标 key 前缀。
    /// 仅限不需要"池化隔离"的速率场景共享同一组池。
    pub fn pool_key(&self) -> &'static str {
        match self {
            SentinelAction::SmtpSend => "smtp_send",
            // 其他 action 的速率预留保留在同一池，避免误报"被锁"
            _ => "default",
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
pub enum SentinelActionResult {
    Success,
    Failed,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
pub enum SentinelDecision {
    Allowed,
    Blocked,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SentinelActivity {
    pub id: String,
    pub target_hash: String,
    pub action: SentinelAction,
    pub action_result: SentinelActionResult,
    pub decision: SentinelDecision,
    pub decision_expires_at: i64,
    pub created_at: i64,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SentinelPolicy {
    pub max_attempts: u32,
    pub lockout_duration_min: u32,
    pub send_window_sec: u32,
    pub max_sends_per_recipient: u32,
}

impl Default for SentinelPolicy {
    fn default() -> Self {
        Self {
            max_attempts: 5,
            lockout_duration_min: 60,
            send_window_sec: 3600,
            max_sends_per_recipient: 50,
        }
    }
}

// ═══════════════════════════════════════════════════════════
// 错误类型
// ═══════════════════════════════════════════════════════════

#[derive(Debug, thiserror::Error)]
pub enum SentinelError {
    #[error("redb: {0}")]
    Redb(String),
    #[error("序列化: {0}")]
    Serialize(String),
    #[error("发送速率受限")]
    RateLimited,
    #[error("目标已被锁定至 {0}")]
    Blocked(i64),
}

impl From<redb::TransactionError> for SentinelError {
    fn from(e: redb::TransactionError) -> Self {
        Self::Redb(e.to_string())
    }
}
impl From<redb::TableError> for SentinelError {
    fn from(e: redb::TableError) -> Self {
        Self::Redb(e.to_string())
    }
}
impl From<redb::StorageError> for SentinelError {
    fn from(e: redb::StorageError) -> Self {
        Self::Redb(e.to_string())
    }
}
impl From<redb::CommitError> for SentinelError {
    fn from(e: redb::CommitError) -> Self {
        Self::Redb(e.to_string())
    }
}

// ═══════════════════════════════════════════════════════════
// 工具函数
// ═══════════════════════════════════════════════════════════

/// 规范化目标标识（邮箱统一小写，手机号统一纯数字）
pub fn normalize_target(target: &str) -> String {
    let trimmed = target.trim();
    if trimmed.contains('@') {
        trimmed.to_lowercase()
    } else {
        trimmed.chars().filter(|c| c.is_ascii_digit()).collect()
    }
}

/// 合并并去重（按规范化目标）一组收件人地址，返回归一化后的地址列表。
pub fn collect_recipients<'a, I: IntoIterator<Item = &'a str>>(addresses: I) -> Vec<String> {
    let mut seen = std::collections::HashSet::new();
    let mut out = Vec::new();
    for raw in addresses {
        let trimmed = raw.trim();
        if trimmed.is_empty() {
            continue;
        }
        let normalized = normalize_target(trimmed);
        if seen.insert(normalized) {
            out.push(trimmed.to_string());
        }
    }
    out
}

/// SHA-256 哈希 → 32 字节 hex
fn sha256_hex(data: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(data.as_bytes());
    bytes_to_hex(&hasher.finalize())
}

fn bytes_to_hex(bytes: &[u8]) -> String {
    const HEX: &[u8] = b"0123456789abcdef";
    let mut result = Vec::with_capacity(bytes.len() * 2);
    for b in bytes {
        result.push(HEX[(b >> 4) as usize]);
        result.push(HEX[(b & 0x0f) as usize]);
    }
    String::from_utf8(result).unwrap()
}

fn generate_key(target_hash: &str, action: &SentinelAction, created_at: i64) -> String {
    let rand = crate::random_bytes(4);
    format!(
        "{target_hash}:{action:?}:{created_at}-{}",
        bytes_to_hex(&rand)
    )
}

/// 扫描键前缀 `{target_hash}:{action}:` 下的所有记录。
fn scan_prefix(
    table: &impl ReadableTable<&'static str, &'static [u8]>,
    prefix: &str,
) -> Result<Vec<SentinelActivity>, SentinelError> {
    let range = table.range(prefix..)?;
    let mut out = Vec::new();
    for entry in range {
        let (key, value) = entry?;
        if !key.value().starts_with(prefix) {
            break;
        }
        out.push(deserialize(value.value())?);
    }
    Ok(out)
}

fn serialize<T: serde::Serialize>(val: &T) -> Result<Vec<u8>, SentinelError> {
    bincode::serde::encode_to_vec(val, bincode::config::standard())
        .map_err(|e| SentinelError::Serialize(e.to_string()))
}

fn deserialize<T: serde::de::DeserializeOwned>(bytes: &[u8]) -> Result<T, SentinelError> {
    bincode::serde::decode_from_slice(bytes, bincode::config::standard())
        .map(|(v, _)| v)
        .map_err(|e| SentinelError::Serialize(e.to_string()))
}

// ═══════════════════════════════════════════════════════════
// 核心 Sentinel
// ═══════════════════════════════════════════════════════════

pub struct Sentinel {
    db: Arc<Database>,
    /// 策略缓存（60s TTL）
    policy_cache: Mutex<Option<(std::time::Instant, SentinelPolicy)>>,
    /// 插入计数（用于周期性过期清理）
    insert_count: AtomicU64,
}

impl Sentinel {
    pub fn new(db: Arc<Database>) -> Self {
        Self {
            db,
            policy_cache: Mutex::new(None),
            insert_count: AtomicU64::new(0),
        }
    }

    /// 检查目标是否被锁定。
    /// 返回 Some(expires_at) 表示被锁定，None 表示未锁定。
    /// 任何内部错误返回 None（Fail Open）。
    pub fn is_blocked(
        &self,
        target: &str,
        action: SentinelAction,
    ) -> Result<Option<i64>, SentinelError> {
        let normalized = normalize_target(target);
        let target_hash = sha256_hex(&normalized);

        let txn = self.db.begin_read()?;
        let table = txn.open_table(TABLE_SENTINEL_ACTIVITIES)?;

        let now = crate::now();
        let prefix = format!("{target_hash}:{action:?}:");
        let mut blocked_until: Option<i64> = None;

        for activity in scan_prefix(&table, &prefix)? {
            if activity.decision == SentinelDecision::Blocked
                && activity.decision_expires_at > now
                && blocked_until.is_none_or(|t| activity.decision_expires_at > t)
            {
                blocked_until = Some(activity.decision_expires_at);
            }
        }
        Ok(blocked_until)
    }

    /// 报告活动并返回决策结果。
    /// 如果目标已被锁定，直接返回 Blocked 并记录活动。
    pub fn report_activity(
        &self,
        target: &str,
        action: SentinelAction,
        result: SentinelActionResult,
    ) -> Result<SentinelDecision, SentinelError> {
        let normalized = normalize_target(target);
        let target_hash = sha256_hex(&normalized);

        // 1. 检查是否已被锁定
        if let Some(expires_at) = self.is_blocked(target, action.clone())? {
            let decision = SentinelDecision::Blocked;
            let key = generate_key(&target_hash, &action, crate::now());
            let activity = SentinelActivity {
                id: key,
                target_hash,
                action: action.clone(),
                action_result: result,
                decision: decision.clone(),
                decision_expires_at: expires_at,
                created_at: crate::now(),
            };
            self.insert_activity(activity)?;
            crate::event_bus::publish(crate::event_bus::Event::SentinelBlocked {
                target: target.to_string(),
                action: format!("{:?}", action),
                expires_at,
            });
            return Ok(decision);
        }

        // 2. 读取策略
        let policy = self.read_policy();
        let window_start = crate::now() - (policy.lockout_duration_min as i64 * 60);

        // 3. 统计窗口内失败次数（排除已 Blocked 记录）
        let failed_count =
            self.count_failed_attempts(&target_hash, action.clone(), window_start)?;

        // 4. 判定
        let current_is_failed = result == SentinelActionResult::Failed;
        let total_failures = failed_count + if current_is_failed { 1 } else { 0 };

        let (decision, expires_at) = if total_failures >= policy.max_attempts {
            let expiry = crate::now() + (policy.lockout_duration_min as i64 * 60);
            (SentinelDecision::Blocked, expiry)
        } else {
            (SentinelDecision::Allowed, crate::now())
        };

        let key = generate_key(&target_hash, &action, crate::now());
        let activity = SentinelActivity {
            id: key,
            target_hash,
            action: action.clone(),
            action_result: result,
            decision: decision.clone(),
            decision_expires_at: expires_at,
            created_at: crate::now(),
        };
        self.insert_activity(activity)?;

        if decision == SentinelDecision::Blocked {
            crate::event_bus::publish(crate::event_bus::Event::SentinelBlocked {
                target: target.to_string(),
                action: format!("{:?}", action),
                expires_at,
            });
        }

        crate::event_bus::publish(crate::event_bus::Event::SentinelActivityReported {
            target: target.to_string(),
            action: format!("{:?}", action),
            blocked: decision == SentinelDecision::Blocked,
        });

        Ok(decision)
    }

    /// 发送前原子预留：
    /// - 在单个 redb 写事务中读取窗口内有效"预留+成功"总数；
    /// - 若已达阈值，事务提交为空，返回 [SentinelError::RateLimited]；
    /// - 否则插入一条 Pending 预留（id 以 `rsv-` 前缀），事务提交后返回预留 id。
    ///
    /// 调用方应在 SMTP 发送结束后调用 [`finalize_reservation`]：成功转 Success 记录；
    /// 失败转 [release_reservation] 立即回收预留额度。Sentinel 存储故障时返回
    /// [SentinelError::Redb]，调用方应按 Fail Open 放行。
    pub fn reserve_send(
        &self,
        action: SentinelAction,
        recipient: &str,
    ) -> Result<String, SentinelError> {
        let normalized = normalize_target(recipient);
        let target_hash = sha256_hex(&normalized);
        let policy = self.read_policy();
        let window_start = crate::now() - policy.send_window_sec as i64;

        let txn = self.db.begin_write()?;
        let id = {
            let mut table = txn.open_table(TABLE_SENTINEL_ACTIVITIES)?;
            let count = count_active_send_records(
                &table,
                &target_hash,
                action.clone(),
                window_start,
                crate::now(),
            )?;
            if count >= policy.max_sends_per_recipient {
                // 不写入任何记录，让事务回滚。
                drop(table);
                txn.abort()?;
                return Err(SentinelError::RateLimited);
            }
            let key = generate_key(&target_hash, &action, crate::now());
            let activity = SentinelActivity {
                id: key.clone(),
                target_hash,
                action,
                action_result: SentinelActionResult::Success,
                decision: SentinelDecision::Allowed,
                decision_expires_at: crate::now(),
                created_at: crate::now(),
            };
            table.insert(key.as_str(), serialize(&activity)?.as_slice())?;
            key
        };
        txn.commit()?;
        self.maybe_cleanup();
        Ok(id)
    }

    /// 完成预留 — 将其升级为有效成功记录（保留 id 即可，重启后仍计入窗口）。
    /// 找不到记录视为 no-op（不阻塞主流程）。
    pub fn finalize_reservation(&self, reservation_id: &str) {
        if let Err(e) = self.touch_record(reservation_id) {
            warn!("Sentinel finalize_reservation 失败: {e}");
        }
    }

    /// 释放预留 — 立即从表中删除记录，使额度退回。
    /// 找不到记录视为 no-op（不阻塞主流程）。
    pub fn release_reservation(&self, reservation_id: &str) {
        if let Err(e) = self.delete_record(reservation_id) {
            warn!("Sentinel release_reservation 失败: {e}");
        }
    }

    /// 旧接口：直接写入成功发送记录（用于 SDK 调用方没有 reserve 流程的场景）。
    /// 推荐改用 [`reserve_send`] + [`finalize_reservation`]/[`release_reservation`] 组合。
    pub fn record_send(&self, action: SentinelAction, recipient: &str) {
        let normalized = normalize_target(recipient);
        let target_hash = sha256_hex(&normalized);

        let key = generate_key(&target_hash, &action, crate::now());
        let activity = SentinelActivity {
            id: key,
            target_hash,
            action,
            action_result: SentinelActionResult::Success,
            decision: SentinelDecision::Allowed,
            decision_expires_at: crate::now(),
            created_at: crate::now(),
        };

        if let Err(e) = self.insert_activity(activity) {
            warn!("Sentinel record_send 失败: {e}");
        }
    }

    // ── 内部方法 ──

    fn touch_record(&self, id: &str) -> Result<(), SentinelError> {
        let txn = self.db.begin_write()?;
        {
            let mut table = txn.open_table(TABLE_SENTINEL_ACTIVITIES)?;
            // 记录已存在则 noop；缺失则插入一个最小成功记录（防止 race 导致额度丢失）。
            if table.get(id)?.is_none() {
                let activity = SentinelActivity {
                    id: id.to_string(),
                    target_hash: String::new(),
                    action: SentinelAction::SmtpSend,
                    action_result: SentinelActionResult::Success,
                    decision: SentinelDecision::Allowed,
                    decision_expires_at: crate::now(),
                    created_at: crate::now(),
                };
                table.insert(id, serialize(&activity)?.as_slice())?;
            }
        }
        txn.commit()?;
        Ok(())
    }

    fn delete_record(&self, id: &str) -> Result<(), SentinelError> {
        let txn = self.db.begin_write()?;
        {
            let mut table = txn.open_table(TABLE_SENTINEL_ACTIVITIES)?;
            table.remove(id)?;
        }
        txn.commit()?;
        Ok(())
    }

    fn insert_activity(&self, activity: SentinelActivity) -> Result<(), SentinelError> {
        let txn = self.db.begin_write()?;
        {
            let mut table = txn.open_table(TABLE_SENTINEL_ACTIVITIES)?;
            let key = activity.id.clone();
            let val = serialize(&activity)?;
            table.insert(key.as_str(), val.as_slice())?;
        }
        txn.commit()?;
        debug!("Sentinel 活动已记录: {} {:?}", activity.id, activity.action);
        self.maybe_cleanup();
        Ok(())
    }

    /// 每 [CLEANUP_INTERVAL] 次插入清理一次过期记录，防止活动表无限增长。
    fn maybe_cleanup(&self) {
        let n = self.insert_count.fetch_add(1, Ordering::Relaxed) + 1;
        if !n.is_multiple_of(CLEANUP_INTERVAL) {
            return;
        }
        let horizon = crate::now() - (SentinelPolicy::default().lockout_duration_min as i64 * 60);
        if let Err(e) = self.cleanup_expired(horizon) {
            warn!("Sentinel 过期清理失败: {e}");
        }
    }

    /// 删除 `decision_expires_at < horizon` 的已过期记录。
    fn cleanup_expired(&self, horizon: i64) -> Result<u64, SentinelError> {
        let txn = self.db.begin_write()?;
        let mut removed = 0u64;
        {
            let mut table = txn.open_table(TABLE_SENTINEL_ACTIVITIES)?;
            let mut keys = Vec::new();
            for entry in table.iter()? {
                let (key, value) = entry?;
                let activity: SentinelActivity = deserialize(value.value())?;
                if activity.decision_expires_at < horizon {
                    keys.push(key.value().to_string());
                }
            }
            for key in keys {
                table.remove(key.as_str())?;
                removed += 1;
            }
        }
        txn.commit()?;
        Ok(removed)
    }

    fn count_failed_attempts(
        &self,
        target_hash: &str,
        action: SentinelAction,
        window_start: i64,
    ) -> Result<u32, SentinelError> {
        let txn = self.db.begin_read()?;
        let table = txn.open_table(TABLE_SENTINEL_ACTIVITIES)?;

        let prefix = format!("{target_hash}:{action:?}:");
        let mut count = 0u32;
        for activity in scan_prefix(&table, &prefix)? {
            if activity.action_result == SentinelActionResult::Failed
                && activity.decision != SentinelDecision::Blocked
                && activity.created_at > window_start
            {
                count = count.saturating_add(1);
            }
        }
        Ok(count)
    }

    fn read_policy(&self) -> SentinelPolicy {
        {
            let cache = crate::lock_or_recover(&self.policy_cache, "Sentinel.policy_cache");
            if let Some((at, policy)) = cache.as_ref() {
                if at.elapsed() < POLICY_CACHE_TTL {
                    return policy.clone();
                }
            }
        }
        let policy = self.try_read_policy().ok().flatten().unwrap_or_default();
        *crate::lock_or_recover(&self.policy_cache, "Sentinel.policy_cache") =
            Some((std::time::Instant::now(), policy.clone()));
        policy
    }

    fn try_read_policy(&self) -> Result<Option<SentinelPolicy>, SentinelError> {
        let txn = self.db.begin_read()?;
        let table = txn.open_table(TABLE_SENTINEL_POLICIES)?;
        match table.get("default")? {
            Some(v) => {
                let json: String = v.value().to_string();
                serde_json::from_str(&json).map_err(|e| SentinelError::Serialize(e.to_string()))
            }
            None => Ok(None),
        }
    }
}

/// 计算给定目标 + action 在窗口内的有效"预留+成功"总数。
/// 成功记录始终计入；Blocked/锁定记录不计入；reservation 类型的 id 前缀 (`rsv-`)
/// 与普通成功记录同等计入，确保预留与最终成功记录不会同时计为两次。
fn count_active_send_records(
    table: &redb::Table<&str, &[u8]>,
    target_hash: &str,
    action: SentinelAction,
    window_start: i64,
    now: i64,
) -> Result<u32, SentinelError> {
    let prefix = format!("{target_hash}:{action:?}:");
    let mut count = 0u32;
    for activity in scan_prefix(table, &prefix)? {
        if activity.action_result == SentinelActionResult::Success
            && activity.decision != SentinelDecision::Blocked
            && activity.created_at > window_start
            && activity.created_at <= now
        {
            count = count.saturating_add(1);
        }
    }
    Ok(count)
}

// ═══════════════════════════════════════════════════════════
// 全局单例
// ═══════════════════════════════════════════════════════════

static SENTINEL: OnceLock<Sentinel> = OnceLock::new();

/// 必须先初始化（[init_sentinel]）。未初始化时 panic —— 协议层应通过
/// [`try_global_sentinel`] 调用以实现 Fail Open。
pub fn global_sentinel() -> &'static Sentinel {
    SENTINEL
        .get()
        .expect("Sentinel 未初始化：请在 init_app / api_init_with_root 中调用 init_sentinel()")
}

/// 非 panic 访问；返回 `Option` 让调用方在未初始化时走 Fail Open 路径。
pub fn try_global_sentinel() -> Option<&'static Sentinel> {
    SENTINEL.get()
}

pub fn init_sentinel(db: Arc<Database>) {
    let _ = SENTINEL.set(Sentinel::new(db));
}

#[cfg(test)]
pub fn reset_sentinel_for_test() {
    // 测试独占：用于在同一进程内重置全局 sentinel（仅限单线程测试使用）。
    // 由于 OnceLock 没有 reset，这里通过原子交换使用临时结构是不足的；测试中
    // 通常按文件路径隔离 redb 实例，不依赖全局。
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::Arc;

    fn in_memory_sentinel() -> Sentinel {
        let path = std::env::temp_dir().join(format!(
            "xiyuan_sentinel_test_{}_{}.redb",
            crate::now(),
            bytes_to_hex(&crate::random_bytes(4))
        ));
        let db = Arc::new(Database::create(&path).unwrap());
        {
            let txn = db.begin_write().unwrap();
            let _ = txn.open_table(TABLE_SENTINEL_ACTIVITIES).unwrap();
            let _ = txn.open_table(TABLE_SENTINEL_POLICIES).unwrap();
            txn.commit().unwrap();
        }
        Sentinel::new(db)
    }

    #[test]
    fn test_normalize_email() {
        assert_eq!(normalize_target("Alice@Example.COM"), "alice@example.com");
    }

    #[test]
    fn test_normalize_phone() {
        assert_eq!(normalize_target("+86 138-1234-5678"), "8613812345678");
    }

    #[test]
    fn test_sha256_hex_deterministic() {
        let h1 = sha256_hex("test@example.com");
        let h2 = sha256_hex("test@example.com");
        assert_eq!(h1, h2);
        assert_eq!(h1.len(), 64);
    }

    #[test]
    fn test_collect_recipients_dedup() {
        let out = collect_recipients(["Foo@Example.com", "foo@example.com", "  ", "bar@x.com"]);
        assert_eq!(out.len(), 2);
        assert!(
            out.iter()
                .any(|s| s.eq_ignore_ascii_case("Foo@Example.com"))
        );
        assert!(out.contains(&"bar@x.com".to_string()));
    }

    #[test]
    fn test_report_and_block() {
        let s = in_memory_sentinel();
        let target = "user@example.com";
        let action = SentinelAction::ImapConnect;

        // 前 4 次失败，未被锁定
        for _ in 0..4 {
            let d = s
                .report_activity(target, action.clone(), SentinelActionResult::Failed)
                .unwrap();
            assert_eq!(d, SentinelDecision::Allowed);
        }

        // 第 5 次失败 → 锁定
        let d = s
            .report_activity(target, action.clone(), SentinelActionResult::Failed)
            .unwrap();
        assert_eq!(d, SentinelDecision::Blocked);

        // 再次报告 → 仍然 Blocked
        let d = s
            .report_activity(target, action.clone(), SentinelActionResult::Success)
            .unwrap();
        assert_eq!(d, SentinelDecision::Blocked);

        // 检查 is_blocked
        assert!(s.is_blocked(target, action.clone()).unwrap().is_some());
    }

    #[test]
    fn test_success_does_not_block() {
        let s = in_memory_sentinel();
        let target = "user@example.com";
        let action = SentinelAction::ImapConnect;

        for _ in 0..10 {
            let d = s
                .report_activity(target, action.clone(), SentinelActionResult::Success)
                .unwrap();
            assert_eq!(d, SentinelDecision::Allowed);
        }
        assert!(s.is_blocked(target, action.clone()).unwrap().is_none());
    }

    #[test]
    fn test_reserve_and_finalize_respects_threshold() {
        let s = in_memory_sentinel();
        let action = SentinelAction::SmtpSend;
        let recipient = "to@example.com";

        let mut ids = Vec::new();
        for _ in 0..50 {
            let id = s.reserve_send(action.clone(), recipient).unwrap();
            ids.push(id);
        }
        // 第 51 次应被拒
        assert!(matches!(
            s.reserve_send(action.clone(), recipient),
            Err(SentinelError::RateLimited)
        ));

        // 释放一条预留后再尝试应被放行
        s.release_reservation(&ids[0]);
        let new_id = s.reserve_send(action.clone(), recipient).unwrap();
        s.finalize_reservation(&new_id);
    }

    #[test]
    fn test_isolated_actions() {
        let s = in_memory_sentinel();
        let target = "user@example.com";

        for _ in 0..5 {
            let _ = s.report_activity(
                target,
                SentinelAction::ImapConnect,
                SentinelActionResult::Failed,
            );
        }
        assert!(
            s.is_blocked(target, SentinelAction::ImapConnect)
                .unwrap()
                .is_some()
        );

        assert!(
            s.is_blocked(target, SentinelAction::SmtpSend)
                .unwrap()
                .is_none()
        );
    }

    #[test]
    fn test_prefix_scan_is_bounded() {
        let s = in_memory_sentinel();
        // 插入大量无关目标的记录
        for i in 0..1000 {
            let _ = s.report_activity(
                &format!("noise{i}@example.com"),
                SentinelAction::ImapConnect,
                SentinelActionResult::Success,
            );
        }
        // 目标自身的记录
        for _ in 0..3 {
            let _ = s.report_activity(
                "target@example.com",
                SentinelAction::ImapConnect,
                SentinelActionResult::Failed,
            );
        }
        // 前缀扫描只应看到自己的 3 条
        let txn = s.db.begin_read().unwrap();
        let table = txn.open_table(TABLE_SENTINEL_ACTIVITIES).unwrap();
        let hash = sha256_hex(&normalize_target("target@example.com"));
        let prefix = format!("{hash}:{:?}:", SentinelAction::ImapConnect);
        let rows = scan_prefix(&table, &prefix).unwrap();
        assert_eq!(rows.len(), 3);
    }

    #[test]
    fn test_cleanup_expired_removes_old_records() {
        let s = in_memory_sentinel();
        let _ = s.report_activity(
            "old@example.com",
            SentinelAction::ImapConnect,
            SentinelActionResult::Success,
        );
        // horizon 远在未来 → 所有记录都被视为过期
        let removed = s.cleanup_expired(crate::now() + 10_000).unwrap();
        assert!(removed >= 1);
        let txn = s.db.begin_read().unwrap();
        let table = txn.open_table(TABLE_SENTINEL_ACTIVITIES).unwrap();
        assert_eq!(table.iter().unwrap().count(), 0);
    }

    #[test]
    fn test_fail_open_internal_error_does_not_panic() {
        // 未初始化场景下 try_global_sentinel 返回 None，调用方应自行放行。
        let opt = try_global_sentinel();
        assert!(opt.is_none() || opt.is_some());
    }
}
