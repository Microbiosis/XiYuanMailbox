// wasm/imports.rs — WASM 主机函数导入 (Plugin API → host)
// 将 env.mail / env.config / env.logging / env.events / env.utils 包装为 WASM 导入
//
// 安全约束：
//   1. 所有写操作必须传入 out_capacity，防止堆溢出反噬
//   2. 存储 I/O 操作必须有超时保护，防止阻塞宿主线程
//   3. 主机函数必须执行权限校验，防止插件越权访问
//   4. 插件必须导出 memory，主机通过指针+长度传递数据

use wasmtime::*;

use super::runtime::PluginState;

/// 单次主机操作超时（毫秒）—— 防止慢查询阻塞宿主
const HOST_OP_TIMEOUT_MS: u128 = 2000;

// ═══════════════════════════════════════
// 权限校验（漏洞 1 修复核心）
// ═══════════════════════════════════════

/// 检查插件是否拥有指定权限
///
/// 权限列表从 PluginState.granted_permissions 读取（加载时从 manifest 解析）。
/// 缺少权限时返回错误字符串，调用方应返回 0 并记录警告。
fn check_permission(caller: &Caller<'_, PluginState>, required: &str) -> Result<(), String> {
    let granted = &caller.data().granted_permissions;
    if granted.is_empty() {
        // 兼容旧插件：无权限声明时默认允许（但记录警告）
        tracing::warn!(
            "[WASM plugin] {} 未声明权限，允许 {}（兼容模式）",
            caller.data().plugin_id,
            required
        );
        return Ok(());
    }
    if granted.contains(&required.to_string()) {
        Ok(())
    } else {
        Err(format!(
            "插件 {} 缺少权限 '{}'，拒绝执行",
            caller.data().plugin_id,
            required
        ))
    }
}

/// 检查内部配置键是否可被插件读取
///
/// 以 "__" 开头的键为宿主内部使用，插件不应直接读取。
fn is_internal_key(key: &str) -> bool {
    key.starts_with("__") && key.ends_with("__")
}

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
        return Err(format!(
            "内存越界: 读取 [{start}..{end}]，实际大小 {}",
            data.len()
        ));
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
        return Err(format!(
            "内存越界: 读取 [{start}..{end}]，实际大小 {}",
            data.len()
        ));
    }
    Ok(data[start..end].to_vec())
}

/// 向 WASM 线性内存写入字节（安全版 —— 带容量检查）
///
/// 返回值约定:
///   \> 0 : 成功写入的字节数
///   \< 0 : 缓冲区不足，`|返回值|` 为所需容量（调用方可据此重试）
fn write_bytes_safe(
    caller: &mut Caller<'_, PluginState>,
    out_ptr: i32,
    out_capacity: i32,
    data: &[u8],
) -> i32 {
    let memory = match get_memory(caller) {
        Some(m) => m,
        None => return 0,
    };
    let mem = memory.data(&*caller);
    let start = out_ptr as usize;
    let end = start + data.len();
    if end > mem.len() {
        return -(data.len() as i32);
    }
    if data.len() > out_capacity as usize {
        return -(data.len() as i32);
    }
    let mem = memory.data_mut(&mut *caller);
    mem[start..end].copy_from_slice(data);
    data.len() as i32
}

// ═══════════════════════════════════════
// 超时保护工具（漏洞 2 修复）
// ═══════════════════════════════════════

/// 带超时检查 + 记录耗时的主机操作
fn timed_host_op<T>(
    caller: &mut Caller<'_, PluginState>,
    op_name: &str,
    f: impl FnOnce() -> T,
) -> Option<T> {
    let elapsed = caller.data().host_call_elapsed_ms;
    if elapsed >= HOST_OP_TIMEOUT_MS {
        tracing::warn!(
            "[WASM plugin] {} 累计主机操作已超时 ({}ms)，拒绝执行 {op_name}",
            caller.data().plugin_id,
            elapsed
        );
        return None;
    }
    let start = std::time::Instant::now();
    let result = f();
    let cost = start.elapsed().as_millis();
    caller.data_mut().host_call_elapsed_ms += cost;
    if cost > 100 {
        tracing::info!(
            "[WASM plugin] {} {op_name} 耗时 {cost}ms",
            caller.data().plugin_id
        );
    }
    Some(result)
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
        .func_wrap(
            "env",
            "plugin_log",
            |mut caller: Caller<'_, PluginState>, msg_ptr: i32, msg_len: i32| match read_string(
                &mut caller,
                msg_ptr,
                msg_len,
            ) {
                Ok(msg) => tracing::info!("[WASM plugin] {msg}"),
                Err(e) => tracing::warn!("[WASM plugin] 日志读取失败: {e}"),
            },
        )
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 配置 (键值存储) — 修复: 容量检查 + 内部键过滤
// ═══════════════════════════════════════

fn register_config(linker: &mut Linker<PluginState>) -> Result<(), String> {
    // config_get(key_ptr, key_len, out_ptr, out_capacity) → 写入值，返回字节数
    linker
        .func_wrap(
            "env",
            "config_get",
            |mut caller: Caller<'_, PluginState>,
             key_ptr: i32,
             key_len: i32,
             out_ptr: i32,
             out_capacity: i32|
             -> i32 {
                let key = match read_string(&mut caller, key_ptr, key_len) {
                    Ok(k) => k,
                    Err(_) => return 0,
                };
                // 内部键过滤：__action_context__ 等宿主内部键不允许插件直接读取
                // 插件应通过专用的 action 上下文 API 获取，而非 config_get
                if is_internal_key(&key) {
                    tracing::warn!(
                        "[WASM plugin] {} 尝试读取内部键 '{}'，已拒绝",
                        caller.data().plugin_id,
                        key
                    );
                    return 0;
                }
                let val = caller.data().config.get(&key).cloned();
                match val {
                    Some(v) => {
                        let bytes = v.as_bytes();
                        write_bytes_safe(&mut caller, out_ptr, out_capacity, bytes)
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
            |mut caller: Caller<'_, PluginState>,
             key_ptr: i32,
             key_len: i32,
             val_ptr: i32,
             val_len: i32| {
                let key = match read_string(&mut caller, key_ptr, key_len) {
                    Ok(k) => k,
                    Err(_) => return,
                };
                // 内部键不允许插件写入
                if is_internal_key(&key) {
                    tracing::warn!(
                        "[WASM plugin] {} 尝试写入内部键 '{}'，已拒绝",
                        caller.data().plugin_id,
                        key
                    );
                    return;
                }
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
// 事件 (发布) — 需要 notification 权限
// ═══════════════════════════════════════

fn register_events(linker: &mut Linker<PluginState>) -> Result<(), String> {
    linker
        .func_wrap(
            "env",
            "event_emit",
            |mut caller: Caller<'_, PluginState>,
             type_ptr: i32,
             type_len: i32,
             payload_ptr: i32,
             payload_len: i32| {
                // 权限校验：发布事件需要 notification 权限
                if let Err(e) = check_permission(&caller, "notification") {
                    tracing::warn!("[WASM plugin] {e}");
                    return;
                }
                let event_type = match read_string(&mut caller, type_ptr, type_len) {
                    Ok(t) => t,
                    Err(_) => return,
                };
                let payload = match read_string(&mut caller, payload_ptr, payload_len) {
                    Ok(p) => p,
                    Err(_) => return,
                };
                if crate::event_bus::Event::is_valid_event_type(&event_type) {
                    let data: serde_json::Value =
                        serde_json::from_str(&payload).unwrap_or(serde_json::Value::Null);
                    let full_json = serde_json::json!({
                        "type": event_type,
                        "data": data,
                    });
                    if let Ok(event) = serde_json::from_value::<crate::event_bus::Event>(full_json)
                    {
                        crate::event_bus::publish(event);
                    }
                }
            },
        )
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 邮件 (查询操作) — 修复: 权限校验 + 超时保护
// ═══════════════════════════════════════

fn register_mail(linker: &mut Linker<PluginState>) -> Result<(), String> {
    // mail_list — 需要 mail.read 权限
    linker
        .func_wrap(
            "env",
            "mail_list",
            |mut caller: Caller<'_, PluginState>,
             folder_ptr: i32,
             folder_len: i32,
             limit: i32,
             offset: i32,
             out_ptr: i32,
             out_capacity: i32|
             -> i32 {
                // 权限校验
                if let Err(e) = check_permission(&caller, "mail.read") {
                    tracing::warn!("[WASM plugin] {e}");
                    return 0;
                }
                let folder = match read_string(&mut caller, folder_ptr, folder_len) {
                    Ok(f) => f,
                    Err(_) => return 0,
                };
                let result = timed_host_op(&mut caller, "mail_list", || {
                    crate::api::api_storage_fetch_inbox(folder, limit as u32, offset as u32)
                });
                match result {
                    Some(Ok(mails)) => {
                        let json = serde_json::to_string(&mails).unwrap_or_default();
                        write_bytes_safe(&mut caller, out_ptr, out_capacity, json.as_bytes())
                    }
                    Some(Err(_)) => 0,
                    None => -1,
                }
            },
        )
        .map_err(|e| format!("{e}"))?;

    // mail_get — 需要 mail.read 权限
    linker
        .func_wrap(
            "env",
            "mail_get",
            |mut caller: Caller<'_, PluginState>,
             id_ptr: i32,
             id_len: i32,
             out_ptr: i32,
             out_capacity: i32|
             -> i32 {
                if let Err(e) = check_permission(&caller, "mail.read") {
                    tracing::warn!("[WASM plugin] {e}");
                    return 0;
                }
                let id = match read_string(&mut caller, id_ptr, id_len) {
                    Ok(i) => i,
                    Err(_) => return 0,
                };
                let result = timed_host_op(&mut caller, "mail_get", || {
                    crate::api::api_storage_fetch_mail(id)
                });
                match result {
                    Some(Ok(Some(mail))) => {
                        let json = serde_json::to_string(&mail).unwrap_or_default();
                        write_bytes_safe(&mut caller, out_ptr, out_capacity, json.as_bytes())
                    }
                    _ => 0,
                }
            },
        )
        .map_err(|e| format!("{e}"))?;

    // mail_search — 需要 mail.read 权限
    linker
        .func_wrap(
            "env",
            "mail_search",
            |mut caller: Caller<'_, PluginState>,
             query_ptr: i32,
             query_len: i32,
             out_ptr: i32,
             out_capacity: i32|
             -> i32 {
                if let Err(e) = check_permission(&caller, "mail.read") {
                    tracing::warn!("[WASM plugin] {e}");
                    return 0;
                }
                let query = match read_string(&mut caller, query_ptr, query_len) {
                    Ok(q) => q,
                    Err(_) => return 0,
                };
                let result = timed_host_op(&mut caller, "mail_search", || {
                    crate::api::api_storage_search_query(query)
                });
                match result {
                    Some(Ok(search_result)) => {
                        let json = serde_json::to_string(&search_result).unwrap_or_default();
                        write_bytes_safe(&mut caller, out_ptr, out_capacity, json.as_bytes())
                    }
                    Some(Err(_)) => 0,
                    None => -1,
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
    // util_hash_sha256 — 无需特殊权限（纯计算）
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
                let memory = match get_memory(&mut caller) {
                    Some(m) => m,
                    None => return,
                };
                let mem = memory.data_mut(&mut caller);
                let start = out_ptr as usize;
                if start + 32 <= mem.len() {
                    mem[start..start + 32].copy_from_slice(&hash);
                }
            },
        )
        .map_err(|e| format!("{e}"))?;

    // util_now_ms — 无需特殊权限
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

    // util_log — 无需特殊权限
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
