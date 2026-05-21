// platform/mod.rs — 跨平台抽象模块组入口
// 将所有子模块注册到 ext.platform.{fs, path, dirs, system, desktop, env}

pub mod desktop;
pub mod dirs;
pub mod env;
pub mod fs;
pub mod path;
pub mod system;

use mlua::{Lua, Result as LuaResult, Table};

/// 将所有 platform 子模块注册到 Lua ext.platform 表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let platform = lua.create_table()?;
    platform.set("fs", fs::create_module(lua)?)?;
    platform.set("path", path::create_module(lua)?)?;
    platform.set("dirs", dirs::create_module(lua)?)?;
    platform.set("system", system::create_module(lua)?)?;
    platform.set("desktop", desktop::create_module(lua)?)?;
    platform.set("env", env::create_module(lua)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("platform", platform)?;
    lua.globals().set("ext", ext)?;

    Ok(())
}
