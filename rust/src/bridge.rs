// bridge.rs — Flutter ↔ Rust FFI 桥接
//
// 暴露 C ABI 函数供 Flutter FFI 调用。
// 数据格式: JSON 字符串 (免代码生成，跨语言类型安全)。

use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use serde_json::{json, Value};

use crate::LUA_VM;

/// Flutter → Rust 统一入口
/// 参数: JSON {"method": "mail.list", "args": {...}}
/// 返回: JSON {"result": {...}} 或 {"error": "..."}
#[no_mangle]
pub extern "C" fn xiyuan_bridge_call(args_ptr: *const c_char) -> *mut c_char {
    let args_str = unsafe {
        if args_ptr.is_null() {
            return to_c_string(&json!({"error": "null args"}));
        }
        CStr::from_ptr(args_ptr).to_string_lossy().into_owned()
    };

    let request: Value = match serde_json::from_str(&args_str) {
        Ok(v) => v,
        Err(e) => return to_c_string(&json!({"error": format!("invalid JSON: {}", e)})),
    };

    let method = request["method"].as_str().unwrap_or("");
    let args = &request["args"];

    let result = match method {
        "init"     => handle_init(),
        "mail.list"   => handle_mail_list(args),
        "mail.get"    => handle_mail_get(args),
        "mail.send"   => handle_mail_send(args),
        "mail.delete" => handle_mail_delete(args),
        "mail.search" => handle_mail_search(args),
        "account.info" => handle_account_info(),
        _ => Err(format!("unknown method: {}", method)),
    };

    match result {
        Ok(value) => to_c_string(&json!({"result": value})),
        Err(e)    => to_c_string(&json!({"error": e})),
    }
}

fn to_c_string(value: &Value) -> *mut c_char {
    let s = CString::new(value.to_string()).unwrap_or_default();
    s.into_raw()
}

// ── 方法处理器 ──

fn handle_init() -> Result<Value, String> {
    Ok(json!({"status": "ok", "version": "3.4.0", "codename": "Coral"}))
}

fn handle_mail_list(args: &Value) -> Result<Value, String> {
    let folder = args["folder"].as_str().unwrap_or("INBOX");
    let _limit = args["limit"].as_u64().unwrap_or(50);
    let _offset = args["offset"].as_u64().unwrap_or(0);

    // 通过 Lua VM 调用 ext.mail.list(folder, limit, offset)
    call_lua(&format!(
        "return ext.mail_list('{}', {}, {})",
        folder, _limit, _offset
    ))
}

fn handle_mail_get(args: &Value) -> Result<Value, String> {
    let id = args["id"].as_str().ok_or("missing id")?;
    call_lua(&format!("return ext.mail_get('{}')", id))
}

fn handle_mail_send(args: &Value) -> Result<Value, String> {
    let mail = serde_json::to_string(args).map_err(|e| e.to_string())?;
    call_lua(&format!("return ext.mail_send({})", mail))
}

fn handle_mail_delete(args: &Value) -> Result<Value, String> {
    let id = args["id"].as_str().ok_or("missing id")?;
    call_lua(&format!("return ext.mail_delete('{}')", id))
}

fn handle_mail_search(args: &Value) -> Result<Value, String> {
    let query = args["query"].as_str().ok_or("missing query")?;
    call_lua(&format!("return ext.mail_search('{}')", query))
}

fn handle_account_info() -> Result<Value, String> {
    call_lua("return ext.account_info()")
}

// ── Lua 调用 ──

static LUA_VM: std::sync::OnceLock<mlua::Lua> = std::sync::OnceLock::new();

fn call_lua(script: &str) -> Result<Value, String> {
    let lua = LUA_VM.get_or_init(|| {
        let lua = mlua::Lua::new();
        crate::register_modules(&lua).ok();
        lua
    });

    let result: mlua::Value = lua.load(script).eval()
        .map_err(|e| format!("Lua error: {}", e))?;

    // mlua Value → serde_json Value
    mlua_to_json(lua, &result)
}

fn mlua_to_json(lua: &mlua::Lua, value: &mlua::Value) -> Result<Value, String> {
    Ok(match value {
        mlua::Value::Nil => Value::Null,
        mlua::Value::Boolean(b) => Value::Bool(*b),
        mlua::Value::Integer(i) => json!(*i),
        mlua::Value::Number(n) => json!(*n),
        mlua::Value::String(s) => Value::String(s.to_str().unwrap_or("").to_string()),
        mlua::Value::Table(t) => {
            let mut arr = Vec::new();
            let mut obj = serde_json::Map::new();
            let mut is_arr = true;
            for i in 1u32.. {
                let v: Option<mlua::Value> = t.get(i).ok();
                match v {
                    Some(v) => arr.push(mlua_to_json(lua, &v)?),
                    None => break,
                }
            }
            if !arr.is_empty() {
                Value::Array(arr)
            } else {
                for pair in t.pairs::<mlua::Value, mlua::Value>() {
                    if let Ok((k, v)) = pair {
                        let key = match k {
                            mlua::Value::String(s) => s.to_str().unwrap_or("").to_string(),
                            mlua::Value::Integer(i) => i.to_string(),
                            _ => continue,
                        };
                        obj.insert(key, mlua_to_json(lua, &v)?);
                    }
                }
                Value::Object(obj)
            }
        }
        _ => Value::Null,
    })
}
