// mime/mod.rs — MIME 模块组入口
// 将所有子模块注册到 ext.mime.{encode 函数, parse 函数, build 函数}

pub mod build;
pub mod encode;
pub mod parse;

use mlua::{Lua, Result as LuaResult, Table};

/// 注册 ext.mime 子表（与 ext.platform / ext.socket 模式一致）
pub fn register(lua: &Lua) -> LuaResult<()> {
    let mime = lua.create_table()?;
    merge_table(lua, &mime, &encode::create_module(lua)?)?;
    merge_table(lua, &mime, &parse::create_module(lua)?)?;
    merge_table(lua, &mime, &build::create_module(lua)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("mime", mime)?;
    lua.globals().set("ext", ext)?;

    Ok(())
}

fn merge_table(_lua: &Lua, target: &Table, source: &Table) -> LuaResult<()> {
    for pair in source.pairs::<String, mlua::Value>() {
        let (key, value) = pair?;
        target.set(key, value)?;
    }
    Ok(())
}
