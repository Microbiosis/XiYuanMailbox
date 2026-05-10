// json.rs — JSON 模块
// 使用 serde_json，通过 mlua Table 直接交互。create_module 模式。

use mlua::{Lua, Result as LuaResult, Table, Value};

/// 创建并返回 JSON 模块表
pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 5)?;

    m.set(
        "parse",
        lua.create_function(|lua, s: String| {
            let parsed: serde_json::Value = serde_json::from_str(&s)
                .map_err(|e| mlua::Error::external(format!("parse error: {}", e)))?;
            serde_to_lua(lua, &parsed)
        })?,
    )?;

    m.set(
        "stringify",
        lua.create_function(|lua, value: Value| {
            let json_val = lua_to_serde(lua, &value)?;
            serde_json::to_string(&json_val)
                .map_err(|e| mlua::Error::external(format!("stringify error: {}", e)))
        })?,
    )?;

    m.set(
        "encode",
        lua.create_function(|lua, value: Value| {
            serde_json::to_string(&lua_to_serde(lua, &value)?)
                .map_err(|e| mlua::Error::external(format!("encode error: {}", e)))
        })?,
    )?;

    m.set(
        "validate",
        lua.create_function(|_, s: String| {
            Ok(serde_json::from_str::<serde_json::Value>(&s).is_ok())
        })?,
    )?;

    Ok(m)
}

// ── 转换：Lua → serde_json ──

#[allow(clippy::only_used_in_recursion)]
fn lua_to_serde(lua: &Lua, value: &Value) -> LuaResult<serde_json::Value> {
    Ok(match value {
        Value::Nil => serde_json::Value::Null,
        Value::Boolean(b) => serde_json::Value::Bool(*b),
        Value::Integer(i) => (*i).into(),
        Value::Number(n) => serde_json::Number::from_f64(*n)
            .map(serde_json::Value::Number)
            .unwrap_or(serde_json::Value::Null),
        Value::String(s) => serde_json::Value::String(s.to_string_lossy().to_string()),
        Value::Table(t) => {
            if is_array(t)? {
                let len = t.raw_len();
                let mut arr = Vec::with_capacity(len);
                for i in 1..=len {
                    arr.push(lua_to_serde(lua, &t.raw_get(i)?)?);
                }
                serde_json::Value::Array(arr)
            } else {
                let mut map = serde_json::Map::new();
                for pair in t.pairs::<Value, Value>() {
                    let (k, v) = pair?;
                    let key = match &k {
                        Value::String(s) => s.to_string_lossy().to_string(),
                        Value::Integer(i) => i.to_string(),
                        _ => continue,
                    };
                    map.insert(key, lua_to_serde(lua, &v)?);
                }
                serde_json::Value::Object(map)
            }
        }
        _ => serde_json::Value::Null,
    })
}

// ── 转换：serde_json → Lua ──
// 预分配表容量，避免渐进式 rehash

fn serde_to_lua(lua: &Lua, value: &serde_json::Value) -> LuaResult<Value> {
    Ok(match value {
        serde_json::Value::Null => Value::Nil,
        serde_json::Value::Bool(b) => Value::Boolean(*b),
        serde_json::Value::Number(n) => {
            if let Some(i) = n.as_i64() {
                Value::Integer(i)
            } else if let Some(f) = n.as_f64() {
                Value::Number(f)
            } else {
                Value::Nil
            }
        }
        serde_json::Value::String(s) => Value::String(lua.create_string(s)?),
        serde_json::Value::Array(arr) => {
            let t = lua.create_table_with_capacity(arr.len(), 0)?;
            for (i, v) in arr.iter().enumerate() {
                t.raw_set(i + 1, serde_to_lua(lua, v)?)?;
            }
            Value::Table(t)
        }
        serde_json::Value::Object(obj) => {
            let t = lua.create_table_with_capacity(0, obj.len())?;
            for (k, v) in obj {
                t.set(k.as_str(), serde_to_lua(lua, v)?)?;
            }
            Value::Table(t)
        }
    })
}

fn is_array(t: &Table) -> LuaResult<bool> {
    if t.raw_len() == 0 {
        return Ok(false);
    }
    t.contains_key(1)
}
