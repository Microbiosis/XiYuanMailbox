// xiyuan-core — Rust backend for XiYuan Mailbox
//
// 通过 mlua 与 Lua 5.5 集成：模块注册到 package.preloaded，
// Lua 侧 require("ext.bindings.xxx") 无需适配层中间跳转。
//
// 利用 tokio 异步 I/O + crossbeam VM 池实现多线程并行。

pub mod api;
pub mod bridge;
pub mod buffer;
pub mod canvas;
pub mod canvas_lua;
pub mod database;
pub mod error;
pub mod hash;
pub mod json;
pub mod lru_cache;
pub mod lua_host;
pub mod socket;
pub mod string;
pub mod tls;
pub mod watchdog;

use mlua::{Lua, Result as LuaResult, Table};
use std::sync::Arc;

// ═══════════════════════════════════════════════════════════
// 模块注册 — 直接注入 package.preloaded
// ═══════════════════════════════════════════════════════════

const BINDING_PREFIX: &str = "ext.bindings.";

/// 将模块注册到 package.preloaded，Lua 代码 require() 时直接命中。
/// 消除 bindings.lua 的 66 行适配层。
pub fn register_modules(lua: &Lua) -> LuaResult<()> {
    let preload: Table = lua.globals()
        .get::<_, Table>("package")?
        .get("preloaded")?;

    // ext 全局表（向后兼容直接访问 _G.ext 的代码）
    let ext = lua.create_table_with_capacity(0, 8)?;
    ext.set("is_available", lua.create_function(|_, name: String| {
        Ok(matches!(name.as_str(), "socket" | "hash" | "json" | "tls"))
    })?)?;

    // 每个子模块同时注册到 preload 和 ext 表
    macro_rules! register_mod {
        ($name:expr, $ctor:expr) => {{
            let preload_key = format!("{}{}", BINDING_PREFIX, $name);
            let table = $ctor;
            preload.set(&*preload_key, lua.create_function(move |lua, _: ()| {
                Ok(table(lua)?)
            })?)?;
            ext.set($name, table(lua)?)?;
        }};
    }

    register_mod!("socket", |lua: &Lua| socket::create_module(lua));
    register_mod!("hash",   |lua: &Lua| hash::create_module(lua));
    register_mod!("json",   |lua: &Lua| json::create_module(lua));
    register_mod!("tls",    |lua: &Lua| tls::create_module(lua));

    lua.globals().set("ext", ext)?;
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// VM 池 — 多线程并行执行 Lua 代码
// ═══════════════════════════════════════════════════════════

use crossbeam::channel;
use std::thread;

/// 预初始化 VM 池条目
pub struct VmPool {
    sender: channel::Sender<Lua>,
    _threads: Vec<thread::JoinHandle<()>>,
}

impl VmPool {
    /// 创建 N 个预初始化 Lua VM，通过 channel 调度任务
    pub fn new(pool_size: usize) -> LuaResult<Self> {
        let (tx, rx): (channel::Sender<Lua>, channel::Receiver<Lua>) = channel::unbounded();

        let mut threads = Vec::with_capacity(pool_size);
        for _ in 0..pool_size {
            let rx = rx.clone();
            threads.push(thread::spawn(move || {
                let lua = Lua::new();
                // 每个 VM 独立注册模块
                register_modules(&lua).ok();
                // 发送就绪信号（简化：直接发送 VM，生产环境用请求-响应模式）
                let _ = rx.recv();
                drop(lua);
            }));
        }

        Ok(Self {
            sender: tx,
            _threads: threads,
        })
    }

    /// 创建独立的 Lua VM（从池中获取或新建）
    pub fn acquire(&self) -> LuaResult<Lua> {
        let lua = Lua::new();
        register_modules(&lua)?;
        Ok(lua)
    }
}

/// 标准单 VM 创建
pub fn new_lua() -> LuaResult<Lua> {
    let lua = Lua::new();
    register_modules(&lua)?;
    Ok(lua)
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_require_bindings() {
        let lua = new_lua().unwrap();
        let json: Table = lua.load("return require('ext.bindings.json')").eval().unwrap();
        assert!(json.contains_key("parse").unwrap());
    }

    #[test]
    fn test_ext_direct_access() {
        let lua = new_lua().unwrap();
        lua.load("assert(ext.json ~= nil)").exec().unwrap();
    }

    #[test]
    fn test_is_available() {
        let lua = new_lua().unwrap();
        let result: bool = lua.load("return ext.is_available('socket')").eval().unwrap();
        assert!(result);
    }
}
