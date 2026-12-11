// engine.rs — 规则执行引擎 (redb 持久化)
//
// CRUD + 条件评估 + 动作执行 + 导入导出 + 统计。

use std::collections::HashMap;

use crate::now;

const LOCK_NAME: &str = "RuleStore";

/// 添加规则（内存 + redb 双写）
pub fn add_rule(rule: super::Rule) {
    {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        let id = rule.id.clone();
        s.rules.insert(id, rule.clone());
        s.rebuild_cache();
    }
    // 锁外持久化：redb 写事务会 fsync，不应阻塞其他读取
    if let Ok(db) = crate::api::storage::ensure_store() {
        let _ = db.put_rule(&rule);
    }
}

/// 删除规则（内存 + redb 双删）
pub fn remove_rule(id: &str) -> bool {
    let removed = {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        let removed = s.rules.remove(id).is_some();
        if removed {
            s.rebuild_cache();
        }
        removed
    };
    if removed {
        if let Ok(db) = crate::api::storage::ensure_store() {
            let _ = db.delete_rule(id);
        }
    }
    removed
}

/// 获取规则
pub fn get_rule(id: &str) -> Option<super::Rule> {
    let store = super::get_store();
    let s = crate::read_or_recover(store, LOCK_NAME);
    s.rules.get(id).cloned()
}

/// 获取规则 ID 列表（按优先级排序）
pub fn get_rules() -> Vec<String> {
    let store = super::get_store();
    let s = crate::read_or_recover(store, LOCK_NAME);
    s.sorted_cache.clone()
}

/// 评估单条规则是否匹配
pub fn evaluate(rule_id: &str, fields: &HashMap<String, String>, folder: Option<&str>) -> bool {
    let store = super::get_store();
    let s = crate::read_or_recover(store, LOCK_NAME);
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
    eval_logic(rule, fields)
}

/// 执行规则匹配，返回 (匹配的规则 ID 列表, 合并后的动作列表)
pub fn execute(
    fields: &HashMap<String, String>,
    folder: Option<&str>,
    mode: Option<&str>,
) -> (Vec<String>, Vec<super::Action>) {
    let exec_mode = mode.unwrap_or("first_match");
    let store = super::get_store();
    let s = crate::read_or_recover(store, LOCK_NAME);
    let mut matched_ids = Vec::new();
    let mut all_actions = Vec::new();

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
        if eval_logic(rule, fields) {
            matched_ids.push(rule.id.clone());
            all_actions.extend(rule.actions.clone());
            if rule.stop_on_match && exec_mode == "first_match" {
                break;
            }
        }
    }
    (matched_ids, all_actions)
}

/// 执行动作列表，返回执行结果
pub fn execute_actions(actions: &[super::Action], mail_id: &str) -> Vec<(String, bool)> {
    let mut results = Vec::new();
    for action in actions {
        let ok = execute_single_action(action, mail_id);
        results.push((action.action_type.clone(), ok));
    }
    results
}

fn execute_single_action(action: &super::Action, mail_id: &str) -> bool {
    match action.action_type.as_str() {
        "move_to_folder" => {
            let folder = action.params.get("folder").cloned().unwrap_or_default();
            if folder.is_empty() {
                return false;
            }
            let store = crate::api::storage::ensure_store();
            match store {
                Ok(db) => {
                    let patch = crate::storage::MailPatch {
                        id: mail_id.to_string(),
                        is_read: None,
                        is_starred: None,
                        imap_flags: None,
                        folder: Some(folder),
                        tags: None,
                    };
                    db.patch_mail_meta(patch).is_ok()
                }
                Err(_) => false,
            }
        }
        "mark_read" => {
            let store = crate::api::storage::ensure_store();
            match store {
                Ok(db) => {
                    let patch = crate::storage::MailPatch {
                        id: mail_id.to_string(),
                        is_read: Some(true),
                        is_starred: None,
                        imap_flags: None,
                        folder: None,
                        tags: None,
                    };
                    db.patch_mail_meta(patch).is_ok()
                }
                Err(_) => false,
            }
        }
        "mark_unread" => {
            let store = crate::api::storage::ensure_store();
            match store {
                Ok(db) => {
                    let patch = crate::storage::MailPatch {
                        id: mail_id.to_string(),
                        is_read: Some(false),
                        is_starred: None,
                        imap_flags: None,
                        folder: None,
                        tags: None,
                    };
                    db.patch_mail_meta(patch).is_ok()
                }
                Err(_) => false,
            }
        }
        "star" => {
            let store = crate::api::storage::ensure_store();
            match store {
                Ok(db) => {
                    let patch = crate::storage::MailPatch {
                        id: mail_id.to_string(),
                        is_read: None,
                        is_starred: Some(true),
                        imap_flags: None,
                        folder: None,
                        tags: None,
                    };
                    db.patch_mail_meta(patch).is_ok()
                }
                Err(_) => false,
            }
        }
        "add_tag" => {
            let tag = action.params.get("tag").cloned().unwrap_or_default();
            if tag.is_empty() {
                return false;
            }
            // 读取当前 tags，追加
            let store = crate::api::storage::ensure_store();
            match store {
                Ok(db) => {
                    if let Ok(Some(mail)) = db.get_mail(mail_id) {
                        let mut tags = mail.tags;
                        if !tags.contains(&tag) {
                            tags.push(tag);
                        }
                        let patch = crate::storage::MailPatch {
                            id: mail_id.to_string(),
                            is_read: None,
                            is_starred: None,
                            imap_flags: None,
                            folder: None,
                            tags: Some(tags),
                        };
                        db.patch_mail_meta(patch).is_ok()
                    } else {
                        false
                    }
                }
                Err(_) => false,
            }
        }
        "delete" => {
            let store = crate::api::storage::ensure_store();
            match store {
                Ok(db) => db.delete_mail(mail_id.to_string()).is_ok(),
                Err(_) => false,
            }
        }
        _ => false,
    }
}

fn eval_logic(rule: &super::Rule, fields: &HashMap<String, String>) -> bool {
    match rule.logic.as_str() {
        "all" => rule
            .conditions
            .iter()
            .all(|c| super::matcher::evaluate_condition(c, fields)),
        "any" => rule
            .conditions
            .iter()
            .any(|c| super::matcher::evaluate_condition(c, fields)),
        "none" => !rule
            .conditions
            .iter()
            .any(|c| super::matcher::evaluate_condition(c, fields)),
        "not_all" => !rule
            .conditions
            .iter()
            .all(|c| super::matcher::evaluate_condition(c, fields)),
        _ => false,
    }
}

/// 设置规则启用状态（内存 + redb 双写）
pub fn set_enabled(id: &str, enabled: bool) -> bool {
    let updated = {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        match s.rules.get_mut(id) {
            Some(r) => {
                r.enabled = enabled;
                let snapshot = r.clone();
                s.rebuild_cache();
                Some(snapshot)
            }
            None => None,
        }
    };
    match updated {
        Some(rule) => {
            if let Ok(db) = crate::api::storage::ensure_store() {
                let _ = db.put_rule(&rule);
            }
            true
        }
        None => false,
    }
}

/// 清空规则（内存 + redb 双清）
pub fn clear_rules() {
    let ids: Vec<String> = {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        let ids = s.rules.keys().cloned().collect();
        s.rules.clear();
        s.sorted_cache.clear();
        ids
    };
    // 锁外删除持久化
    if let Ok(db) = crate::api::storage::ensure_store() {
        for id in &ids {
            let _ = db.delete_rule(id);
        }
    }
}

/// 更新规则（内存 + redb 双写）
pub fn update_rule(id: &str, patch: &HashMap<String, String>) -> bool {
    let updated = {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        let rule = match s.rules.get_mut(id) {
            Some(r) => r,
            None => return false,
        };
        if let Some(name) = patch.get("name") {
            rule.name = name.clone();
        }
        if let Some(t) = patch.get("type") {
            rule.rule_type = t.clone();
        }
        if let Some(st) = patch.get("status") {
            rule.status = st.clone();
        }
        if let Some(p) = patch.get("priority") {
            rule.priority = p.parse().unwrap_or(5);
        }
        if let Some(logic) = patch.get("logic") {
            rule.logic = logic.clone();
        }
        if let Some(en) = patch.get("enabled") {
            rule.enabled = en == "true";
        }
        if let Some(som) = patch.get("stop_on_match") {
            rule.stop_on_match = som == "true";
        }
        let snapshot = rule.clone();
        s.rebuild_cache();
        snapshot
    };
    if let Ok(db) = crate::api::storage::ensure_store() {
        let _ = db.put_rule(&updated);
    }
    true
}

/// 复制规则
pub fn duplicate_rule(id: &str, new_name: Option<&str>) -> Option<String> {
    let (new_id, dup) = {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        let source = s.rules.get(id)?.clone();
        let new_id = format!("{:x}", now());
        let mut dup = source;
        dup.id = new_id.clone();
        dup.name = new_name
            .map(|s| s.to_string())
            .unwrap_or_else(|| format!("{} (副本)", dup.name));
        dup.created_at = now();
        s.rules.insert(new_id.clone(), dup.clone());
        s.rebuild_cache();
        (new_id, dup)
    };
    if let Ok(db) = crate::api::storage::ensure_store() {
        let _ = db.put_rule(&dup);
    }
    Some(new_id)
}

/// 导出规则为 JSON（完整序列化，含 conditions/actions/folders）
pub fn export_rules() -> Result<String, String> {
    let store = super::get_store();
    let s = crate::read_or_recover(store, LOCK_NAME);
    let arr: Vec<serde_json::Value> = s
        .rules
        .values()
        .map(|r| serde_json::to_value(r).unwrap_or_default())
        .collect();
    serde_json::to_string(&arr).map_err(|e| format!("json: {e}"))
}

/// 从 JSON 导入规则（完整解析，含 conditions/actions/folders）
pub fn import_rules(json: &str) -> Result<usize, String> {
    let arr: Vec<super::Rule> =
        serde_json::from_str(json).map_err(|e| format!("json parse: {e}"))?;
    let count = arr.len();
    {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        for rule in &arr {
            s.rules.insert(rule.id.clone(), rule.clone());
        }
        s.rebuild_cache();
    }
    if let Ok(db) = crate::api::storage::ensure_store() {
        for rule in &arr {
            let _ = db.put_rule(rule);
        }
    }
    Ok(count)
}

/// 规则统计
pub fn get_stats() -> HashMap<String, u32> {
    let store = super::get_store();
    let s = crate::read_or_recover(store, LOCK_NAME);
    let mut stats = HashMap::new();
    stats.insert("total".to_string(), s.rules.len() as u32);
    let mut enabled = 0u32;
    let mut disabled = 0u32;
    for r in s.rules.values() {
        if r.enabled {
            enabled += 1;
        } else {
            disabled += 1;
        }
    }
    stats.insert("enabled".to_string(), enabled);
    stats.insert("disabled".to_string(), disabled);
    stats
}
