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
pub mod event_bus;
pub mod event_lua;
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
        .get::<Table>("package")?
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

    // ═══════════════════════════════════════════════════════
    // 占位 ext.mail_* / ext.account_* 函数
    // frb 代码生成后，这些会被 Lua 侧真实实现替换
    // ═══════════════════════════════════════════════════════
    register_mail_stubs(lua)?;

    // 事件总线 Lua 绑定（依赖 ext 表已存在）
    event_lua::register(lua)?;

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// VM 池 — 预创建 Lua VM，并行执行 Lua 代码
// ═══════════════════════════════════════════════════════════

use std::sync::Mutex;

/// 预初始化 VM 池 — acquire() 借出 VM，release() 归还
pub struct VmPool {
    pool: Mutex<Vec<Lua>>,
    pool_size: usize,
}

impl VmPool {
    /// 创建 N 个预初始化 Lua VM
    /// 每个 VM 独立注册模块 + 加载 ext_mail.lua 适配层
    pub fn new(pool_size: usize) -> LuaResult<Self> {
        let mut vms = Vec::with_capacity(pool_size);
        for i in 0..pool_size {
            let lua = Lua::new();
            register_modules(&lua)?;
            // 加载 ext_mail.lua（与 LuaHost 一致的初始化）
            match lua.load(include_str!("ext_mail.lua")).exec() {
                Ok(_) => tracing::debug!("VmPool[{}]: ext_mail.lua 已加载", i),
                Err(e) => tracing::debug!("VmPool[{}]: ext_mail.lua 加载失败（使用占位）: {}", i, e),
            }
            vms.push(lua);
        }

        tracing::info!("VmPool 已创建 {} 个预初始化 Lua VM", pool_size);

        Ok(Self {
            pool: Mutex::new(vms),
            pool_size,
        })
    }

    /// 从池中借出一个 Lua VM（阻塞直到有可用 VM）
    /// 池空时自动新建（容量弹性扩展）
    pub fn acquire(&self) -> LuaResult<VmHandle> {
        let mut pool = self.pool.lock().unwrap();
        if let Some(lua) = pool.pop() {
            tracing::debug!("VmPool: 借出 VM (剩余: {})", pool.len());
            return Ok(VmHandle {
                lua: Some(lua),
                pool: &self.pool,
            });
        }

        // 池空 — 新建 VM（弹性降级，不应频繁发生）
        tracing::warn!("VmPool: 池空，新建临时 VM（建议增大 pool_size）");
        let lua = Lua::new();
        register_modules(&lua)?;
        let _ = lua.load(include_str!("ext_mail.lua")).exec();
        Ok(VmHandle {
            lua: Some(lua),
            pool: &self.pool,
        })
    }

    /// 当前池中可用 VM 数量
    pub fn available(&self) -> usize {
        self.pool.lock().unwrap().len()
    }

    /// 总容量
    pub fn capacity(&self) -> usize {
        self.pool_size
    }
}

/// VM 句柄 — 借出的 VM，drop 时自动归还池
pub struct VmHandle<'a> {
    lua: Option<Lua>,
    pool: &'a Mutex<Vec<Lua>>,
}

impl<'a> VmHandle<'a> {
    /// 获取底层 Lua VM 引用
    pub fn lua(&self) -> &Lua {
        self.lua.as_ref().expect("VmHandle 已被释放")
    }
}

impl<'a> Drop for VmHandle<'a> {
    fn drop(&mut self) {
        if let Some(lua) = self.lua.take() {
            // 归还前做一次轻量 GC，清理临时对象
            let _: mlua::Result<()> = lua.load("collectgarbage('step', 10)").exec();
            let mut pool = self.pool.lock().unwrap();
            pool.push(lua);
            tracing::debug!("VmPool: 归还 VM (池中: {})", pool.len());
        }
    }
}

/// 标准单 VM 创建
pub fn new_lua() -> LuaResult<Lua> {
    let lua = Lua::new();
    register_modules(&lua)?;
    Ok(lua)
}

// ═══════════════════════════════════════════════════════════
// 占位 ext.mail_* 函数（api.rs 调用）
// ═══════════════════════════════════════════════════════════

fn register_mail_stubs(lua: &Lua) -> LuaResult<()> {
    let ext: Table = lua.globals().get("ext")?;

    // ext.mail_list(folder, limit, offset) → JSON array string
    ext.set("mail_list", lua.create_function(|_, (folder, limit, offset): (String, u32, u32)| {
        Ok(format!(r#"[{{"id":"stub-1-{}","message_id":null,"from":"stub@xiyuan.dev","to":"you@example.com","cc":null,"subject":"欢迎使用汐源邮箱 ({}:{}/{})","body":"EventBus 已就绪，等待 Lua 业务层接入。","date":"2026-05-08T10:00:00Z","is_read":false,"is_starred":true,"tags":["v3.4.0"],"attachments":[]}}]"#, folder, folder, offset, limit))
    })?)?;

    // ext.mail_get(mail_id) → JSON object string
    ext.set("mail_get", lua.create_function(|_, mail_id: String| {
        Ok(format!(r#"{{"id":"{}","message_id":null,"from":"stub@xiyuan.dev","to":"you@example.com","cc":null,"subject":"邮件详情: {}","body":"这是占位邮件正文。\n\nEventBus 架构已就绪。\nLua 业务层接入后将显示真实内容。","date":"2026-05-08T10:00:00Z","is_read":true,"is_starred":false,"tags":[],"attachments":[]}}"#, mail_id, mail_id))
    })?)?;

    // ext.mail_send(params_table) → JSON object string
    ext.set("mail_send", lua.create_function(|_, _params: Table| {
        Ok(r#"{"success":true,"message":"占位发送成功"}"#.to_string())
    })?)?;

    // ext.mail_delete(mail_id) → boolean string
    ext.set("mail_delete", lua.create_function(|_, _mail_id: String| {
        Ok("true".to_string())
    })?)?;

    // ext.mail_search(query) → JSON object string
    ext.set("mail_search", lua.create_function(|_, query: String| {
        Ok(format!(r#"{{"mails":[{{"id":"search-1","message_id":null,"from":"stub@xiyuan.dev","to":"you@example.com","cc":null,"subject":"搜索结果: {}","body":"搜索占位正文","date":"2026-05-08T10:00:00Z","is_read":false,"is_starred":false,"tags":[],"attachments":[]}}],"total":1}}"#, query))
    })?)?;

    // ext.account_info() → JSON object string
    ext.set("account_info", lua.create_function(|_, _: ()| {
        Ok(r#"{"name":"默认账户","email":"stub@xiyuan.dev","provider":"xiyuan","connected":true}"#.to_string())
    })?)?;

    Ok(())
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
