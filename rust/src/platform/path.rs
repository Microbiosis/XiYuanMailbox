// path.rs — 跨平台路径操作 (统一正斜杠语义, 与 Lua 原版行为一致)
// 暴露为 ext.platform.path.*

use mlua::{Lua, Result as LuaResult, Table, Value, Variadic};

/// 规范化路径: 反斜杠→正斜杠, 去重, 去尾斜杠(根目录除外)
fn normalize(_lua: &Lua, path: String) -> LuaResult<Value> {
    let mut result = path.replace('\\', "/");
    while result.contains("//") {
        result = result.replace("//", "/");
    }
    if result != "/" {
        result = result.trim_end_matches('/').to_string();
    }
    Ok(Value::String(_lua.create_string(&result)?))
}

/// 拼接路径: 使用当前平台分隔符
fn join(_lua: &Lua, parts: Variadic<String>) -> LuaResult<Value> {
    let sep = std::path::MAIN_SEPARATOR.to_string();
    let mut result = String::new();
    for (i, part) in parts.iter().enumerate() {
        if part.is_empty() {
            continue;
        }
        let cleaned = part.replace(['\\', '/'], "/");
        if i == 0 {
            result = cleaned;
        } else {
            let cleaned = cleaned.trim_start_matches('/');
            if !result.ends_with('/') && !result.ends_with('\\') {
                result.push_str(&sep);
            }
            result.push_str(cleaned);
        }
    }
    Ok(Value::String(_lua.create_string(&result)?))
}

/// 目录部分 (等价 dirname)
fn dirname(_lua: &Lua, path: String) -> LuaResult<Value> {
    let normalized = path.replace('\\', "/");
    let normalized = normalized.trim_end_matches('/');
    match normalized.rfind('/') {
        Some(0) => Ok(Value::String(_lua.create_string("/")?)),
        Some(pos) => Ok(Value::String(_lua.create_string(&normalized[..pos])?)),
        None => Ok(Value::String(_lua.create_string(".")?)),
    }
}

/// 文件名部分 (等价 basename)
fn basename(_lua: &Lua, path: String) -> LuaResult<Value> {
    let normalized = path.replace('\\', "/");
    let normalized = normalized.trim_end_matches('/');
    match normalized.rfind('/') {
        Some(pos) => Ok(Value::String(
            _lua.create_string(&normalized[pos + 1..])?,
        )),
        None => Ok(Value::String(_lua.create_string(&normalized)?)),
    }
}

/// 扩展名 (不含点)
fn extension(_lua: &Lua, path: String) -> LuaResult<Value> {
    let file = match path.replace('\\', "/").trim_end_matches('/').rfind('/') {
        Some(pos) => path[pos + 1..].to_string(),
        None => path,
    };
    match file.rfind('.') {
        Some(pos) => Ok(Value::String(_lua.create_string(&file[pos + 1..])?)),
        None => Ok(Value::String(_lua.create_string("")?)),
    }
}

/// 当前平台路径分隔符
fn path_sep(lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::String(
        lua.create_string(std::path::MAIN_SEPARATOR.to_string())?,
    ))
}

/// 当前平台行尾符
fn eol(lua: &Lua, _: ()) -> LuaResult<Value> {
    #[cfg(target_os = "windows")]
    {
        Ok(Value::String(lua.create_string("\r\n")?))
    }
    #[cfg(not(target_os = "windows"))]
    {
        Ok(Value::String(lua.create_string("\n")?))
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("normalize", lua.create_function(normalize)?)?;
    m.set("join", lua.create_function(join)?)?;
    m.set("dirname", lua.create_function(dirname)?)?;
    m.set("basename", lua.create_function(basename)?)?;
    m.set("extension", lua.create_function(extension)?)?;
    m.set("sep", lua.create_function(path_sep)?)?;
    m.set("eol", lua.create_function(eol)?)?;
    Ok(m)
}
