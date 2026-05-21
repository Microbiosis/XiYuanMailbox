// fs.rs — 跨平台文件系统操作 (Rust stdlib, 零 shell 命令)
// 暴露为 ext.platform.fs.*

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::path::Path;

fn exists(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).exists()))
}

fn is_dir(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).is_dir()))
}

fn is_file(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).is_file()))
}

fn mkdir(_lua: &Lua, path: String) -> LuaResult<Value> {
    match std::fs::create_dir_all(&path) {
        Ok(()) => Ok(Value::Boolean(true)),
        Err(e) => Err(mlua::Error::external(format!("mkdir failed: {e}"))),
    }
}

fn remove(_lua: &Lua, path: String) -> LuaResult<Value> {
    let p = Path::new(&path);
    let result = if p.is_dir() {
        std::fs::remove_dir_all(p)
    } else {
        std::fs::remove_file(p)
    };
    match result {
        Ok(()) => Ok(Value::Boolean(true)),
        Err(e) => Err(mlua::Error::external(format!("remove failed: {e}"))),
    }
}

fn list_dir(lua: &Lua, path: String) -> LuaResult<Value> {
    let dir = std::fs::read_dir(&path)
        .map_err(|e| mlua::Error::external(format!("read_dir failed: {e}")))?;
    let tbl = lua.create_table()?;
    let mut i = 1i64;
    for entry in dir.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        tbl.set(i, name)?;
        i += 1;
    }
    Ok(Value::Table(tbl))
}

fn file_size(_lua: &Lua, path: String) -> LuaResult<Value> {
    match std::fs::metadata(&path) {
        Ok(meta) => Ok(Value::Integer(meta.len() as i64)),
        Err(_) => Ok(Value::Integer(0)),
    }
}

fn file_mtime(_lua: &Lua, path: String) -> LuaResult<Value> {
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

fn cwd(lua: &Lua, _: ()) -> LuaResult<Value> {
    match std::env::current_dir() {
        Ok(p) => Ok(Value::String(
            lua.create_string(p.to_string_lossy().into_owned())?,
        )),
        Err(e) => Err(mlua::Error::external(format!("cwd failed: {e}"))),
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("exists", lua.create_function(exists)?)?;
    m.set("is_dir", lua.create_function(is_dir)?)?;
    m.set("is_file", lua.create_function(is_file)?)?;
    m.set("mkdir", lua.create_function(mkdir)?)?;
    m.set("remove", lua.create_function(remove)?)?;
    m.set("list_dir", lua.create_function(list_dir)?)?;
    m.set("file_size", lua.create_function(file_size)?)?;
    m.set("file_mtime", lua.create_function(file_mtime)?)?;
    m.set("cwd", lua.create_function(cwd)?)?;
    Ok(m)
}
