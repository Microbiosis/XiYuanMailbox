mod frb_generated; /* AUTO INJECTED BY flutter_rust_bridge. */
// xiyuan-core — Rust 宿主机运行时
//
// 架构原则（v5）：
//   - API 调用: 直通轨 Rust 直调（Flutter API 已全部迁移）。
//   - 主会话: main.rs — 纯 Rust 模式。
//   - 数据库: Write Actor 模式 — 写操作经 mpsc channel 串行化，读操作通过 Arc<Database> MVCC 事务。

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
pub mod export;
pub mod event_bus;
pub mod feed;
pub mod hash;
pub mod import;
pub mod json;
pub mod log;
pub mod lru_cache;
pub mod mail;
pub mod maildir;
pub mod manifest;
pub mod mbox;
pub mod mime;
pub mod offline;
pub mod pgp;
pub mod platform;
pub mod plugin_loader;
pub mod plugin_registry;
pub mod protocol;
pub mod rule;
pub mod socket;
pub mod spell;
pub mod storage;
pub mod string;
pub mod template;
pub mod tls;
pub mod vault;
pub mod watchdog;
pub mod wasm;
pub mod webdav;

use rand08::rngs::OsRng;
use rand08::RngCore;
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
