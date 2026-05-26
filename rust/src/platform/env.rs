// env.rs — 环境变量读写
// 暴露为 ext.platform.env.*
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Table, Value};

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn env_get(name: &str) -> Option<String> {
    std::env::var(name).ok()
}

/// SAFETY: 单线程 Lua 调用，无并发竞争
pub fn env_set(name: &str, value: &str) {
    unsafe { std::env::set_var(name, value) };
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("get", lua.create_function(|lua, name: String| -> LuaResult<Value> {
        match env_get(&name) {
            Some(val) => Ok(Value::String(lua.create_string(&val)?)),
            None => Ok(Value::Nil),
        }
    })?)?;
    m.set("set", lua.create_function(|_, (name, value): (String, String)| {
        env_set(&name, &value);
        Ok(true)
    })?)?;
    Ok(m)
}
