// engine.rs — 规则执行引擎

use crate::now;
use mlua::{Lua, Result as LuaResult, Table, Value};
use std::collections::HashMap;

fn parse_rule(tbl: &Table) -> LuaResult<super::Rule> {
    let conditions: Vec<super::Condition> = if let Ok(ct) = tbl.get::<Table>("conditions") {
        (1i64..)
            .map_while(|i| {
                ct.get::<Table>(i).ok().map(|c| super::Condition {
                    field: c.get("field").unwrap_or_default(),
                    operator: c.get("operator").unwrap_or_else(|_| "contains".to_string()),
                    value: c.get("value").unwrap_or_default(),
                    header: c.get("header").ok(),
                })
            })
            .collect()
    } else {
        Vec::new()
    };
    let actions: Vec<super::Action> = if let Ok(at) = tbl.get::<Table>("actions") {
        (1i64..)
            .map_while(|i| {
                at.get::<Table>(i).ok().map(|a| super::Action {
                    action_type: a.get("type").unwrap_or_default(),
                    params: if let Ok(pt) = a.get::<Table>("params") {
                        let mut m = HashMap::new();
                        for (k, v) in pt.pairs::<String, String>().flatten() {
                            m.insert(k, v);
                        }
                        m
                    } else {
                        HashMap::new()
                    },
                })
            })
            .collect()
    } else {
        Vec::new()
    };
    let folders: Vec<String> = if let Ok(ft) = tbl.get::<Table>("folders") {
        (1i64..).map_while(|i| ft.get::<String>(i).ok()).collect()
    } else {
        Vec::new()
    };
    // 使用 Value 显式判断避免 Nil→bool 自动转换问题
    let enabled = match tbl.get::<mlua::Value>("enabled") {
        Ok(mlua::Value::Boolean(v)) => v,
        _ => true,
    };
    let stop_on_match = match tbl.get::<mlua::Value>("stop_on_match") {
        Ok(mlua::Value::Boolean(v)) => v,
        _ => true,
    };
    let created_at = match tbl.get::<mlua::Value>("created_at") {
        Ok(mlua::Value::Integer(n)) => n,
        _ => now(),
    };
    Ok(super::Rule {
        id: tbl.get("id").unwrap_or_else(|_| format!("{:x}", now())),
        name: tbl.get("name").unwrap_or_default(),
        rule_type: tbl.get("type").unwrap_or_else(|_| "inbox".to_string()),
        status: tbl.get("status").unwrap_or_else(|_| "enabled".to_string()),
        priority: tbl.get("priority").unwrap_or(5u8),
        logic: tbl.get("logic").unwrap_or_else(|_| "all".to_string()),
        conditions,
        actions,
        folders,
        stop_on_match,
        created_at,
        enabled,
    })
}

fn encode_rule(lua: &Lua, rule: &super::Rule) -> LuaResult<Table> {
    let t = lua.create_table()?;
    t.set("id", rule.id.as_str())?;
    t.set("name", rule.name.as_str())?;
    t.set("type", rule.rule_type.as_str())?;
    t.set("status", rule.status.as_str())?;
    t.set("priority", rule.priority)?;
    t.set("logic", rule.logic.as_str())?;
    t.set("stop_on_match", rule.stop_on_match)?;
    t.set("created_at", rule.created_at)?;
    t.set("enabled", rule.enabled)?;
    let conds = lua.create_table()?;
    for (i, c) in rule.conditions.iter().enumerate() {
        let ct = lua.create_table()?;
        ct.set("field", c.field.as_str())?;
        ct.set("operator", c.operator.as_str())?;
        ct.set("value", c.value.as_str())?;
        conds.set(i + 1, ct)?;
    }
    t.set("conditions", conds)?;
    let acts = lua.create_table()?;
    for (i, a) in rule.actions.iter().enumerate() {
        let at = lua.create_table()?;
        at.set("type", a.action_type.as_str())?;
        acts.set(i + 1, at)?;
    }
    t.set("actions", acts)?;
    let flds = lua.create_table()?;
    for (i, f) in rule.folders.iter().enumerate() {
        flds.set(i + 1, f.as_str())?;
    }
    t.set("folders", flds)?;
    Ok(t)
}

/// ext.rule.add_rule(rule_table) → bool
pub fn add_rule(_lua: &Lua, tbl: Table) -> LuaResult<Value> {
    let rule = parse_rule(&tbl)?;
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let id = rule.id.clone();
    s.rules.insert(id, rule);
    s.rebuild_cache();
    Ok(Value::Boolean(true))
}

/// ext.rule.remove_rule(id) → bool
pub fn remove_rule(_lua: &Lua, id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let removed = s.rules.remove(&id).is_some();
    if removed {
        s.rebuild_cache();
    }
    Ok(Value::Boolean(removed))
}

/// ext.rule.get_rule(id) → rule_table | nil
pub fn get_rule(lua: &Lua, id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    match s.rules.get(&id) {
        Some(r) => Ok(Value::Table(encode_rule(lua, r)?)),
        None => Ok(Value::Nil),
    }
}

/// ext.rule.get_rules(filter?) → {id1, id2, ...}
pub fn get_rules(lua: &Lua, filter: Option<Table>) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    let tbl = lua.create_table()?;
    let mut idx = 0i64;
    for id in &s.sorted_cache {
        let r = match s.rules.get(id) {
            Some(r) => r,
            None => continue,
        };
        if let Some(ref f) = filter {
            if let Ok(st) = f.get::<String>("status")
                && r.status != st {
                    continue;
                }
            if let Ok(tp) = f.get::<String>("type")
                && r.rule_type != tp {
                    continue;
                }
            if let Ok(en) = f.get::<bool>("enabled")
                && r.enabled != en {
                    continue;
                }
            if let Ok(fld) = f.get::<String>("folder")
                && !r.folders.is_empty() && !r.folders.contains(&fld) {
                    continue;
                }
        }
        idx += 1;
        tbl.set(idx, id.as_str())?;
    }
    Ok(Value::Table(tbl))
}

/// ext.rule.evaluate(rule_id, mail, folder?) → bool
pub fn evaluate(
    _lua: &Lua,
    (rule_id, mail, folder): (String, Table, Option<String>),
) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    let rule = match s.rules.get(&rule_id) {
        Some(r) => r,
        None => return Ok(Value::Boolean(false)),
    };
    if !rule.enabled || rule.status != "enabled" {
        return Ok(Value::Boolean(false));
    }
    if let Some(ref f) = folder
        && !rule.folders.is_empty() && !rule.folders.contains(f) {
            return Ok(Value::Boolean(false));
        }
    let matched = match rule.logic.as_str() {
        "all" => rule
            .conditions
            .iter()
            .all(|c| super::matcher::evaluate_condition(c, &mail)),
        "any" => rule
            .conditions
            .iter()
            .any(|c| super::matcher::evaluate_condition(c, &mail)),
        "none" => !rule
            .conditions
            .iter()
            .any(|c| super::matcher::evaluate_condition(c, &mail)),
        "not_all" => !rule
            .conditions
            .iter()
            .all(|c| super::matcher::evaluate_condition(c, &mail)),
        _ => false,
    };
    Ok(Value::Boolean(matched))
}

/// ext.rule.execute(mail, folder?, mode?) → {matched_ids, actions}
pub fn execute(
    lua: &Lua,
    (mail, folder, mode): (Table, Option<String>, Option<String>),
) -> LuaResult<Value> {
    let exec_mode = mode.unwrap_or_else(|| "first_match".to_string());
    let store = super::get_store();
    let s = store.read().unwrap();
    let mut matched_ids = Vec::new();
    let mut action_results = Vec::new();

    for id in &s.sorted_cache {
        let rule = match s.rules.get(id) {
            Some(r) => r,
            None => continue,
        };
        if !rule.enabled || rule.status != "enabled" {
            continue;
        }
        if let Some(ref f) = folder
            && !rule.folders.is_empty() && !rule.folders.contains(f) {
                continue;
            }
        let matched = match rule.logic.as_str() {
            "all" => rule
                .conditions
                .iter()
                .all(|c| super::matcher::evaluate_condition(c, &mail)),
            "any" => rule
                .conditions
                .iter()
                .any(|c| super::matcher::evaluate_condition(c, &mail)),
            "none" => !rule
                .conditions
                .iter()
                .any(|c| super::matcher::evaluate_condition(c, &mail)),
            "not_all" => !rule
                .conditions
                .iter()
                .all(|c| super::matcher::evaluate_condition(c, &mail)),
            _ => false,
        };
        if matched {
            matched_ids.push(rule.id.clone());
            for action in &rule.actions {
                let at = lua.create_table()?;
                at.set("type", action.action_type.as_str())?;
                action_results.push(at);
            }
            if rule.stop_on_match && exec_mode == "first_match" {
                break;
            }
        }
    }

    let result = lua.create_table()?;
    let ids_tbl = lua.create_table()?;
    for (i, id) in matched_ids.iter().enumerate() {
        ids_tbl.set(i + 1, id.as_str())?;
    }
    result.set("matched_ids", ids_tbl)?;
    let acts_tbl = lua.create_table()?;
    for (i, act) in action_results.iter().enumerate() {
        acts_tbl.set(i + 1, act.clone())?;
    }
    result.set("actions", acts_tbl)?;
    Ok(Value::Table(result))
}

/// ext.rule.set_enabled(id, enabled) → bool
pub fn set_enabled(_lua: &Lua, (id, enabled): (String, bool)) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if let Some(r) = s.rules.get_mut(&id) {
        r.enabled = enabled;
        s.rebuild_cache();
        Ok(Value::Boolean(true))
    } else {
        Ok(Value::Boolean(false))
    }
}

/// ext.rule.evaluate_smart_folder(mail, conditions_table) → bool
/// 直接评估内联条件，无需预先注册规则。
/// 替代 Lua XiYuanSmartFolder.lua (678行)
pub fn evaluate_smart_folder(
    _lua: &Lua,
    (mail, conditions): (Table, Table),
) -> LuaResult<Value> {
    let logic: String = conditions.get("logic").unwrap_or_else(|_| "all".to_string());
    let cond_list: Vec<super::Condition> = if let Ok(ct) = conditions.get::<Table>("conditions")
    {
        (1i64..)
            .map_while(|i| {
                ct.get::<Table>(i).ok().map(|c| super::Condition {
                    field: c.get("field").unwrap_or_default(),
                    operator: c.get("operator").unwrap_or_else(|_| "contains".to_string()),
                    value: c.get("value").unwrap_or_default(),
                    header: c.get("header").ok(),
                })
            })
            .collect()
    } else {
        Vec::new()
    };
    if cond_list.is_empty() {
        return Ok(Value::Boolean(true));
    }
    let matched = match logic.as_str() {
        "all" => cond_list.iter().all(|c| super::matcher::evaluate_condition(c, &mail)),
        "any" => cond_list.iter().any(|c| super::matcher::evaluate_condition(c, &mail)),
        "none" => !cond_list.iter().any(|c| super::matcher::evaluate_condition(c, &mail)),
        _ => cond_list.iter().all(|c| super::matcher::evaluate_condition(c, &mail)),
    };
    Ok(Value::Boolean(matched))
}

/// ext.rule.clear_rules()
pub fn clear_rules(_lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    s.rules.clear();
    s.sorted_cache.clear();
    Ok(Value::Boolean(true))
}

/// ext.rule.update_rule(id, patch_table) → bool
pub fn update_rule(_lua: &Lua, (id, patch): (String, Table)) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let rule = match s.rules.get_mut(&id) {
        Some(r) => r,
        None => return Ok(Value::Boolean(false)),
    };
    if let Ok(name) = patch.get::<String>("name") { rule.name = name; }
    if let Ok(t) = patch.get::<String>("type") { rule.rule_type = t; }
    if let Ok(st) = patch.get::<String>("status") { rule.status = st; }
    if let Ok(p) = patch.get::<u8>("priority") { rule.priority = p; }
    if let Ok(logic) = patch.get::<String>("logic") { rule.logic = logic; }
    if let Ok(en) = patch.get::<bool>("enabled") { rule.enabled = en; }
    if let Ok(som) = patch.get::<bool>("stop_on_match") { rule.stop_on_match = som; }
    if let Ok(ct) = patch.get::<Table>("conditions") {
        rule.conditions = (1i64..)
            .map_while(|i| {
                ct.get::<Table>(i).ok().map(|c| super::Condition {
                    field: c.get("field").unwrap_or_default(),
                    operator: c.get("operator").unwrap_or_else(|_| "contains".to_string()),
                    value: c.get("value").unwrap_or_default(),
                    header: c.get("header").ok(),
                })
            })
            .collect();
    }
    if let Ok(at) = patch.get::<Table>("actions") {
        rule.actions = (1i64..)
            .map_while(|i| {
                at.get::<Table>(i).ok().map(|a| super::Action {
                    action_type: a.get("type").unwrap_or_default(),
                    params: if let Ok(pt) = a.get::<Table>("params") {
                        let mut m = HashMap::new();
                        for (k, v) in pt.pairs::<String, String>().flatten() { m.insert(k, v); }
                        m
                    } else {
                        HashMap::new()
                    },
                })
            })
            .collect();
    }
    s.rebuild_cache();
    Ok(Value::Boolean(true))
}

/// ext.rule.duplicate_rule(id, new_name?) → new_id | nil
pub fn duplicate_rule(lua: &Lua, (id, new_name): (String, Option<String>)) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let source = match s.rules.get(&id) {
        Some(r) => r.clone(),
        None => return Ok(Value::Nil),
    };
    let new_id = format!("{:x}", now());
    let mut dup = source;
    dup.id = new_id.clone();
    dup.name = new_name.unwrap_or_else(|| format!("{} (副本)", dup.name));
    dup.created_at = now();
    s.rules.insert(new_id.clone(), dup);
    s.rebuild_cache();
    Ok(Value::String(lua.create_string(&new_id)?))
}

/// ext.rule.export_rules() → JSON string
pub fn export_rules(lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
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
        let conds: Vec<serde_json::Value> = r.conditions.iter().map(|c| {
            let mut co = serde_json::Map::new();
            co.insert("field".into(), serde_json::Value::String(c.field.clone()));
            co.insert("operator".into(), serde_json::Value::String(c.operator.clone()));
            co.insert("value".into(), serde_json::Value::String(c.value.clone()));
            serde_json::Value::Object(co)
        }).collect();
        obj.insert("conditions".into(), serde_json::Value::Array(conds));
        let acts: Vec<serde_json::Value> = r.actions.iter().map(|a| {
            let mut ao = serde_json::Map::new();
            ao.insert("type".into(), serde_json::Value::String(a.action_type.clone()));
            serde_json::Value::Object(ao)
        }).collect();
        obj.insert("actions".into(), serde_json::Value::Array(acts));
        serde_json::Value::Object(obj)
    }).collect();
    let json = serde_json::to_string(&arr)
        .map_err(|e| mlua::Error::external(format!("json: {e}")))?;
    Ok(Value::String(lua.create_string(&json)?))
}

/// ext.rule.import_rules(json_string) → count
pub fn import_rules(_lua: &Lua, json: String) -> LuaResult<Value> {
    let arr: Vec<serde_json::Value> = serde_json::from_str(&json)
        .map_err(|e| mlua::Error::external(format!("json parse: {e}")))?;
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let mut count = 0i64;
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
            conditions: item.get("conditions").and_then(|v| v.as_array()).map(|arr| {
                arr.iter().filter_map(|c| Some(super::Condition {
                    field: c.get("field")?.as_str()?.to_string(),
                    operator: c.get("operator").and_then(|v| v.as_str()).unwrap_or("contains").to_string(),
                    value: c.get("value").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                    header: c.get("header").and_then(|v| v.as_str()).map(|s| s.to_string()),
                })).collect()
            }).unwrap_or_default(),
            actions: item.get("actions").and_then(|v| v.as_array()).map(|arr| {
                arr.iter().filter_map(|a| Some(super::Action {
                    action_type: a.get("type")?.as_str()?.to_string(),
                    params: HashMap::new(),
                })).collect()
            }).unwrap_or_default(),
            folders: Vec::new(),
            stop_on_match: item.get("stop_on_match").and_then(|v| v.as_bool()).unwrap_or(true),
            created_at: item.get("created_at").and_then(|v| v.as_i64()).unwrap_or_else(now),
            enabled: item.get("enabled").and_then(|v| v.as_bool()).unwrap_or(true),
        };
        s.rules.insert(id, rule);
        count += 1;
    }
    s.rebuild_cache();
    Ok(Value::Integer(count))
}

/// ext.rule.get_stats() → {total, enabled, disabled, by_type, by_status}
pub fn get_stats(lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    let total = s.rules.len();
    let enabled = s.rules.values().filter(|r| r.enabled).count();
    let disabled = total - enabled;
    let by_type = lua.create_table()?;
    let by_status = lua.create_table()?;
    for r in s.rules.values() {
        let t: i64 = by_type.get(r.rule_type.as_str()).unwrap_or(0);
        by_type.set(r.rule_type.as_str(), t + 1)?;
        let st: i64 = by_status.get(r.status.as_str()).unwrap_or(0);
        by_status.set(r.status.as_str(), st + 1)?;
    }
    let result = lua.create_table()?;
    result.set("total", total as i64)?;
    result.set("enabled", enabled as i64)?;
    result.set("disabled", disabled as i64)?;
    result.set("by_type", by_type)?;
    result.set("by_status", by_status)?;
    Ok(Value::Table(result))
}
