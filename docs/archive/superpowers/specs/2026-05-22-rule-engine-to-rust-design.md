# 规则引擎模块迁移至 Rust 设计规范

> **已归档**（2026-12-12）：「2026-05 的规则引擎迁移至 Rust 设计」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

**版本**: V1.0
**日期**: 2026-05-22
**关联**: 平台层迁移规范 (2026-05-22), ARCHITECTURE.md V3.5.0
**优先级**: 高（后续模块迁移清单 #4）

---

## 1. 问题陈述

### 1.1 现状

`src/xiyan/org/` 目录中规则引擎由 3 个文件实现：

| 文件 | 行数 | 职责 |
|------|------|------|
| `XiYuanRule.lua` | 859 | 规则数据结构：字段/操作符/动作/条件定义 |
| `XiYuanRuleEngine.lua` | 960 | 规则评估引擎：条件匹配、动作执行、执行流程 |
| `XiYuanRuleManager.lua` | 941 | 规则管理 API：CRUD、优先级排序、启用/禁用 |

唯一外部调用方：`XiYuanOffline.lua:520`（仅 `add_rule` / `remove_rule`）。

### 1.2 核心问题

- **字符串匹配在 Lua 中逐条件串行执行**：contains/equals/regex 对每个规则对邮件各字段都要走一遍
- **无索引优化**：所有规则线性遍历，规则数量增长后性能线性退化
- **规则数据结构松散**：Lua table 无类型约束，序列化/反序列化开销大

---

## 2. 设计目标

1. **迁移 RuleEngine + Rule + RuleManager**（2760 行），SmartFolder/Tag 保留
2. **零新增依赖**：纯 std 字符串匹配
3. **全局状态**：OnceLock<RwLock<RuleStore>> 跨 VM 共享规则集
4. **零向后兼容**

---

## 3. Rust 侧设计

### 3.1 模块结构

```
rust/src/rule/
├── mod.rs    — OnceLock 全局状态 + ext.rule.* 注册
├── matcher.rs — 条件评估：20+ 操作符的字段匹配逻辑
└── engine.rs  — 规则执行引擎：规则评估、动作分发、执行流程
```

### 3.2 数据结构

```rust
pub struct Rule {
    pub id: String,
    pub name: String,
    pub rule_type: String,        // inbox/sent/spam/folder
    pub status: String,            // enabled/disabled/archived
    pub priority: u8,              // 1-10
    pub logic: String,             // all/any/none
    pub conditions: Vec<Condition>,
    pub actions: Vec<Action>,
    pub folders: Vec<String>,      // 适用的文件夹
    pub stop_on_match: bool,
    pub created_at: i64,
    pub enabled: bool,
}

pub struct Condition {
    pub field: String,             // from/to/subject/body/size/has_attachment...
    pub operator: String,          // contains/equals/gt/lt/regex...
    pub value: String,             // 比较值（字符串形式，含数字）
    pub header: Option<String>,    // HEADER 字段时的自定义头名
}

pub struct Action {
    pub action_type: String,       // move_to_folder/mark_read/add_label...
    pub params: HashMap<String, String>,
}
```

### 3.3 API: ext.rule.*

| 函数 | 参数 | 返回 | 说明 |
|------|------|------|------|
| `add_rule(rule)` | rule table | bool | 添加/更新规则 |
| `remove_rule(id)` | rule_id | bool | 删除规则 |
| `get_rule(id)` | rule_id | rule table | 获取单条 |
| `get_rules(filter?)` | {type?,status?,enabled?,folder?} | {id,...} | 列出（按优先级排序） |
| `evaluate(rule_id, mail, folder?)` | id+mail+folder | true/false | 评估单条规则 |
| `execute(mail, folder?, mode?)` | mail+folder+mode | {matched_ids, actions} | 执行匹配规则 |
| `set_enabled(id, enabled)` | id+bool | bool | 启用/禁用 |
| `clear_rules()` | - | void | 清空全部 |

### 3.4 条件评估逻辑（matcher.rs）

支持 20+ 操作符，按字段类型分组：

- **字符串**：contains/not_contains/equals/not_equals/starts_with/ends_with/matches_regex/not_matches_regex
- **数值**(size, attachment_count 等)：gt/lt/gte/lte/between
- **列表**(flags, labels)：in_list/not_in_list
- **布尔**(has_attachment, is_read 等)：is_true/is_false
- **存在性**：exists/not_exists

### 3.5 模块注册

```rust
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

---

## 4. Lua 侧设计

### 4.1 删除

| 文件 | 原因 |
|------|------|
| `XiYuanRule.lua` (859行) | 全部迁移至 Rust |
| `XiYuanRuleEngine.lua` (960行) | 全部迁移至 Rust |
| `XiYuanRuleManager.lua` (941行) | 全部迁移至 Rust |

### 4.2 修改

- `org/index.lua`：移除 Rule/RuleEngine/RuleManager 条目
- `XiYuanOffline.lua:520`：`require("xiyan.org.XiYuanRuleManager")` → `ext.rule`，`rules.add_rule` → `ext.rule.add_rule`

### 4.3 保留

- `XiYuanSmartFolder.lua` / `XiYuanTag.lua` / `XiYuanTagManager.lua` 不变

---

## 5. 代码量预估

| 操作 | 行数 |
|------|------|
| 新增 `rule/mod.rs` | ~50 |
| 新增 `rule/matcher.rs` | ~250 |
| 新增 `rule/engine.rs` | ~350 |
| 修改 `XiYuanOffline.lua` | -3 |
| 删除 3 个 Lua 文件 | -2760 |
| **净变化** | **~-2110 行** |
