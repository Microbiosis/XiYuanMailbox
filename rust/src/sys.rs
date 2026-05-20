// sys.rs — 跨平台系统调用 (Rust stdlib, 零外部依赖)
// 替代 Lua 侧所有 io.popen/os.execute shell 命令
// 通过 ext.bindings.sys 暴露给 Lua

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::path::Path;

/// 文件大小 (跨平台: std::fs::metadata)
fn lua_file_size(_lua: &Lua, path: String) -> LuaResult<Value> {
    match std::fs::metadata(&path) {
        Ok(meta) => Ok(Value::Integer(meta.len() as i64)),
        Err(_) => Ok(Value::Integer(0)),
    }
}

/// 文件修改时间 (跨平台: UNIX_EPOCH 秒)
fn lua_file_mtime(_lua: &Lua, path: String) -> LuaResult<Value> {
    match std::fs::metadata(&path) {
        Ok(meta) => {
            let dur = meta
                .modified()
                .unwrap_or(std::time::SystemTime::UNIX_EPOCH)
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap_or_default();
            Ok(Value::Integer(dur.as_secs() as i64))
        }
        Err(_) => Ok(Value::Integer(0)),
    }
}

/// 检查路径是否存在
fn lua_exists(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).exists()))
}

/// 检查是否为目录
fn lua_is_dir(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).is_dir()))
}

/// 检查是否为文件
fn lua_is_file(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).is_file()))
}

/// 创建目录 (递归)
fn lua_mkdir(_lua: &Lua, path: String) -> LuaResult<Value> {
    match std::fs::create_dir_all(&path) {
        Ok(()) => Ok(Value::Boolean(true)),
        Err(e) => Err(mlua::Error::external(format!("mkdir: {e}"))),
    }
}

/// 删除文件或目录 (递归)
fn lua_remove(_lua: &Lua, path: String) -> LuaResult<Value> {
    let p = Path::new(&path);
    let result = if p.is_dir() {
        std::fs::remove_dir_all(p)
    } else {
        std::fs::remove_file(p)
    };
    match result {
        Ok(()) => Ok(Value::Boolean(true)),
        Err(e) => Err(mlua::Error::external(format!("remove: {e}"))),
    }
}

/// 列出目录内容
fn lua_list_dir(lua: &Lua, path: String) -> LuaResult<Value> {
    let dir = match std::fs::read_dir(&path) {
        Ok(d) => d,
        Err(e) => return Err(mlua::Error::external(format!("read_dir: {e}"))),
    };
    let tbl = lua.create_table()?;
    let mut i = 1;
    for entry in dir.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned().to_string();
        tbl.set(i, name)?;
        i += 1;
    }
    Ok(Value::Table(tbl))
}

/// 当前工作目录
fn lua_cwd(lua: &Lua, _: ()) -> LuaResult<Value> {
    match std::env::current_dir() {
        Ok(p) => Ok(Value::String(
            lua.create_string(&p.to_string_lossy().into_owned())?,
        )),
        Err(e) => Err(mlua::Error::external(format!("cwd: {e}"))),
    }
}

/// 主目录 (跨平台: 环境变量)
fn lua_home_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let home = std::env::var("HOME")
        .or_else(|_| std::env::var("USERPROFILE"))
        .unwrap_or_else(|_| ".".to_string());
    Ok(Value::String(lua.create_string(&home)?))
}

/// CPU 核心数
fn lua_cpu_count(_lua: &Lua, _: ()) -> LuaResult<Value> {
    let n = std::thread::available_parallelism()
        .map(|p| p.get() as i64)
        .unwrap_or(1);
    Ok(Value::Integer(n))
}

/// OS 名称
fn lua_os_name(lua: &Lua, _: ()) -> LuaResult<Value> {
    let name = std::env::consts::OS; // "linux" | "macos" | "windows" | "android"
    Ok(Value::String(lua.create_string(name)?))
}

/// 环境变量
fn lua_env(lua: &Lua, name: String) -> LuaResult<Value> {
    match std::env::var(&name) {
        Ok(val) => Ok(Value::String(lua.create_string(&val)?)),
        Err(_) => Ok(Value::Nil),
    }
}

/// 临时目录
fn lua_temp_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let dir = std::env::temp_dir();
    Ok(Value::String(
        lua.create_string(&dir.to_string_lossy().into_owned())?,
    ))
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;

    m.set("file_size", lua.create_function(lua_file_size)?)?;
    m.set("file_mtime", lua.create_function(lua_file_mtime)?)?;
    m.set("exists", lua.create_function(lua_exists)?)?;
    m.set("is_dir", lua.create_function(lua_is_dir)?)?;
    m.set("is_file", lua.create_function(lua_is_file)?)?;
    m.set("mkdir", lua.create_function(lua_mkdir)?)?;
    m.set("remove", lua.create_function(lua_remove)?)?;
    m.set("list_dir", lua.create_function(lua_list_dir)?)?;
    m.set("cwd", lua.create_function(lua_cwd)?)?;
    m.set("home_dir", lua.create_function(lua_home_dir)?)?;
    m.set("cpu_count", lua.create_function(lua_cpu_count)?)?;
    m.set("os_name", lua.create_function(lua_os_name)?)?;
    m.set("env", lua.create_function(lua_env)?)?;
    m.set("temp_dir", lua.create_function(lua_temp_dir)?)?;

    Ok(m)
}
