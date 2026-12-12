# rule-engine

> 最后核对：2026-12-12（依据：`rust/src/rule/engine.rs`、`rust/src/api/rule.rs`）

> 规则执行引擎

## 文件

`rust/src/rule/engine.rs` (419 行)

## Rust API（通过 flutter_rust_bridge 暴露，见 `rust/src/api/rule.rs`）

```
api_rule_add(rule_info)             → String
api_rule_get(id)                    → RuleInfo | nil
api_rule_list()                     → [id] (按优先级排序)
api_rule_delete(id)                 → bool
api_rule_update(id, patch)          → bool
api_rule_set_enabled(id, enabled)   → bool
api_rule_duplicate(id, new_name?)   → String | nil
api_rule_execute(fields, folder?, mode?, mail_id?) → 执行结果
api_rule_stats()                    → {total, enabled, disabled}
api_rule_export()                   → string
api_rule_import(json)               → count
api_rule_clear()                    → bool
```

引擎层签名：

- add_rule(rule: Rule) / remove_rule(id) -> bool / get_rule(id) -> Option<Rule> / get_rules() -> Vec<String>
- update_rule(id, patch: &HashMap<String, String>) -> bool / duplicate_rule(id, new_name?) -> Option<String>
- set_enabled(id, enabled) -> bool / clear_rules()
- evaluate(rule_id, fields, folder?) -> bool
- execute(fields, folder?, mode?) -> (Vec<String>, Vec<Action>)
- execute_actions(actions, mail_id) -> Vec<(String, bool)>
- export_rules() -> Result<String, String> / import_rules(json) -> Result<usize, String>
- get_stats() -> HashMap<String, u32>

> 需复核：原笔记列出的 `evaluate_smart_folder` 在仓库内不存在（全库检索无该标识符）；`get_stats()` 实际只返回 total / enabled / disabled 三项，没有 by_type / by_status。

## 执行模式

| 模式 | 行为 |
|------|------|
| first_match (默认) | 匹配第一条后 stop_on_match |
| all | 评估所有规则 |

## 逻辑组合

| logic | 含义 |
|-------|------|
| all | 所有条件都满足 |
| any | 任一条件满足 |
| none | 所有条件都不满足 |
| not_all | 不是所有条件都满足 |

## 关联

- [[rule]] — 父模块（结构定义）
- [[rule-matcher]] — 条件评估
