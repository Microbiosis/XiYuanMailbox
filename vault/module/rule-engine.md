# rule/engine

> 规则执行引擎

## 文件

`rule/engine.rs` (510 行)

## Lua API

```lua
-- CRUD
ext.rule.add_rule(rule_table)                → bool
ext.rule.remove_rule(id)                     → bool
ext.rule.get_rule(id)                        → Rule | nil
ext.rule.get_rules(filter?)                  → [id] (按优先级排序)
ext.rule.update_rule(id, patch_table)        → bool
ext.rule.duplicate_rule(id, new_name?)       → new_id | nil
ext.rule.set_enabled(id, enabled)            → bool
ext.rule.clear_rules()                       → true

-- 执行
ext.rule.evaluate(rule_id, mail, folder?)    → bool
ext.rule.execute(mail, folder?, mode?)       → {matched_ids, actions}
ext.rule.evaluate_smart_folder(mail, conds)  → bool

-- 导入导出
ext.rule.export_rules()                      → JSON string
ext.rule.import_rules(json_string)           → count

-- 统计
ext.rule.get_stats()                         → {total, enabled, disabled, by_type, by_status}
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

- [[rule]] — 父模块（结构定义 + Lua 注册）
- [[rule/matcher]] — 条件评估
