// wasm/mod.rs — WASM 插件运行时入口
// V3.5.1: WASM 沙箱替代 Lua 插件系统
//
// 架构:
//   Flutter → Rust frb → WasmRuntime → WASM 插件 (wasmtime)
//   Lua 兼容层: 旧 .lua 插件通过 mlua 继续运行，输出废弃警告

pub mod imports;
pub mod manifest;
pub mod runtime;

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::path::Path;
use std::sync::RwLock;

use self::manifest::PluginManifest;
use self::runtime::WasmRuntime;

/// 全局 WASM 运行时单例
static WASM_RUNTIME: std::sync::OnceLock<RwLock<WasmRuntime>> =
    std::sync::OnceLock::new();

fn get_wasm_runtime() -> &'static RwLock<WasmRuntime> {
    WASM_RUNTIME.get_or_init(|| {
        let mut rt = WasmRuntime::new();
        rt.register_imports()
            .expect("WASM import registration failed");
        RwLock::new(rt)
    })
}

/// 扫描插件目录，识别 WASM (+ 过渡 Lua) 插件
fn scan_plugins(lua: &Lua, plugin_dir: String) -> LuaResult<Value> {
    let dir = Path::new(&plugin_dir);
    if !dir.exists() {
        return Ok(Value::Nil);
    }
    let plugins = lua.create_table()?;
    let mut idx = 1i64;

    if let Ok(entries) = std::fs::read_dir(dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if !path.is_dir() {
                continue;
            }
            let toml_path = path.join("plugin.toml");
            if !toml_path.exists() {
                continue;
            }
            let manifest = match manifest::parse_manifest_file(&toml_path) {
                Ok(m) => m,
                Err(_) => continue,
            };
            let info = lua.create_table()?;
            info.set("id", manifest.plugin.id.as_str())?;
            info.set("name", manifest.plugin.name.as_str())?;
            info.set("version", manifest.plugin.version.as_str())?;
            info.set("type", if manifest.entry.wasm.is_some() { "wasm" } else { "lua" })?;
            info.set("risk", manifest::risk_assessment(&manifest) as i64)?;
            let perms = lua.create_table()?;
            for (i, p) in manifest.permissions.iter().enumerate() {
                perms.set(i + 1, p.name.as_str())?;
            }
            info.set("permissions", perms)?;
            plugins.set(idx, info)?;
            idx += 1;
        }
    }
    Ok(Value::Table(plugins))
}

/// 检查 WASM 插件清单（安全审查 + 权限展示）
fn inspect_plugin(lua: &Lua, toml_content: String) -> LuaResult<Value> {
    let manifest = manifest::parse_manifest(&toml_content)
        .map_err(|e| mlua::Error::external(e))?;
    manifest::validate_plugin_id(&manifest.plugin.id)
        .map_err(|e| mlua::Error::external(e))?;
    let risk = manifest::risk_assessment(&manifest);

    let result = lua.create_table()?;
    result.set("id", manifest.plugin.id.as_str())?;
    result.set("name", manifest.plugin.name.as_str())?;
    result.set("version", manifest.plugin.version.as_str())?;
    result.set("risk", risk as i64)?;
    result.set("approved", risk < 5)?;
    let perms = lua.create_table()?;
    for (i, p) in manifest.permissions.iter().enumerate() {
        perms.set(i + 1, p.name.as_str())?;
    }
    result.set("permissions", perms)?;
    Ok(Value::Table(result))
}

/// 加载 WASM 插件
fn load_wasm_plugin(
    _lua: &Lua,
    (plugin_dir, plugin_id, data_dir): (String, String, String),
) -> LuaResult<Value> {
    let dir = Path::new(&plugin_dir).join(&plugin_id);
    let toml_path = dir.join("plugin.toml");
    let manifest = manifest::parse_manifest_file(&toml_path)
        .map_err(|e| mlua::Error::external(e))?;

    let wasm_file = manifest
        .entry
        .wasm
        .as_deref()
        .ok_or_else(|| mlua::Error::external("WASM 入口未指定"))?;
    let wasm_path = dir.join(wasm_file);

    let rt = get_wasm_runtime();
    let r = rt.read().unwrap();
    r.load_plugin(&plugin_id, &wasm_path, &manifest, &data_dir)
        .map_err(|e| mlua::Error::external(e))?;
    Ok(Value::Boolean(true))
}

/// 卸载 WASM 插件
fn unload_wasm_plugin(_lua: &Lua, plugin_id: String) -> LuaResult<Value> {
    let rt = get_wasm_runtime();
    let r = rt.read().unwrap();
    Ok(Value::Boolean(r.unload_plugin(&plugin_id)))
}

/// 列出已加载的 WASM 插件
fn list_loaded_wasm_plugins(lua: &Lua, _: ()) -> LuaResult<Value> {
    let rt = get_wasm_runtime();
    let r = rt.read().unwrap();
    let plugins = lua.create_table()?;
    for (i, id) in r.loaded_plugins().iter().enumerate() {
        plugins.set(i + 1, id.as_str())?;
    }
    Ok(Value::Table(plugins))
}

/// 调用 WASM 插件函数
fn call_wasm_plugin(
    _lua: &Lua,
    (plugin_id, func_name, arg_ptr, arg_len): (String, String, i32, i32),
) -> LuaResult<Value> {
    let rt = get_wasm_runtime();
    let r = rt.read().unwrap();
    let result = r
        .call_plugin_func(&plugin_id, &func_name, arg_ptr, arg_len)
        .map_err(|e| mlua::Error::external(e))?;
    Ok(Value::Integer(result as i64))
}

/// 生成示例 WASM 插件清单 (plugin.toml)
fn generate_sample_manifest(lua: &Lua, _: ()) -> LuaResult<Value> {
    let sample = r#"[plugin]
id = "com.github.username.my_plugin"
name = "我的插件"
version = "1.0.0"
description = "插件描述"
author = "作者名"

[entry]
wasm = "plugin.wasm"

[[permissions]]
name = "mail.read"

[[permissions]]
name = "notification"

[[dependencies]]
id = "com.github.other.lib"
version = ">=1.0.0"
"#;
    Ok(Value::String(lua.create_string(sample)?))
}

// ═══════════════════════════════════════
// Lua ext.wasm 注册
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("scan_plugins", lua.create_function(scan_plugins)?)?;
    m.set("inspect", lua.create_function(inspect_plugin)?)?;
    m.set("load", lua.create_function(load_wasm_plugin)?)?;
    m.set("unload", lua.create_function(unload_wasm_plugin)?)?;
    m.set("list_loaded", lua.create_function(list_loaded_wasm_plugins)?)?;
    m.set("call", lua.create_function(call_wasm_plugin)?)?;
    m.set("sample_manifest", lua.create_function(generate_sample_manifest)?)?;
    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::manifest::*;

    #[test]
    fn manifest_roundtrip() {
        let toml_str = r#"
[plugin]
id = "com.github.test.p"
name = "Test Plugin"
version = "1.0.0"

[entry]
wasm = "p.wasm"

[[permissions]]
name = "mail.read"
"#;
        let manifest = parse_manifest(toml_str).unwrap();
        assert_eq!(manifest.plugin.id, "com.github.test.p");
    }
}
