# rule/engine

> 规则执行引擎

## 文件

`rule/engine.rs` (510 行)

## Rust API（通过 flutter_rust_bridge 暴露）

```
-- CRUD
add_rule(rule_table)                → bool
remove_rule(id)                     → bool
get_rule(id)                        → Rule | nil
get_rules(filter?)                  → [id] (按优先级排序)
update_rule(id, patch_table)        → bool
duplicate_rule(id, new_name?)       → new_id | nil
set_enabled(id, enabled)            → bool
clear_rules()                       → true

-- 执行
evaluate(rule_id, mail, folder?)    → bool
execute(mail, folder?, mode?)       → {matched_ids, actions}
evaluate_smart_folder(mail, conds)  → bool

-- 导入导出
export_rules()                      → JSON string
import_rules(json_string)           → count

-- 统计
get_stats()                         → {total, enabled, disabled, by_type, by_status}
```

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
- [[rule/matcher]] — 条件评估
