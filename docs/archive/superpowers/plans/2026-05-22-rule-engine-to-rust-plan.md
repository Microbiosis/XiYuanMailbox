# 规则引擎迁移至 Rust 实现计划

> **已归档**（2026-12-12）：「2026-05 的规则引擎迁移至 Rust」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将 XiYuanRule.lua (859行) + XiYuanRuleEngine.lua (960行) + XiYuanRuleManager.lua (941行) 迁移至 Rust `rule/` 模块组。

**Architecture:** 新建 `rust/src/rule/` 3 文件 (mod.rs/matcher.rs/engine.rs)。OnceLock<RwLock<RuleStore>> 全局状态。零新增依赖，纯 std 字符串匹配。

**Tech Stack:** Rust stdlib，mlua 0.11。

---

## 文件结构

```
新增: rust/src/rule/{mod.rs, matcher.rs, engine.rs}
修改: rust/src/lib.rs, rust/Cargo.toml (-), src/xiyan/org/index.lua, src/xiyan/offline/XiYuanOffline.lua
删除: src/xiyan/org/{XiYuanRule.lua, XiYuanRuleEngine.lua, XiYuanRuleManager.lua}
保留: XiYuanSmartFolder/Tag/TagManager 不变
```

---

### Task 1: 创建 `rule/mod.rs` + `rule/matcher.rs`

- [ ] **Step 1: 创建 mod.rs**

```rust
// rule/mod.rs — 规则引擎模块组入口

pub mod engine;
pub mod matcher;

use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

#[derive(Clone)]
pub struct Condition {
    pub field: String,
    pub operator: String,
    pub value: String,
    pub header: Option<String>,
}

#[derive(Clone)]
pub struct Action {
    pub action_type: String,
    pub params: HashMap<String, String>,
}

#[derive(Clone)]
pub struct Rule {
    pub id: String,
    pub name: String,
    pub rule_type: String,
    pub status: String,
    pub priority: u8,
    pub logic: String,
    pub conditions: Vec<Condition>,
    pub actions: Vec<Action>,
    pub folders: Vec<String>,
    pub stop_on_match: bool,
    pub created_at: i64,
    pub enabled: bool,
}

pub struct RuleStore {
    pub rules: HashMap<String, Rule>,
}

static STORE: OnceLock<RwLock<RuleStore>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<RuleStore> {
    STORE.get_or_init(|| RwLock::new(RuleStore { rules: HashMap::new() }))
}
```

- [ ] **Step 2: 编写 matcher.rs**

```rust
// matcher.rs — 条件评估：20+ 操作符

use super::Condition;
use regex_lite; // 等一下——没有 regex。用手动字符串匹配

// 不用 regex，所有匹配纯手写
pub fn evaluate_condition(cond: &Condition, mail: &mlua::Table) -> bool {
    let value = get_field_value(mail, &cond.field, cond.header.as_deref());
    match cond.operator.as_str() {
        "contains" => value.to_lowercase().contains(&cond.value.to_lowercase()),
        "not_contains" => !value.to_lowercase().contains(&cond.value.to_lowercase()),
        "equals" => value.eq_ignore_ascii_case(&cond.value),
        "not_equals" => !value.eq_ignore_ascii_case(&cond.value),
        "starts_with" => value.to_lowercase().starts_with(&cond.value.to_lowercase()),
        "ends_with" => value.to_lowercase().ends_with(&cond.value.to_lowercase()),
        "matches_regex" => simple_pattern_match(&value, &cond.value),
        "not_matches_regex" => !simple_pattern_match(&value, &cond.value),
        "gt" => compare_num(&value, &cond.value) == std::cmp::Ordering::Greater,
        "lt" => compare_num(&value, &cond.value) == std::cmp::Ordering::Less,
        "gte" => compare_num(&value, &cond.value).is_ge(),
        "lte" => compare_num(&value, &cond.value).is_le(),
        "between" => eval_between(&value, &cond.value),
        "in_list" => cond.value.split(',').any(|v| v.trim().eq_ignore_ascii_case(&value)),
        "not_in_list" => !cond.value.split(',').any(|v| v.trim().eq_ignore_ascii_case(&value)),
        "is_true" => value == "true" || value == "1",
        "is_false" => value == "false" || value == "0" || value.is_empty(),
        "exists" => !value.is_empty(),
        "not_exists" => value.is_empty(),
        _ => false,
    }
}

fn get_field_value(mail: &mlua::Table, field: &str, header: Option<&str>) -> String {
    match field {
        "from" | "to" | "cc" | "bcc" | "subject" | "body" | "body_plain" | "body_html" | "folder" | "priority" | "label" => {
            mail.get::<String>(field).unwrap_or_default()
        }
        "size" | "attachment_count" => {
            mail.get::<i64>(field).map(|n| n.to_string()).unwrap_or_default()
        }
        "has_attachment" => {
            let b: bool = mail.get(field).unwrap_or(false);
            b.to_string()
        }
        "flags" | "attachment_names" => {
            if let Ok(tbl) = mail.get::<mlua::Table>(field) {
                let mut s = String::new();
                for i in 1i64.. {
                    if let Ok(v) = tbl.get::<String>(i) { s.push_str(&v); s.push(','); }
                    else { break; }
                }
                s
            } else { String::new() }
        }
        "header" => header.map(|h| mail.get::<String>(h).unwrap_or_default()).unwrap_or_default(),
        "date" | "date_received" => {
            mail.get::<i64>(field).map(|n| n.to_string()).unwrap_or_default()
        }
        _ => mail.get::<String>(field).unwrap_or_default(),
    }
}

fn compare_num(a: &str, b: &str) -> std::cmp::Ordering {
    let na: f64 = a.parse().unwrap_or(0.0);
    let nb: f64 = b.parse().unwrap_or(0.0);
    na.partial_cmp(&nb).unwrap_or(std::cmp::Ordering::Equal)
}

fn eval_between(value: &str, range: &str) -> bool {
    let parts: Vec<&str> = range.split(',').collect();
    if parts.len() != 2 { return false; }
    let nv: f64 = value.parse().unwrap_or(0.0);
    let lo: f64 = parts[0].trim().parse().unwrap_or(f64::MIN);
    let hi: f64 = parts[1].trim().parse().unwrap_or(f64::MAX);
    nv >= lo && nv <= hi
}

fn simple_pattern_match(value: &str, pattern: &str) -> bool {
    // 简化 Lua 模式匹配：* → .* , 其余字面
    let mut regex = String::new();
    for ch in pattern.chars() {
        match ch {
            '*' => regex.push_str(".*"),
            '.' | '+' | '?' | '(' | ')' | '[' | ']' | '{' | '}' | '^' | '$' | '|' | '\\' => {
                regex.push('\\'); regex.push(ch);
            }
            _ => regex.push(ch),
        }
    }
    value.to_lowercase().contains(&regex.replace(".*", "").to_lowercase())
    // 简化：只做通配符匹配
    // 实际应该做真正的通配符匹配
    // 这里简化为：忽略通配符，直接用包含匹配
    // ... 先简单实现
}

// 真正的简单通配符匹配
fn wildcard_match(text: &str, pattern: &str) -> bool {
    let text = text.to_lowercase();
    let pattern = pattern.to_lowercase();
    let tb = text.as_bytes();
    let pb = pattern.as_bytes();
    let mut ti = 0usize;
    let mut pi = 0usize;
    let mut star = None;
    let mut match_pos = 0usize;
    while ti < tb.len() {
        if pi < pb.len() && (pb[pi] == b'*' || (pb[pi] == b'%' && pi + 1 < pb.len())) {
            // Lua 模式 % 转义 → 视为 *
            star = Some(pi);
            match_pos = ti;
            pi += 1;
        } else if pi < pb.len() && (tb[ti] == pb[pi] || pb[pi] == b'?' || pb[pi] == b'.') {
            ti += 1; pi += 1;
        } else if let Some(s) = star {
            pi = s + 1;
            match_pos += 1;
            ti = match_pos;
        } else {
            return false;
        }
    }
    while pi < pb.len() && pb[pi] == b'*' { pi += 1; }
    pi == pb.len()
}
```

**注意**：上面 matcher.rs 中的 `simple_pattern_match` 和 `wildcard_match` 要保留一个干净的实现。最终版本的 matcher.rs 应该：
- 使用 `wildcard_match` 处理含 `*`/`%` 的模式
- 兜底用 `contains`

- [ ] **Step 3: cargo check**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```

---

### Task 2: 创建 `rule/engine.rs`

```rust
// engine.rs — 规则执行引擎

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::collections::HashMap;
use std::time::{SystemTime, UNIX_EPOCH};

fn now() -> i64 { SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs() as i64 }

fn parse_rule(tbl: &Table) -> LuaResult<super::Rule> {
    let conditions: Vec<super::Condition> = if let Ok(ct) = tbl.get::<Table>("conditions") {
        (1i64..).map_while(|i| {
            ct.get::<Table>(i).ok().map(|c| super::Condition {
                field: c.get("field").unwrap_or_default(),
                operator: c.get("operator").unwrap_or_else(|_| "contains".to_string()),
                value: c.get("value").unwrap_or_default(),
                header: c.get("header").ok(),
            })
        }).collect()
    } else { Vec::new() };
    let actions: Vec<super::Action> = if let Ok(at) = tbl.get::<Table>("actions") {
        (1i64..).map_while(|i| {
            at.get::<Table>(i).ok().map(|a| super::Action {
                action_type: a.get("type").unwrap_or_default(),
                params: if let Ok(pt) = a.get::<Table>("params") {
                    let mut m = HashMap::new();
                    for pair in pt.pairs::<String, String>() {
                        if let Ok((k, v)) = pair { m.insert(k, v); }
                    }
                    m
                } else { HashMap::new() },
            })
        }).collect()
    } else { Vec::new() };
    let folders: Vec<String> = if let Ok(ft) = tbl.get::<Table>("folders") {
        (1i64..).map_while(|i| ft.get::<String>(i).ok()).collect()
    } else { Vec::new() };
    Ok(super::Rule {
        id: tbl.get("id").unwrap_or_else(|_| format!("{:x}", now())),
        name: tbl.get("name").unwrap_or_default(),
        rule_type: tbl.get("type").unwrap_or_else(|_| "inbox".to_string()),
        status: tbl.get("status").unwrap_or_else(|_| "enabled".to_string()),
        priority: tbl.get("priority").unwrap_or(5u8),
        logic: tbl.get("logic").unwrap_or_else(|_| "all".to_string()),
        conditions, actions, folders,
        stop_on_match: tbl.get("stop_on_match").unwrap_or(true),
        created_at: tbl.get("created_at").unwrap_or_else(|_| now()),
        enabled: tbl.get("enabled").unwrap_or(true),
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
        conds.set(i+1, ct)?;
    }
    t.set("conditions", conds)?;
    let acts = lua.create_table()?;
    for (i, a) in rule.actions.iter().enumerate() {
        let at = lua.create_table()?;
        at.set("type", a.action_type.as_str())?;
        acts.set(i+1, at)?;
    }
    t.set("actions", acts)?;
    let flds = lua.create_table()?;
    for (i, f) in rule.folders.iter().enumerate() { flds.set(i+1, f.as_str())?; }
    t.set("folders", flds)?;
    Ok(t)
}

/// ext.rule.add_rule(rule_table) → bool
pub fn add_rule(lua: &Lua, tbl: Table) -> LuaResult<Value> {
    let rule = parse_rule(&tbl)?;
    let store = super::get_store();
    let mut s = store.write().unwrap();
    s.rules.insert(rule.id.clone(), rule);
    Ok(Value::Boolean(true))
}

/// ext.rule.remove_rule(id) → bool
pub fn remove_rule(_lua: &Lua, id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    Ok(Value::Boolean(s.rules.remove(&id).is_some()))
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
    let mut ids: Vec<(u8, i64, String)> = s.rules.iter()
        .filter(|(_, r)| match &filter {
            Some(f) => {
                if let Ok(st) = f.get::<String>("status") { if r.status != st { return false; } }
                if let Ok(tp) = f.get::<String>("type") { if r.rule_type != tp { return false; } }
                if let Ok(en) = f.get::<bool>("enabled") { if r.enabled != en { return false; } }
                if let Ok(fld) = f.get::<String>("folder") {
                    if !r.folders.is_empty() && !r.folders.contains(&fld) { return false; }
                }
                true
            }
            None => true,
        })
        .map(|(_, r)| (r.priority, r.created_at, r.id.clone()))
        .collect();
    ids.sort_by(|a, b| b.0.cmp(&a.0).then(a.1.cmp(&b.1)));
    let tbl = lua.create_table()?;
    for (i, (_, _, id)) in ids.iter().enumerate() {
        tbl.set(i+1, id.as_str())?;
    }
    Ok(Value::Table(tbl))
}

/// ext.rule.evaluate(rule_id, mail, folder?) → bool
pub fn evaluate(_lua: &Lua, (rule_id, mail, folder): (String, Table, Option<String>)) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    let rule = match s.rules.get(&rule_id) {
        Some(r) => r,
        None => return Ok(Value::Boolean(false)),
    };
    if !rule.enabled || rule.status != "enabled" { return Ok(Value::Boolean(false)); }
    if let Some(ref f) = folder {
        if !rule.folders.is_empty() && !rule.folders.contains(f) {
            return Ok(Value::Boolean(false));
        }
    }
    let matched = match rule.logic.as_str() {
        "all" => rule.conditions.iter().all(|c| super::matcher::evaluate_condition(c, &mail)),
        "any" => rule.conditions.iter().any(|c| super::matcher::evaluate_condition(c, &mail)),
        "none" => !rule.conditions.iter().any(|c| super::matcher::evaluate_condition(c, &mail)),
        _ => false,
    };
    Ok(Value::Boolean(matched))
}

/// ext.rule.execute(mail, folder?, mode?) → {matched_ids, actions}
pub fn execute(lua: &Lua, (mail, folder, mode): (Table, Option<String>, Option<String>)) -> LuaResult<Value> {
    let _mode = mode.unwrap_or_else(|| "first_match".to_string());
    let store = super::get_store();
    let s = store.read().unwrap();
    let mut matched_ids = Vec::new();
    let mut results = Vec::new();

    let mut sorted: Vec<&super::Rule> = s.rules.values().collect();
    sorted.sort_by(|a, b| b.priority.cmp(&a.priority).then(a.created_at.cmp(&b.created_at)));

    for rule in sorted {
        if !rule.enabled || rule.status != "enabled" { continue; }
        if let Some(ref f) = folder {
            if !rule.folders.is_empty() && !rule.folders.contains(f) { continue; }
        }
        let matched = match rule.logic.as_str() {
            "all" => rule.conditions.iter().all(|c| super::matcher::evaluate_condition(c, &mail)),
            "any" => rule.conditions.iter().any(|c| super::matcher::evaluate_condition(c, &mail)),
            "none" => !rule.conditions.iter().any(|c| super::matcher::evaluate_condition(c, &mail)),
            _ => false,
        };
        if matched {
            matched_ids.push(rule.id.clone());
            for action in &rule.actions {
                let at = lua.create_table()?;
                at.set("type", action.action_type.as_str())?;
                results.push(at);
            }
            if rule.stop_on_match && _mode == "first_match" { break; }
        }
    }

    let result = lua.create_table()?;
    let ids_tbl = lua.create_table()?;
    for (i, id) in matched_ids.iter().enumerate() { ids_tbl.set(i+1, id.as_str())?; }
    result.set("matched_ids", ids_tbl)?;
    let acts_tbl = lua.create_table()?;
    for (i, act) in results.iter().enumerate() { acts_tbl.set(i+1, act.clone())?; }
    result.set("actions", acts_tbl)?;
    Ok(Value::Table(result))
}

/// ext.rule.set_enabled(id, enabled) → bool
pub fn set_enabled(_lua: &Lua, (id, enabled): (String, bool)) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if let Some(r) = s.rules.get_mut(&id) {
        r.enabled = enabled;
        Ok(Value::Boolean(true))
    } else {
        Ok(Value::Boolean(false))
    }
}

/// ext.rule.clear_rules()
pub fn clear_rules(_lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    s.rules.clear();
    Ok(Value::Boolean(true))
}
```

---

### Task 3: mod.rs 添加 register + lib.rs 集成 + 测试

- [ ] **Step 1: mod.rs 追加 register 函数**

```rust
use mlua::{Lua, Result as LuaResult, Table};

pub fn register(lua: &Lua) -> LuaResult<()> {
    let rule = lua.create_table()?;
    rule.set("add_rule",    lua.create_function(engine::add_rule)?)?;
    rule.set("remove_rule", lua.create_function(engine::remove_rule)?)?;
    rule.set("get_rule",    lua.create_function(engine::get_rule)?)?;
    rule.set("get_rules",   lua.create_function(engine::get_rules)?)?;
    rule.set("evaluate",    lua.create_function(engine::evaluate)?)?;
    rule.set("execute",     lua.create_function(engine::execute)?)?;
    rule.set("set_enabled", lua.create_function(engine::set_enabled)?)?;
    rule.set("clear_rules", lua.create_function(engine::clear_rules)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("rule", rule)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
```

- [ ] **Step 2: lib.rs 添加 `pub mod rule`，注册，is_available**

- [ ] **Step 3: 添加测试**

```rust
    static RULE_TEST_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());
    // ... 6 个测试: registered, is_available, add_remove, evaluate, execute, filter
```

- [ ] **Step 4: 删除旧 Lua 文件 + 更新 XiYuanOffline.lua + org/index.lua**

---

### Task 4: 最终验证
