// wasm/mod.rs — WASM 插件运行时入口
// 纯 Rust WASM 运行时和子模块。

pub mod imports;
pub mod manifest;
pub mod runtime;

use std::path::Path;
use std::sync::RwLock;

use self::runtime::WasmRuntime;

/// 全局 WASM 运行时单例
static WASM_RUNTIME: std::sync::OnceLock<RwLock<WasmRuntime>> = std::sync::OnceLock::new();

pub fn get_wasm_runtime() -> &'static RwLock<WasmRuntime> {
    WASM_RUNTIME.get_or_init(|| {
        let mut rt = WasmRuntime::new();
        rt.register_imports()
            .expect("WASM import registration failed");
        RwLock::new(rt)
    })
}

/// 扫描插件目录，识别 WASM 插件（纯 Rust）
pub fn scan_plugins(plugin_dir: &str) -> Result<Vec<PluginInfo>, String> {
    let dir = Path::new(plugin_dir);
    if !dir.exists() {
        return Ok(Vec::new());
    }
    let mut plugins = Vec::new();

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
            let perms: Vec<String> = manifest
                .permissions
                .iter()
                .map(|p| p.name.clone())
                .collect();
            plugins.push(PluginInfo {
                id: manifest.plugin.id.clone(),
                name: manifest.plugin.name.clone(),
                version: manifest.plugin.version.clone(),
                plugin_type: "wasm".to_string(),
                risk: manifest::risk_assessment(&manifest),
                permissions: perms,
            });
        }
    }
    Ok(plugins)
}

/// 插件信息
pub struct PluginInfo {
    pub id: String,
    pub name: String,
    pub version: String,
    pub plugin_type: String,
    pub risk: u8,
    pub permissions: Vec<String>,
}

/// 生成示例 WASM 插件清单 (plugin.toml)（纯 Rust）
pub fn generate_sample_manifest() -> &'static str {
    r#"[plugin]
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
"#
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
