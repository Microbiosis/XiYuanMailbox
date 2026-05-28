// engine.rs — 规则执行引擎
// 纯 Rust 规则执行引擎。

use crate::now;
use std::collections::HashMap;

/// 添加规则（纯 Rust）
pub fn add_rule(rule: super::Rule) {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let id = rule.id.clone();
    s.rules.insert(id, rule);
    s.rebuild_cache();
}

/// 删除规则（纯 Rust）
pub fn remove_rule(id: &str) -> bool {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let removed = s.rules.remove(id).is_some();
    if removed {
        s.rebuild_cache();
    }
    removed
}

/// 获取规则（纯 Rust）
pub fn get_rule(id: &str) -> Option<super::Rule> {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.rules.get(id).cloned()
}

/// 获取规则列表（纯 Rust）
pub fn get_rules() -> Vec<String> {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.sorted_cache.clone()
}

/// 评估规则是否匹配（纯 Rust）
pub fn evaluate(rule_id: &str, fields: &HashMap<String, String>, folder: Option<&str>) -> bool {
    let store = super::get_store();
    let s = store.read().unwrap();
    let rule = match s.rules.get(rule_id) {
        Some(r) => r,
        None => return false,
    };
    if !rule.enabled || rule.status != "enabled" {
        return false;
    }
    if let Some(f) = folder {
        if !rule.folders.is_empty() && !rule.folders.contains(&f.to_string()) {
            return false;
        }
    }
    match rule.logic.as_str() {
        "all" => rule.conditions.iter().all(|c| super::matcher::evaluate_condition(c, fields)),
        "any" => rule.conditions.iter().any(|c| super::matcher::evaluate_condition(c, fields)),
        "none" => !rule.conditions.iter().any(|c| super::matcher::evaluate_condition(c, fields)),
        "not_all" => !rule.conditions.iter().all(|c| super::matcher::evaluate_condition(c, fields)),
        _ => false,
    }
}

/// 执行规则匹配（纯 Rust）
pub fn execute(fields: &HashMap<String, String>, folder: Option<&str>, mode: Option<&str>) -> Vec<String> {
    let exec_mode = mode.unwrap_or("first_match");
    let store = super::get_store();
    let s = store.read().unwrap();
    let mut matched_ids = Vec::new();

    for id in &s.sorted_cache {
        let rule = match s.rules.get(id) {
            Some(r) => r,
            None => continue,
        };
        if !rule.enabled || rule.status != "enabled" {
            continue;
        }
        if let Some(f) = folder {
            if !rule.folders.is_empty() && !rule.folders.contains(&f.to_string()) {
                continue;
            }
        }
        let matched = match rule.logic.as_str() {
            "all" => rule.conditions.iter().all(|c| super::matcher::evaluate_condition(c, fields)),
            "any" => rule.conditions.iter().any(|c| super::matcher::evaluate_condition(c, fields)),
            "none" => !rule.conditions.iter().any(|c| super::matcher::evaluate_condition(c, fields)),
            "not_all" => !rule.conditions.iter().all(|c| super::matcher::evaluate_condition(c, fields)),
            _ => false,
        };
        if matched {
            matched_ids.push(rule.id.clone());
            if rule.stop_on_match && exec_mode == "first_match" {
                break;
            }
        }
    }
    matched_ids
}

/// 设置规则启用状态（纯 Rust）
pub fn set_enabled(id: &str, enabled: bool) -> bool {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if let Some(r) = s.rules.get_mut(id) {
        r.enabled = enabled;
        s.rebuild_cache();
        true
    } else {
        false
    }
}

/// 清空规则（纯 Rust）
pub fn clear_rules() {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    s.rules.clear();
    s.sorted_cache.clear();
}

/// 更新规则（纯 Rust）
pub fn update_rule(id: &str, patch: &HashMap<String, String>) -> bool {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let rule = match s.rules.get_mut(id) {
        Some(r) => r,
        None => return false,
    };
    if let Some(name) = patch.get("name") { rule.name = name.clone(); }
    if let Some(t) = patch.get("type") { rule.rule_type = t.clone(); }
    if let Some(st) = patch.get("status") { rule.status = st.clone(); }
    if let Some(p) = patch.get("priority") { rule.priority = p.parse().unwrap_or(5); }
    if let Some(logic) = patch.get("logic") { rule.logic = logic.clone(); }
    if let Some(en) = patch.get("enabled") { rule.enabled = en == "true"; }
    if let Some(som) = patch.get("stop_on_match") { rule.stop_on_match = som == "true"; }
    s.rebuild_cache();
    true
}

/// 复制规则（纯 Rust）
pub fn duplicate_rule(id: &str, new_name: Option<&str>) -> Option<String> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let source = s.rules.get(id)?.clone();
    let new_id = format!("{:x}", now());
    let mut dup = source;
    dup.id = new_id.clone();
    dup.name = new_name.map(|s| s.to_string()).unwrap_or_else(|| format!("{} (副本)", dup.name));
    dup.created_at = now();
    s.rules.insert(new_id.clone(), dup);
    s.rebuild_cache();
    Some(new_id)
}

/// 导出规则为 JSON（纯 Rust）
pub fn export_rules() -> Result<String, String> {
    let store = super::get_store();
    let s = store.read().map_err(|e| e.to_string())?;
    let arr: Vec<serde_json::Value> = s.rules.values().map(|r| {
        let mut obj = serde_json::Map::new();
        obj.insert("id".into(), serde_json::Value::String(r.id.clone()));
        obj.insert("name".into(), serde_json::Value::String(r.name.clone()));
        obj.insert("type".into(), serde_json::Value::String(r.rule_type.clone()));
        obj.insert("status".into(), serde_json::Value::String(r.status.clone()));
        obj.insert("priority".into(), serde_json::Value::Number(r.priority.into()));
        obj.insert("logic".into(), serde_json::Value::String(r.logic.clone()));
        obj.insert("enabled".into(), serde_json::Value::Bool(r.enabled));
        obj.insert("stop_on_match".into(), serde_json::Value::Bool(r.stop_on_match));
        obj.insert("created_at".into(), serde_json::Value::Number(r.created_at.into()));
        serde_json::Value::Object(obj)
    }).collect();
    serde_json::to_string(&arr).map_err(|e| format!("json: {e}"))
}

/// 从 JSON 导入规则（纯 Rust）
pub fn import_rules(json: &str) -> Result<usize, String> {
    let arr: Vec<serde_json::Value> = serde_json::from_str(json).map_err(|e| format!("json parse: {e}"))?;
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    let mut count = 0usize;
    for item in &arr {
        let id = item.get("id").and_then(|v| v.as_str()).unwrap_or("").to_string();
        if id.is_empty() { continue; }
        let rule = super::Rule {
            id: id.clone(),
            name: item.get("name").and_then(|v| v.as_str()).unwrap_or("").to_string(),
            rule_type: item.get("type").and_then(|v| v.as_str()).unwrap_or("inbox").to_string(),
            status: item.get("status").and_then(|v| v.as_str()).unwrap_or("enabled").to_string(),
            priority: item.get("priority").and_then(|v| v.as_u64()).unwrap_or(5) as u8,
            logic: item.get("logic").and_then(|v| v.as_str()).unwrap_or("all").to_string(),
            conditions: Vec::new(),
            actions: Vec::new(),
            folders: Vec::new(),
            stop_on_match: item.get("stop_on_match").and_then(|v| v.as_bool()).unwrap_or(true),
            created_at: item.get("created_at").and_then(|v| v.as_i64()).unwrap_or_else(now),
            enabled: item.get("enabled").and_then(|v| v.as_bool()).unwrap_or(true),
        };
        s.rules.insert(id, rule);
        count += 1;
    }
    s.rebuild_cache();
    Ok(count)
}
