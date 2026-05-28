// env.rs — 环境变量读写
// 纯 Rust 环境变量读写。

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn env_get(name: &str) -> Option<String> {
    std::env::var(name).ok()
}

/// SAFETY: 单线程调用，无并发竞争
pub fn env_set(name: &str, value: &str) {
    unsafe { std::env::set_var(name, value) };
}
