# rule

> 最后核对：2026-12-12（依据：`rust/src/rule/mod.rs`、`rust/src/rule/engine.rs`、`rust/src/rule/matcher.rs`、`rust/src/api/rule.rs`）

> 规则引擎：条件匹配 + 动作执行

## 文件

- `rust/src/rule/mod.rs` — 模块导出 + 数据结构 (108 行)
- `rust/src/rule/engine.rs` — [[rule-engine]] 规则 CRUD + 执行 (419 行)
- `rust/src/rule/matcher.rs` — [[rule-matcher]] 条件匹配器 (86 行)

## 全局状态

`OnceLock<RwLock<RuleStore>>` — rules + sorted_cache

## 核心结构

```rust
struct Rule { id, name, rule_type, status, priority, logic, conditions, actions, folders, stop_on_match, created_at, enabled }
struct Condition { field, operator, value, header }
struct Action { action_type, params }
```

## Rust API

通过 flutter_rust_bridge 暴露（`rust/src/api/rule.rs`）：

```
api_rule_add(rule)                → String
api_rule_get(id)                  → RuleInfo | nil
api_rule_list()                   → [id] (按优先级排序)
api_rule_delete(id)               → bool
api_rule_update(id, patch)        → bool
api_rule_set_enabled(id, enabled) → bool
api_rule_duplicate(id, new_name?) → String | nil
api_rule_execute(fields, folder?, mode?, mail_id?) → 执行结果
api_rule_stats()                  → {total, enabled, disabled}
api_rule_export()                 → string
api_rule_import(json)             → count
api_rule_clear()                  → bool
```

引擎层函数（`rust/src/rule/engine.rs`）：add_rule / remove_rule / get_rule / get_rules / update_rule / duplicate_rule / set_enabled / clear_rules / evaluate / execute / execute_actions / export_rules / import_rules / get_stats。

## 设计模式

[[全局状态模式]]

## 关联

- `crate::api::storage` — 规则通过 redb 持久化（`ensure_store()`）

> 需复核：原笔记写「无外部模块依赖（self-contained）」，实际本模块依赖 `crate::api::storage` 做持久化。
