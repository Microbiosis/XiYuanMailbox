# rule

> 规则引擎：条件匹配 + 动作执行

## 文件

- `mod.rs` — register(lua)
- `engine.rs` — [[rule/engine]] 规则 CRUD + 执行 (510 行)
- `matcher.rs` — [[rule/matcher]] 条件匹配器 (122 行)

## 全局状态

`OnceLock<RwLock<RuleStore>>` — rules + sorted_cache

## 核心结构

```rust
struct Rule { id, name, priority, conditions, actions, enabled, ... }
struct Condition { field, operator, value, header }
struct Action { action_type, params }
```

## Lua API

```lua
-- CRUD
ext.rule.add_rule(rule)                   → true
ext.rule.remove_rule(id)                  → true
ext.rule.get_rule(id)                     → Rule
ext.rule.get_rules()                      → [id] (按优先级排序)
ext.rule.update_rule(rule)                → true
ext.rule.duplicate_rule(id)               → new_id
ext.rule.set_enabled(id, bool)            → true
ext.rule.clear_rules()                    → true

-- 执行
ext.rule.evaluate(id, mail)               → bool
ext.rule.execute(mail)                    → {matched_ids, actions}
ext.rule.evaluate_smart_folder(id, mail)  → bool

-- 导入导出
ext.rule.export_rules()                   → string
ext.rule.import_rules(data)               → true

-- 统计
ext.rule.get_stats()                      → {total, enabled, ...}
```

## 设计模式

[[全局状态模式]]

## 关联

无外部模块依赖（self-contained）
