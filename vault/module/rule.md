# rule

> 规则引擎：条件匹配 + 动作执行

## 文件

- `mod.rs` — register(lua)
- `engine.rs` — 规则 CRUD + 执行
- `matcher.rs` — 条件匹配器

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
ext.rule.add_rule(rule)           → true
ext.rule.remove_rule(id)          → true
ext.rule.get_rule(id)             → Rule
ext.rule.get_rules()              → [id] (按优先级排序)
ext.rule.evaluate(id, mail)       → bool
ext.rule.execute(mail)            → {matched_ids, actions}
ext.rule.set_enabled(id, bool)    → true
```

## 设计模式

[[全局状态模式]]

## 关联

无外部模块依赖（self-contained）
