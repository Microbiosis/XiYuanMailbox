// bridge.rs — Flutter ↔ Rust C FFI 桥接（兼容旧版 FFI，主路径为 api.rs frb）
//
// 暴露 C ABI 函数供非 frb 客户端调用。
// 数据格式: JSON 字符串。
//
// V3.4.1: 改用 VmPool 瞬态 VM + mlua 参数传递（防注入），与 api.rs 保持一致。

use mlua::Table;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use serde_json::{json, Value};

/// Flutter → Rust 统一入口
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

// ── 方法处理器（安全：参数通过 mlua 传递，无脚本拼接）──

fn handle_init() -> Result<Value, String> {
    Ok(json!({"status": "ok", "version": "3.4.0", "codename": "Coral"}))
}

fn handle_mail_list(args: &Value) -> Result<Value, String> {
    let folder = args["folder"].as_str().unwrap_or("INBOX");
    let limit = args["limit"].as_u64().unwrap_or(50) as u32;
    let offset = args["offset"].as_u64().unwrap_or(0) as u32;

    with_vm_ffi(|lua| {
        let ext: Table = lua.globals().get("ext")?;
        let func: mlua::Function = ext.get("mail_list")?;
        let result: mlua::Value = func.call((folder, limit, offset))?;
        mlua_value_to_json(&result)
    })
}

fn handle_mail_get(args: &Value) -> Result<Value, String> {
    let id = args["id"].as_str().ok_or("missing id")?;

    with_vm_ffi(|lua| {
        let ext: Table = lua.globals().get("ext")?;
        let func: mlua::Function = ext.get("mail_get")?;
        let result: mlua::Value = func.call(id)?;
        mlua_value_to_json(&result)
    })
}

fn handle_mail_send(args: &Value) -> Result<Value, String> {
    with_vm_ffi(|lua| {
        let ext: Table = lua.globals().get("ext")?;
        let func: mlua::Function = ext.get("mail_send")?;

        let params = lua.create_table()?;
        if let Some(to) = args["to"].as_str() { params.set("to", to)?; }
        if let Some(subj) = args["subject"].as_str() { params.set("subject", subj)?; }
        if let Some(body) = args["body"].as_str() { params.set("body", body)?; }
        if let Some(cc) = args["cc"].as_str() { params.set("cc", cc)?; }

        let result: mlua::Value = func.call(params)?;
        mlua_value_to_json(&result)
    })
}

fn handle_mail_delete(args: &Value) -> Result<Value, String> {
    let id = args["id"].as_str().ok_or("missing id")?;

    with_vm_ffi(|lua| {
        let ext: Table = lua.globals().get("ext")?;
        let func: mlua::Function = ext.get("mail_delete")?;
        let result: mlua::Value = func.call(id)?;
        mlua_value_to_json(&result)
    })
}

fn handle_mail_search(args: &Value) -> Result<Value, String> {
    let query = args["query"].as_str().ok_or("missing query")?;

    with_vm_ffi(|lua| {
        let ext: Table = lua.globals().get("ext")?;
        let func: mlua::Function = ext.get("mail_search")?;
        let result: mlua::Value = func.call(query)?;
        mlua_value_to_json(&result)
    })
}

fn handle_account_info() -> Result<Value, String> {
    with_vm_ffi(|lua| {
        let ext: Table = lua.globals().get("ext")?;
        let func: mlua::Function = ext.get("account_info")?;
        let result: mlua::Value = func.call(())?;
        mlua_value_to_json(&result)
    })
}

// ── VmPool 瞬态 VM（与 api.rs 一致）──

fn with_vm_ffi<F>(f: F) -> Result<Value, String>
where
    F: FnOnce(&mlua::Lua) -> Result<Value, String>,
{
    let pool = crate::vm_pool::try_global()
        .ok_or("VmPool 未初始化，请先调用 api_init".to_string())?;

    let guard = pool.acquire();
    let lua = guard.lua();
    f(lua)
}

// ── mlua::Value → serde_json::Value ──

fn mlua_value_to_json(value: &mlua::Value) -> Result<Value, String> {
    Ok(match value {
        mlua::Value::Nil => Value::Null,
        mlua::Value::Boolean(b) => Value::Bool(*b),
        mlua::Value::Integer(i) => json!(*i),
        mlua::Value::Number(n) => json!(*n),
        mlua::Value::String(s) => Value::String(s.to_string_lossy().to_string()),
        mlua::Value::Table(t) => {
            let mut arr = Vec::new();
            for i in 1u32.. {
                match t.get::<Option<mlua::Value>>(i) {
                    Ok(Some(v)) => arr.push(mlua_value_to_json(&v)?),
                    _ => break,
                }
            }
            if !arr.is_empty() {
                Value::Array(arr)
            } else {
                let mut obj = serde_json::Map::new();
                let t_clone = t.clone();
                for pair in t_clone.pairs::<mlua::Value, mlua::Value>() {
                    let Ok((k, v)) = pair else { continue; };
                    let key = match &k {
                        mlua::Value::String(s) => s.to_string_lossy().to_string(),
                        mlua::Value::Integer(i) => i.to_string(),
                        _ => continue,
                    };
                    obj.insert(key, mlua_value_to_json(&v)?);
                }
                Value::Object(obj)
            }
        }
        _ => Value::Null,
    })
}
