// env.rs — 环境变量读写
// 暴露为 ext.platform.env.*

use mlua::{Lua, Result as LuaResult, Table, Value};

fn get(lua: &Lua, name: String) -> LuaResult<Value> {
    match std::env::var(&name) {
        Ok(val) => Ok(Value::String(lua.create_string(&val)?)),
        Err(_) => Ok(Value::Nil),
    }
}

fn set(_lua: &Lua, (name, value): (String, String)) -> LuaResult<Value> {
    // SAFETY: 单线程 Lua 调用，无并发竞争
    unsafe { std::env::set_var(&name, &value) };
    Ok(Value::Boolean(true))
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("get", lua.create_function(get)?)?;
    m.set("set", lua.create_function(set)?)?;
    Ok(m)
}
