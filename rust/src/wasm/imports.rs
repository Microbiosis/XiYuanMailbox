// wasm/imports.rs — WASM 主机函数导入 (Plugin API → host)
// 将 env.mail / env.config / env.logging / env.events / env.utils 包装为 WASM 导入
//
// 内存约定：
//   插件必须导出 memory。
//   主机从 WASM 线性内存读写数据，通过指针+长度传递。

use wasmtime::*;

use super::runtime::PluginState;

// ═══════════════════════════════════════
// WASM 内存读写工具
// ═══════════════════════════════════════

/// 获取插件导出的 Memory
fn get_memory(caller: &mut Caller<'_, PluginState>) -> Option<Memory> {
    caller.get_export("memory").and_then(|e| e.into_memory())
}

/// 从 WASM 线性内存读取 UTF-8 字符串
fn read_string(caller: &mut Caller<'_, PluginState>, ptr: i32, len: i32) -> Result<String, String> {
    let memory = get_memory(caller).ok_or("插件未导出 memory")?;
    let data = memory.data(caller);
    let start = ptr as usize;
    let end = start + len as usize;
    if end > data.len() {
        return Err(format!("内存越界: 读取 [{start}..{end}]，实际大小 {}", data.len()));
    }
    let bytes = data[start..end].to_vec();
    String::from_utf8(bytes).map_err(|e| format!("UTF-8 解码失败: {e}"))
}

/// 从 WASM 线性内存读取原始字节
fn read_bytes(caller: &mut Caller<'_, PluginState>, ptr: i32, len: i32) -> Result<Vec<u8>, String> {
    let memory = get_memory(caller).ok_or("插件未导出 memory")?;
    let data = memory.data(caller);
    let start = ptr as usize;
    let end = start + len as usize;
    if end > data.len() {
        return Err(format!("内存越界: 读取 [{start}..{end}]，实际大小 {}", data.len()));
    }
    Ok(data[start..end].to_vec())
}

/// 向 WASM 线性内存写入字节
fn write_bytes(caller: &mut Caller<'_, PluginState>, ptr: i32, data: &[u8]) -> Result<(), String> {
    let memory = get_memory(caller).ok_or("插件未导出 memory")?;
    let mem = memory.data_mut(caller);
    let start = ptr as usize;
    let end = start + data.len();
    if end > mem.len() {
        return Err(format!("内存越界: 写入 [{start}..{end}]，实际大小 {}", mem.len()));
    }
    mem[start..end].copy_from_slice(data);
    Ok(())
}

// ═══════════════════════════════════════
// 主机函数注册
// ═══════════════════════════════════════

pub fn register_all(linker: &mut Linker<PluginState>) -> Result<(), String> {
    register_logging(linker)?;
    register_config(linker)?;
    register_events(linker)?;
    register_mail(linker)?;
    register_utils(linker)?;
    Ok(())
}

// ═══════════════════════════════════════
// 日志
// ═══════════════════════════════════════

fn register_logging(linker: &mut Linker<PluginState>) -> Result<(), String> {
    linker
        .func_wrap("env", "plugin_log", |mut caller: Caller<'_, PluginState>, msg_ptr: i32, msg_len: i32| {
            match read_string(&mut caller, msg_ptr, msg_len) {
                Ok(msg) => tracing::info!("[WASM plugin] {msg}"),
                Err(e) => tracing::warn!("[WASM plugin] 日志读取失败: {e}"),
            }
        })
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 配置 (键值存储)
// ═══════════════════════════════════════

fn register_config(linker: &mut Linker<PluginState>) -> Result<(), String> {
    // config_get(key_ptr, key_len, out_ptr) → 写入值到 out_ptr，返回字节数
    linker
        .func_wrap(
            "env",
            "config_get",
            |mut caller: Caller<'_, PluginState>, key_ptr: i32, key_len: i32, out_ptr: i32| -> i32 {
                let key = match read_string(&mut caller, key_ptr, key_len) {
                    Ok(k) => k,
                    Err(_) => return 0,
                };
                let val = caller.data().config.get(&key).cloned();
                match val {
                    Some(v) => {
                        let bytes = v.as_bytes();
                        if write_bytes(&mut caller, out_ptr, bytes).is_ok() {
                            bytes.len() as i32
                        } else {
                            0
                        }
                    }
                    None => 0,
                }
            },
        )
        .map_err(|e| format!("{e}"))?;

    // config_set(key_ptr, key_len, val_ptr, val_len)
    linker
        .func_wrap(
            "env",
            "config_set",
            |mut caller: Caller<'_, PluginState>, key_ptr: i32, key_len: i32, val_ptr: i32, val_len: i32| {
                let key = match read_string(&mut caller, key_ptr, key_len) {
                    Ok(k) => k,
                    Err(_) => return,
                };
                let val = match read_string(&mut caller, val_ptr, val_len) {
                    Ok(v) => v,
                    Err(_) => return,
                };
                let state = caller.data_mut();
                state.config.insert(key, val);
            },
        )
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 事件 (发布)
// ═══════════════════════════════════════

fn register_events(linker: &mut Linker<PluginState>) -> Result<(), String> {
    // event_emit(type_ptr, type_len, payload_ptr, payload_len)
    linker
        .func_wrap(
            "env",
            "event_emit",
            |mut caller: Caller<'_, PluginState>, type_ptr: i32, type_len: i32, payload_ptr: i32, payload_len: i32| {
                let event_type = match read_string(&mut caller, type_ptr, type_len) {
                    Ok(t) => t,
                    Err(_) => return,
                };
                let payload = match read_string(&mut caller, payload_ptr, payload_len) {
                    Ok(p) => p,
                    Err(_) => return,
                };
                if crate::event_bus::Event::is_valid_event_type(&event_type) {
                    let data: serde_json::Value = serde_json::from_str(&payload)
                        .unwrap_or(serde_json::Value::Null);
                    let full_json = serde_json::json!({
                        "type": event_type,
                        "data": data,
                    });
                    if let Ok(event) = serde_json::from_value::<crate::event_bus::Event>(full_json) {
                        crate::event_bus::publish(event);
                    }
                }
            },
        )
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 邮件 (查询操作)
// ═══════════════════════════════════════

fn register_mail(linker: &mut Linker<PluginState>) -> Result<(), String> {
    // mail_list(folder_ptr, folder_len, limit, offset, out_ptr) → JSON 写入 out_ptr，返回长度
    linker
        .func_wrap(
            "env",
            "mail_list",
            |mut caller: Caller<'_, PluginState>, folder_ptr: i32, folder_len: i32, limit: i32, offset: i32, out_ptr: i32| -> i32 {
                let folder = match read_string(&mut caller, folder_ptr, folder_len) {
                    Ok(f) => f,
                    Err(_) => return 0,
                };
                match crate::api::api_storage_fetch_inbox(folder, limit as u32, offset as u32) {
                    Ok(mails) => {
                        let json = serde_json::to_string(&mails).unwrap_or_default();
                        let bytes = json.as_bytes();
                        if write_bytes(&mut caller, out_ptr, bytes).is_ok() {
                            bytes.len() as i32
                        } else {
                            0
                        }
                    }
                    Err(_) => 0,
                }
            },
        )
        .map_err(|e| format!("{e}"))?;

    // mail_get(id_ptr, id_len, out_ptr) → JSON 写入 out_ptr，返回长度
    linker
        .func_wrap(
            "env",
            "mail_get",
            |mut caller: Caller<'_, PluginState>, id_ptr: i32, id_len: i32, out_ptr: i32| -> i32 {
                let id = match read_string(&mut caller, id_ptr, id_len) {
                    Ok(i) => i,
                    Err(_) => return 0,
                };
                match crate::api::api_storage_fetch_mail(id) {
                    Ok(Some(mail)) => {
                        let json = serde_json::to_string(&mail).unwrap_or_default();
                        let bytes = json.as_bytes();
                        if write_bytes(&mut caller, out_ptr, bytes).is_ok() {
                            bytes.len() as i32
                        } else {
                            0
                        }
                    }
                    _ => 0,
                }
            },
        )
        .map_err(|e| format!("{e}"))?;

    // mail_search(query_ptr, query_len, out_ptr) → JSON 写入 out_ptr，返回长度
    linker
        .func_wrap(
            "env",
            "mail_search",
            |mut caller: Caller<'_, PluginState>, query_ptr: i32, query_len: i32, out_ptr: i32| -> i32 {
                let query = match read_string(&mut caller, query_ptr, query_len) {
                    Ok(q) => q,
                    Err(_) => return 0,
                };
                match crate::api::api_storage_search_query(query) {
                    Ok(result) => {
                        let json = serde_json::to_string(&result).unwrap_or_default();
                        let bytes = json.as_bytes();
                        if write_bytes(&mut caller, out_ptr, bytes).is_ok() {
                            bytes.len() as i32
                        } else {
                            0
                        }
                    }
                    Err(_) => 0,
                }
            },
        )
        .map_err(|e| format!("{e}"))?;

    Ok(())
}

// ═══════════════════════════════════════
// 工具 (hash, time, log)
// ═══════════════════════════════════════

fn register_utils(linker: &mut Linker<PluginState>) -> Result<(), String> {
    // util_hash_sha256(data_ptr, data_len, out_ptr) → 32 字节哈希写入 out_ptr
    linker
        .func_wrap(
            "env",
            "util_hash_sha256",
            |mut caller: Caller<'_, PluginState>, data_ptr: i32, data_len: i32, out_ptr: i32| {
                let data = match read_bytes(&mut caller, data_ptr, data_len) {
                    Ok(d) => d,
                    Err(_) => return,
                };
                use sha2::{Digest, Sha256};
                let hash = Sha256::digest(&data);
                let _ = write_bytes(&mut caller, out_ptr, &hash);
            },
        )
        .map_err(|e| format!("{e}"))?;

    // util_now_ms() → 当前时间戳毫秒
    linker
        .func_wrap(
            "env",
            "util_now_ms",
            |_caller: Caller<'_, PluginState>| -> i64 {
                std::time::SystemTime::now()
                    .duration_since(std::time::UNIX_EPOCH)
                    .unwrap_or_default()
                    .as_millis() as i64
            },
        )
        .map_err(|e| format!("{e}"))?;

    // util_log(level, msg_ptr, msg_len) → 带级别的日志
    linker
        .func_wrap(
            "env",
            "util_log",
            |mut caller: Caller<'_, PluginState>, level: i32, msg_ptr: i32, msg_len: i32| {
                let msg = match read_string(&mut caller, msg_ptr, msg_len) {
                    Ok(m) => m,
                    Err(_) => return,
                };
                match level {
                    0 => tracing::error!("[WASM plugin] {msg}"),
                    1 => tracing::warn!("[WASM plugin] {msg}"),
                    2 => tracing::info!("[WASM plugin] {msg}"),
                    _ => tracing::debug!("[WASM plugin] {msg}"),
                }
            },
        )
        .map_err(|e| format!("{e}"))?;

    Ok(())
}
