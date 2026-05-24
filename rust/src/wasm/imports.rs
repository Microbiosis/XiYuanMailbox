// wasm/imports.rs — WASM 主机函数导入 (Plugin API → host)
// 将 ext.mail / ext.config / ext.logging / ext.events / ext.utils 包装为 WASM 导入

use wasmtime::*;

use super::runtime::PluginState;

pub fn register_all(linker: &mut Linker<PluginState>) -> Result<(), String> {
    register_logging(linker)?;
    register_config(linker)?;
    register_events(linker)?;
    register_mail(linker)?;
    register_utils(linker)?;
    Ok(())
}

// ═══════════════════════════════════════
// 日志 (console.log 等价)
// ═══════════════════════════════════════

fn register_logging(linker: &mut Linker<PluginState>) -> Result<(), String> {
    linker
        .func_wrap("env", "plugin_log", |_caller: Caller<'_, PluginState>, msg_ptr: i32, msg_len: i32| {
            // 从 WASM 线性内存读取消息
            // 实际实现需访问 Memory，此处为接口定义
            let _ = (msg_ptr, msg_len);
            tracing::debug!("[WASM plugin log] ptr={msg_ptr} len={msg_len}");
        })
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 配置 (键值存储)
// ═══════════════════════════════════════

fn register_config(linker: &mut Linker<PluginState>) -> Result<(), String> {
    linker
        .func_wrap(
            "env",
            "config_get",
            |mut caller: Caller<'_, PluginState>, key_ptr: i32, key_len: i32, out_ptr: i32| -> i32 {
                let _ = (key_ptr, key_len, out_ptr);
                let _state = caller.data();
                // 实际: 从 state.config 读取键值写入 WASM 内存
                0 // 返回写入字节数
            },
        )
        .map_err(|e| format!("{e}"))?;

    linker
        .func_wrap(
            "env",
            "config_set",
            |mut caller: Caller<'_, PluginState>, key_ptr: i32, key_len: i32, val_ptr: i32, val_len: i32| {
                let _ = (key_ptr, key_len, val_ptr, val_len);
                let _state = caller.data_mut();
                // 实际: 写入 state.config
            },
        )
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 事件 (发布/订阅)
// ═══════════════════════════════════════

fn register_events(linker: &mut Linker<PluginState>) -> Result<(), String> {
    linker
        .func_wrap(
            "env",
            "event_emit",
            |_caller: Caller<'_, PluginState>, type_ptr: i32, type_len: i32, payload_ptr: i32, payload_len: i32| {
                let _ = (type_ptr, type_len, payload_ptr, payload_len);
                // 实际: 发布事件到 Rust EventBus
            },
        )
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 邮件 (CRUD 操作)
// ═══════════════════════════════════════

fn register_mail(linker: &mut Linker<PluginState>) -> Result<(), String> {
    linker
        .func_wrap(
            "env",
            "mail_list",
            |_caller: Caller<'_, PluginState>, folder_ptr: i32, folder_len: i32, limit: i32, offset: i32, out_ptr: i32| -> i32 {
                let _ = (folder_ptr, folder_len, limit, offset, out_ptr);
                0 // JSON 长度
            },
        )
        .map_err(|e| format!("{e}"))?;

    linker
        .func_wrap(
            "env",
            "mail_send",
            |_caller: Caller<'_, PluginState>, json_ptr: i32, json_len: i32| -> i32 {
                let _ = (json_ptr, json_len);
                1 // success
            },
        )
        .map_err(|e| format!("{e}"))?;

    linker
        .func_wrap(
            "env",
            "mail_get",
            |_caller: Caller<'_, PluginState>, id_ptr: i32, id_len: i32, out_ptr: i32| -> i32 {
                let _ = (id_ptr, id_len, out_ptr);
                0
            },
        )
        .map_err(|e| format!("{e}"))?;
    Ok(())
}

// ═══════════════════════════════════════
// 工具 (hash, uuid, base64)
// ═══════════════════════════════════════

fn register_utils(linker: &mut Linker<PluginState>) -> Result<(), String> {
    linker
        .func_wrap(
            "env",
            "util_hash_sha256",
            |_caller: Caller<'_, PluginState>, data_ptr: i32, data_len: i32, out_ptr: i32| {
                let _ = (data_ptr, data_len, out_ptr);
                32 // SHA-256 输出 32 字节
            },
        )
        .map_err(|e| format!("{e}"))?;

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
    Ok(())
}
