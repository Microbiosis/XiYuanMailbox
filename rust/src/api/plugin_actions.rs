// api/plugin_actions.rs — 插件功能键 API

use serde::{Deserialize, Serialize};

use super::plugin_lifecycle::load_disabled_set;

/// 插件功能键信息（传递给 Flutter 渲染按钮）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginActionInfo {
    /// 所属插件 ID
    pub plugin_id: String,
    /// 插件名称
    pub plugin_name: String,
    /// 功能键 ID
    pub action_id: String,
    /// 按钮显示文本
    pub label: String,
    /// Lucide 图标名
    pub icon: Option<String>,
    /// 出现位置
    pub location: String,
    /// 是否需要确认
    pub confirm: bool,
    /// 快捷键
    pub shortcut: Option<String>,
}

/// 获取指定位置的所有插件功能键
///
/// location: "mail_detail" / "compose" / "toolbar"
/// 返回所有已加载插件在该位置注册的功能键列表。
pub fn api_plugin_actions(location: String) -> anyhow::Result<Vec<PluginActionInfo>> {
    let rt = crate::wasm::get_wasm_runtime();
    let guard = rt
        .read()
        .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;
    let loaded = guard.loaded_plugins();
    drop(guard);

    let mut actions = Vec::new();
    // 扫描 plugins/ 目录获取所有已安装插件的清单
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    for dir in &plugin_dirs {
        if let Ok(infos) = crate::wasm::scan_plugins(&dir.to_string_lossy()) {
            for info in &infos {
                if !loaded.contains(&info.id) {
                    continue;
                }
                // 读取清单获取 actions
                let toml_path = dir.join(&info.id).join("plugin.toml");
                if let Ok(content) = std::fs::read_to_string(&toml_path) {
                    if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&content) {
                        for action in &manifest.actions {
                            if action.location == location {
                                actions.push(PluginActionInfo {
                                    plugin_id: info.id.clone(),
                                    plugin_name: info.name.clone(),
                                    action_id: action.id.clone(),
                                    label: action.label.clone(),
                                    icon: action.icon.clone(),
                                    location: action.location.clone(),
                                    confirm: action.confirm,
                                    shortcut: action.shortcut.clone(),
                                });
                            }
                        }
                    }
                }
            }
        }
    }
    Ok(actions)
}

/// 调用插件功能键
///
/// 安全检查链：
///   1. plugin_id 格式校验（反向域名）
///   2. 插件已加载且已启用
///   3. action_id 存在于清单
///   4. context_json 大小限制 + JSON 合法性校验
///   5. 调用记录审计日志
pub fn api_plugin_call_action(
    plugin_id: String,
    action_id: String,
    context_json: String,
) -> anyhow::Result<bool> {
    // ── 安全检查 1: plugin_id 格式 ──
    if crate::wasm::manifest::validate_plugin_id(&plugin_id).is_err() {
        return Err(anyhow::anyhow!("无效的插件 ID: {plugin_id}"));
    }

    // ── 安全检查 2: 插件已启用 ──
    let disabled = load_disabled_set();
    if disabled.contains(&plugin_id) {
        return Err(anyhow::anyhow!("插件 {plugin_id} 已禁用"));
    }

    // ── 安全检查 3: 读取清单，找到 action + 权限 ──
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    let mut func_name = None;
    let mut manifest_permissions: Vec<String> = Vec::new();
    let mut action_found = false;

    for dir in &plugin_dirs {
        let toml_path = dir.join(&plugin_id).join("plugin.toml");
        if let Ok(content) = std::fs::read_to_string(&toml_path) {
            if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&content) {
                manifest_permissions = manifest
                    .permissions
                    .iter()
                    .map(|p| p.name.clone())
                    .collect();
                for action in &manifest.actions {
                    if action.id == action_id {
                        func_name = Some(action.func.clone());
                        action_found = true;
                        break;
                    }
                }
                if action_found {
                    break;
                }
            }
        }
    }

    if !action_found {
        return Err(anyhow::anyhow!(
            "功能键 {plugin_id}::{action_id} 未在清单中声明"
        ));
    }
    let func = func_name.unwrap();

    // ── 安全检查 4: context_json 校验 ──
    if context_json.len() > 64 * 1024 {
        return Err(anyhow::anyhow!(
            "上下文数据过大 ({} > 64KB)",
            context_json.len()
        ));
    }
    // 校验 JSON 合法性（防止注入非法数据）
    let _parsed_ctx: serde_json::Value = serde_json::from_str(&context_json)
        .map_err(|e| anyhow::anyhow!("上下文 JSON 格式错误: {e}"))?;

    // ── 审计日志 ──
    tracing::info!(
        "插件动作调用: plugin={plugin_id} action={action_id} func={func} \
         permissions={:?} ctx_len={}",
        manifest_permissions,
        context_json.len()
    );

    // ── 调用 ──
    let rt = crate::wasm::get_wasm_runtime();
    let guard = rt
        .read()
        .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;

    // 注入上下文到插件 config（使用保留键 action.context，非内部键）
    {
        let mut instances = guard.instances_for_action();
        if let Some(inst) = instances.get_mut(&plugin_id) {
            inst.store
                .data_mut()
                .config
                .insert("action.context".to_string(), context_json.clone());
        } else {
            return Err(anyhow::anyhow!("插件 {plugin_id} 未加载到运行时"));
        }
    }

    // 调用 WASM 函数
    // 插件通过 config_get("action.context") 获取上下文
    match guard.call_plugin_func(&plugin_id, &func, 0, 0) {
        Ok(_) => Ok(true),
        Err(e) => Err(anyhow::anyhow!("功能键调用失败: {e}")),
    }
}
