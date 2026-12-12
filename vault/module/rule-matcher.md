# rule-matcher

> 最后核对：2026-12-12（依据：`rust/src/rule/matcher.rs`）

> 规则条件评估器

## 文件

`rust/src/rule/matcher.rs` (86 行)

## 核心函数

```rust
pub fn evaluate_condition(cond: &Condition, fields: &HashMap<String, String>) -> bool
```

> 需复核：原笔记签名写作 `mail: &Table`（Lua 类型）；当前实现签名是 `fields: &HashMap<String, String>`。

## 支持的操作符（19 种）

| 操作符 | 说明 |
|--------|------|
| contains / not_contains | 包含/不包含（忽略大小写） |
| equals / not_equals | 等于/不等于（忽略大小写） |
| starts_with / ends_with | 前缀/后缀匹配 |
| matches_regex / not_matches_regex | 通配符匹配（`*` 模式，非正则表达式） |
| gt / lt / gte / lte | 数值比较 |
| between | 数值范围 (lo,hi) |
| in_list / not_in_list | 逗号分隔列表匹配 |
| is_true / is_false | 布尔判断（true / 1 / false / 0 / 空串） |
| exists / not_exists | 字段存在性 |

## 支持的字段

字段值统一以字符串形式取用（`fields.get(&cond.field)`，缺失时为空串），本模块不再区分 i64 / bool / Table 等类型。常用字段由调用方组装：`from`、`to`、`cc`、`bcc`、`subject`、`body`、`folder`、`size`、`attachment_count`、`flags`、`attachment_names` 等。

## 辅助函数

| 函数 | 功能 |
|------|------|
| compare_num(a, b) | 解析为 f64 后比较，返回 `Ordering` |
| eval_between(value, range) | 范围判断（逗号分隔 lo,hi） |
| wildcard_match(text, pattern) | 通配符匹配（`*` 模式，O(n) 双指针，大小写不敏感） |

## 关联

- [[rule-engine]] — 调用 evaluate_condition
- [[rule]] — 父模块
