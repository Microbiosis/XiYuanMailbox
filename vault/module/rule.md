# rule

> 规则引擎：条件匹配 + 动作执行

## 文件

- `mod.rs` — 模块导出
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

## Rust API（通过 flutter_rust_bridge 暴露）

```
-- CRUD
add_rule(rule)                   → true
remove_rule(id)                  → true
get_rule(id)                     → Rule
get_rules()                      → [id] (按优先级排序)
update_rule(rule)                → true
duplicate_rule(id)               → new_id
set_enabled(id, bool)            → true
clear_rules()                    → true

-- 执行
evaluate(id, mail)               → bool
execute(mail)                    → {matched_ids, actions}
evaluate_smart_folder(id, mail)  → bool

-- 导入导出
export_rules()                   → string
import_rules(data)               → true

-- 统计
get_stats()                      → {total, enabled, ...}
```

## 设计模式

[[全局状态模式]]

## 关联

无外部模块依赖（self-contained）
