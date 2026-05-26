// fs.rs — 跨平台文件系统操作 (Rust stdlib, 零 shell 命令)
// 暴露为 ext.platform.fs.*
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::path::Path;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn fs_exists(path: &str) -> bool {
    Path::new(path).exists()
}

pub fn fs_is_dir(path: &str) -> bool {
    Path::new(path).is_dir()
}

pub fn fs_is_file(path: &str) -> bool {
    Path::new(path).is_file()
}

pub fn fs_mkdir(path: &str) -> Result<(), String> {
    std::fs::create_dir_all(path).map_err(|e| format!("mkdir failed: {e}"))
}

pub fn fs_remove(path: &str) -> Result<(), String> {
    let p = Path::new(path);
    if p.is_dir() {
        std::fs::remove_dir_all(p)
    } else {
        std::fs::remove_file(p)
    }
    .map_err(|e| format!("remove failed: {e}"))
}

pub fn fs_list_dir(path: &str) -> Result<Vec<String>, String> {
    let dir = std::fs::read_dir(path).map_err(|e| format!("read_dir failed: {e}"))?;
    Ok(dir.flatten().map(|e| e.file_name().to_string_lossy().into_owned()).collect())
}

pub fn fs_file_size(path: &str) -> i64 {
    std::fs::metadata(path).map(|m| m.len() as i64).unwrap_or(0)
}

pub fn fs_file_mtime(path: &str) -> i64 {
    std::fs::metadata(path)
        .and_then(|m| m.modified())
        .map(|t| t.duration_since(std::time::UNIX_EPOCH).unwrap_or_default().as_secs() as i64)
        .unwrap_or(0)
}

pub fn fs_cwd() -> Result<String, String> {
    std::env::current_dir()
        .map(|p| p.to_string_lossy().into_owned())
        .map_err(|e| format!("cwd failed: {e}"))
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("exists", lua.create_function(|_, path: String| Ok(fs_exists(&path)))?)?;
    m.set("is_dir", lua.create_function(|_, path: String| Ok(fs_is_dir(&path)))?)?;
    m.set("is_file", lua.create_function(|_, path: String| Ok(fs_is_file(&path)))?)?;
    m.set("mkdir", lua.create_function(|_, path: String| fs_mkdir(&path).map_err(mlua::Error::external))?)?;
    m.set("remove", lua.create_function(|_, path: String| fs_remove(&path).map_err(mlua::Error::external))?)?;
    m.set("list_dir", lua.create_function(|lua, path: String| -> LuaResult<Value> {
        match fs_list_dir(&path) {
            Ok(names) => {
                let tbl = lua.create_table()?;
                for (i, name) in names.iter().enumerate() {
                    tbl.set(i as i64 + 1, name.as_str())?;
                }
                Ok(Value::Table(tbl))
            }
            Err(e) => Err(mlua::Error::external(e)),
        }
    })?)?;
    m.set("file_size", lua.create_function(|_, path: String| Ok(fs_file_size(&path)))?)?;
    m.set("file_mtime", lua.create_function(|_, path: String| Ok(fs_file_mtime(&path)))?)?;
    m.set("cwd", lua.create_function(|lua, (): ()| -> LuaResult<Value> {
        match fs_cwd() {
            Ok(s) => Ok(Value::String(lua.create_string(&s)?)),
            Err(e) => Err(mlua::Error::external(e)),
        }
    })?)?;
    Ok(m)
}
