mod frb_generated; /* AUTO INJECTED BY flutter_rust_bridge. This line may not be accurate, and you can change it according to your needs. */
// xiyuan-core — Rust 宿主机运行时
//
// 架构原则（v4，无向后兼容包袱）：
//   - 不再缓存/复用 Lua VM。每次请求创建新 VM，用完即弃。
//     创建开销 < 3ms（模块全在二进制内，无文件 I/O），
//     换来零状态泄漏的绝对保证。
//   - 所有 Rust 暴露给 Lua 的函数必须有超时。
//   - 数据库写入单线程化，读取走连接池。

pub mod ai;
pub mod api;
pub mod bayes;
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
pub mod manifest;
pub mod plugin_loader;
pub mod socket;
pub mod string;
pub mod tls;
pub mod feed;
pub mod vault;
pub mod vm_pool;
pub mod watchdog;
pub mod webdav;

use mlua::{Lua, Result as LuaResult, Table};
use tracing::debug;

// ═══════════════════════════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════════════════════════

/// 将 Rust 原生模块注入 Lua VM 的 package.preloaded
pub fn register_modules(lua: &Lua) -> LuaResult<()> {
    // ext 全局表
    let ext = lua.create_table_with_capacity(0, 8)?;
    ext.set("is_available", lua.create_function(|_, name: String| {
        Ok(matches!(name.as_str(), "socket" | "hash" | "json" | "tls" | "bayes" | "vault" | "webdav" | "feed" | "ai"))
    })?)?;

    // 注册各模块到 ext 表（直接可访问）
    ext.set("socket", socket::create_module(lua)?)?;
    ext.set("hash",   hash::create_module(lua)?)?;
    ext.set("json",   json::create_module(lua)?)?;
    ext.set("tls",    tls::create_module(lua)?)?;
    ext.set("bayes",  bayes::create_module(lua)?)?;
    ext.set("vault",  vault::create_module(lua)?)?;
    ext.set("webdav", webdav::create_module(lua)?)?;
    ext.set("feed",   feed::create_module(lua)?)?;
    ext.set("ai",     ai::create_module(lua)?)?;

    lua.globals().set("ext", ext)?;

    // 通过 Lua 代码注册 preloaded + loaded（绕过 mlua Table 引用问题）
    lua.load(r#"
        local preload = package.preloaded or {}
        package.preloaded = preload
        local loaded = package.loaded or {}
        package.loaded = loaded
        -- 同时注册 preloaded（require 首次加载用）和 loaded（require 缓存查找）
        local function reg(name, mod)
            preload["ext.bindings." .. name] = function() return mod end
            loaded["ext.bindings." .. name] = mod
        end
        reg("socket",  ext.socket)
        reg("hash",    ext.hash)
        reg("json",    ext.json)
        reg("tls",     ext.tls)
        reg("bayes",   ext.bayes)
        reg("vault",   ext.vault)
        reg("webdav",  ext.webdav)
        reg("feed",    ext.feed)
        reg("ai",      ext.ai)
    "#).exec()?;

    // 事件总线 Lua 绑定
    event_lua::register(lua)?;

    // 占位 mail_* 函数（Lua 业务层接入后覆盖）
    register_mail_stubs(lua)?;

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 瞬态 VM
// ═══════════════════════════════════════════════════════════

/// 创建全新的 Lua VM，注册所有原生模块
/// 每次调用都是干净的新 VM，零状态泄漏
pub fn new_vm() -> LuaResult<Lua> {
    let lua = Lua::new();

    // GC 设置为增量模式
    lua.load(r#"
        pcall(collectgarbage, "param", "mode", "incremental")
        pcall(collectgarbage, "param", "stepmul", 300)
        pcall(collectgarbage, "param", "pause", 110)
    "#).exec().ok();

    register_modules(&lua)?;

    // 加载 ext_mail.lua 适配层
    match lua.load(include_str!("ext_mail.lua")).exec() {
        Ok(_) => debug!("ext_mail.lua 已加载"),
        Err(e) => debug!("ext_mail.lua 加载失败（使用占位）: {e}"),
    }

    Ok(lua)
}

// ═══════════════════════════════════════════════════════════
// 占位函数（Lua 业务层接入前使用）
// ═══════════════════════════════════════════════════════════

fn register_mail_stubs(lua: &Lua) -> LuaResult<()> {
    let ext: Table = lua.globals().get("ext")?;

    ext.set("mail_list", lua.create_function(|_, (folder, limit, offset): (String, u32, u32)| {
        Ok(format!(
            r#"[{{"id":"stub-1-{folder}","message_id":null,"from":"stub@xiyan.dev","to":"you@example.com","cc":null,"subject":"欢迎使用汐源邮箱 ({folder}:{offset}/{limit})","body":"EventBus 已就绪，等待 Lua 业务层接入。","date":"2026-05-09T10:00:00Z","is_read":false,"is_starred":true,"tags":["v3.4.0"],"attachments":[]}}]"#
        ))
    })?)?;

    ext.set("mail_get", lua.create_function(|_, mail_id: String| {
        Ok(format!(
            r#"{{"id":"{mail_id}","message_id":null,"from":"stub@xiyan.dev","to":"you@example.com","cc":null,"subject":"邮件详情: {mail_id}","body":"占位邮件正文。\n\nEventBus 架构已就绪。\nLua 业务层接入后将显示真实内容。","date":"2026-05-09T10:00:00Z","is_read":true,"is_starred":false,"tags":[],"attachments":[]}}"#
        ))
    })?)?;

    ext.set("mail_send", lua.create_function(|_, _params: Table| {
        Ok(r#"{"success":true,"message":"占位发送成功"}"#.to_string())
    })?)?;

    ext.set("mail_delete", lua.create_function(|_, _mail_id: String| {
        Ok("true".to_string())
    })?)?;

    ext.set("mail_search", lua.create_function(|_, query: String| {
        Ok(format!(
            r#"{{"mails":[{{"id":"search-1","message_id":null,"from":"stub@xiyan.dev","to":"you@example.com","cc":null,"subject":"搜索结果: {query}","body":"搜索占位正文","date":"2026-05-09T10:00:00Z","is_read":false,"is_starred":false,"tags":[],"attachments":[]}}],"total":1}}"#
        ))
    })?)?;

    ext.set("mail_toggle_star", lua.create_function(|_, _mail_id: String| {
        Ok("true".to_string())
    })?)?;

    ext.set("mail_toggle_read", lua.create_function(|_, _mail_id: String| {
        Ok("true".to_string())
    })?)?;

    ext.set("account_info", lua.create_function(|_, _: ()| {
        Ok(r#"{"name":"默认账户","email":"stub@xiyan.dev","provider":"xiyuan","connected":true}"#.to_string())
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
    fn fresh_vm_no_state_leak() {
        let vm1 = new_vm().unwrap();
        // 在 vm1 的 _G 中写入脏数据
        vm1.load("_DIRTY = 'yes'").exec().unwrap();
        drop(vm1);

        // vm2 是全新的 VM，不应有任何 vm1 的残留
        let vm2 = new_vm().unwrap();
        let dirty: Option<String> = vm2.globals().get("_DIRTY").ok();
        assert!(dirty.is_none());
    }

    #[test]
    fn require_bindings() {
        let lua = Lua::new();
        crate::register_modules(&lua).unwrap();

        // Lua 5.5 require 需 package.loaded 中有条目才能找到 preloaded 模块
        let json: Table = lua.load("return require('ext.bindings.json')").eval().unwrap();
        assert!(json.contains_key("parse").unwrap());
        assert!(json.contains_key("parse").unwrap());
    }

    #[test]
    fn ext_direct_access() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.json ~= nil)").exec().unwrap();
    }

    #[test]
    fn is_available() {
        let lua = new_vm().unwrap();
        let r: bool = lua.load("return ext.is_available('socket')").eval().unwrap();
        assert!(r);
    }
}
