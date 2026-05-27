# rule/matcher

> 规则条件评估器

## 文件

`rule/matcher.rs` (122 行)

## 核心函数

```rust
pub fn evaluate_condition(cond: &Condition, mail: &Table) -> bool
```

## 支持的操作符

| 操作符 | 说明 |
|--------|------|
| contains / not_contains | 包含/不包含（忽略大小写） |
| equals / not_equals | 等于/不等于（忽略大小写） |
| starts_with / ends_with | 前缀/后缀匹配 |
| matches_regex / not_matches_regex | 通配符匹配（* 模式） |
| gt / lt / gte / lte | 数值比较 |
| between | 数值范围 (lo,hi) |
| in_list / not_in_list | 逗号分隔列表匹配 |
| is_true / is_false | 布尔判断 |
| exists / not_exists | 字段存在性 |

## 支持的字段

| 字段 | 类型 |
|------|------|
| from, to, cc, bcc, subject, body, body_plain, body_html | String |
| folder, priority, label | String |
| size, attachment_count | i64 |
| has_attachment | bool |
| flags, attachment_names | Table → 逗号连接 |
| header (自定义头) | String |
| date, date_received | i64 |

## 辅助函数

| 函数 | 功能 |
|------|------|
| compare_num(a, b) | 数值比较（f64） |
| eval_between(value, range) | 范围判断 |
| wildcard_match(text, pattern) | 通配符匹配（* 模式，O(n) 双指针） |

## 关联

- [[rule/engine]] — 调用 evaluate_condition
- [[rule]] — 父模块
