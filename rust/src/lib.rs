// xiyuan-core — Rust 宿主机运行时
//
// 架构原则（v5）：
//   - API 调用: 直通轨 Rust 直调（Flutter API 已全部迁移）。
//   - 主会话: main.rs — 纯 Rust 模式。
//   - 数据库: Write Actor 模式 — 写操作经 mpsc channel 串行化，读操作通过 Arc<Database> MVCC 事务。

#![allow(clippy::collapsible_if)]
#![allow(clippy::too_many_arguments)]
#![allow(clippy::needless_borrows_for_generic_args)]
#![allow(clippy::needless_borrow)]

mod frb_generated; /* AUTO INJECTED BY flutter_rust_bridge. */

pub mod ai;
pub mod api;
pub mod bayes;
pub mod buffer;
pub mod canvas;
pub mod cleanup;
pub mod config;
pub mod crypto;
pub mod e2ee;
pub mod encoding;
pub mod event_bus;
pub mod export;
pub mod feed;
pub mod hash;
pub mod import;
pub mod log;
pub mod lru_cache;
pub mod mail;
pub mod maildir;
pub mod manifest;
pub mod mbox;
pub mod mime;
pub mod net;
pub mod offline;
pub mod paths;
pub mod pgp;
pub mod platform;
pub mod plugin_loader;
pub mod plugin_registry;
pub mod protocol;
pub mod rule;
pub mod sentinel;
pub mod socket;
pub mod spell;
pub mod storage;
pub mod string;
pub mod template;
pub mod tls;
pub mod vault;
pub mod wasm;
pub mod watchdog;
pub mod webdav;

use rand::RngCore;
use rand::rngs::OsRng;
use std::time::{SystemTime, UNIX_EPOCH};

// ═══════════════════════════════════════════════════════════
// 共享工具函数
// ═══════════════════════════════════════════════════════════

/// Unix 时间戳（秒）
pub(crate) fn now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64
}

/// 安全随机字节
pub(crate) fn random_bytes(size: usize) -> Vec<u8> {
    let mut buf = vec![0u8; size];
    OsRng.fill_bytes(&mut buf);
    buf
}

// ═══════════════════════════════════════════════════════════
// 锁中毒恢复工具（防止 panic 连锁传播）
//
// 若任意线程在持锁时 panic，Mutex/RwLock 进入"中毒"状态，
// 后续 .lock().unwrap() 将连锁 panic 导致全应用崩溃。
// 以下辅助函数在毒化时自动恢复，记录警告日志。
// ═══════════════════════════════════════════════════════════

/// 获取 Mutex 锁，毒化时自动恢复
pub(crate) fn lock_or_recover<'a, T>(
    mutex: &'a std::sync::Mutex<T>,
    name: &str,
) -> std::sync::MutexGuard<'a, T> {
    match mutex.lock() {
        Ok(g) => g,
        Err(poisoned) => {
            tracing::warn!("{name}: Mutex 已毒化，自动恢复");
            poisoned.into_inner()
        }
    }
}

/// 获取 RwLock 读锁，毒化时自动恢复
pub(crate) fn read_or_recover<'a, T>(
    rwlock: &'a std::sync::RwLock<T>,
    name: &str,
) -> std::sync::RwLockReadGuard<'a, T> {
    match rwlock.read() {
        Ok(g) => g,
        Err(poisoned) => {
            tracing::warn!("{name}: RwLock 读锁已毒化，自动恢复");
            poisoned.into_inner()
        }
    }
}

/// 获取 RwLock 写锁，毒化时自动恢复
pub(crate) fn write_or_recover<'a, T>(
    rwlock: &'a std::sync::RwLock<T>,
    name: &str,
) -> std::sync::RwLockWriteGuard<'a, T> {
    match rwlock.write() {
        Ok(g) => g,
        Err(poisoned) => {
            tracing::warn!("{name}: RwLock 写锁已毒化，自动恢复");
            poisoned.into_inner()
        }
    }
}
