# XiYuan Mailbox 代码注释规范 v2.0

> **版本**: v2.0
> **更新时间**: 2026-05-29
> **目标**: 清晰、简洁、有价值的注释

---

## 第一章：规范原则

### 1.1 核心原则

| 原则 | 说明 |
|------|------|
| 准确性 | 注释必须与代码行为一致，代码变更时同步更新注释 |
| 简洁性 | 不解释 WHAT（代码本身已说明），只解释 WHY 和 HOW |
| 必要性 | 不写显而易见的注释，只在非显而易见处添加 |
| 中文优先 | 所有注释使用中文，必要时可附英文术语 |

### 1.2 注释语言策略

| 注释位置 | 语言要求 | 示例 |
|----------|----------|------|
| 模块头部 | 中文 | `// mime/parse.rs — MIME 邮件解析器` |
| 函数文档 | 中文 | `/// 解析 MIME 头部，返回键值对` |
| 行内注释 | 中文 | `// 跳过空行` |
| 复杂逻辑 | 中文 + 必要时英文 | `// RFC 2047: encoded-word = "=?" charset "?" encoding "?" encoded-text "?="` |

---

## 第二章：Rust 注释格式

### 2.1 模块头部注释

```rust
// mime/parse.rs — MIME 邮件解析器
//
// 职责：
//   - 解析原始邮件的 MIME 结构
//   - 处理 multipart/mixed, multipart/alternative 等
//   - 提取正文、附件、内联资源
//
// 依赖: mime/encode.rs, mime/eml.rs
```

### 2.2 分隔线格式

```rust
// ═══════════════════════════════════════
// 章节标题
// ═══════════════════════════════════════
```

### 2.3 函数文档注释

```rust
/// 解析 MIME 头部，返回键值对
///
/// 支持 RFC 2047 encoded-word 解码和 RFC 2231 参数续行。
///
/// # 参数
/// - `raw`: 原始头部字节
///
/// # 返回
/// 解析后的头部映射，键统一为小写
pub fn parse_headers(raw: &[u8]) -> HashMap<String, String> {
    // ...
}
```

### 2.4 结构体/枚举文档

```rust
/// 邮件附件元数据
///
/// 包含附件的文件名、MIME 类型、大小和内容。
/// 大附件通过 `content` 字段直接存储二进制数据。
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Attachment {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content: Vec<u8>,
}
```

### 2.5 复杂逻辑注释

```rust
// RFC 3501: 响应格式为 `* STATUS "INBOX" (MESSAGES N UIDNEXT M)`
// 用正则提取括号内的键值对
let re = Regex::new(r"\(([^)]+)\)").unwrap();
```

### 2.6 常量/静态变量

```rust
/// 默认连接超时（秒）
const DEFAULT_TIMEOUT: u64 = 30;

/// IMAP 系统邮箱映射（Gmail 特殊文件夹名 → 标准名）
static GMAIL_FOLDERS: Lazy<HashMap<&str, &str>> = Lazy::new(|| {
    // ...
});
```

---

## 第三章：注释检查清单

### 3.1 模块级别

- [ ] 模块头部注释（文件路径、职责、依赖）
- [ ] 每个章节有分隔线和标题
- [ ] `pub fn` 有文档注释（`///`）
- [ ] `pub struct` / `pub enum` 有文档注释
- [ ] 重要常量有文档注释

### 3.2 函数级别

- [ ] 函数用途说明（WHAT）
- [ ] 非显而易见的原因说明（WHY）
- [ ] 参数说明（如有歧义）
- [ ] 返回值说明（如有歧义）
- [ ] 复杂逻辑行内注释

### 3.3 不需要注释的情况

- 显而易见的 getter/setter
- 单行委托调用
- 标准模式（如 `Vec::new()`, `String::from()`）
- 测试函数的简单断言

---

## 第四章：示例代码

### 4.1 完整模块示例

```rust
// spell/suggest.rs — 拼写纠错建议
//
// 基于编辑距离算法生成候选词。
// 当词典中无精确匹配时，返回最接近的 N 个建议。

use super::dict::Dictionary;

// ═══════════════════════════════════════
// 公开 API
// ═══════════════════════════════════════

/// 为单词生成拼写建议
///
/// 使用 Damerau-Levenshtein 编辑距离，最多返回 `limit` 个建议，
/// 按编辑距离从小到大排序。
pub fn suggest(word: &str, dict: &Dictionary, limit: usize) -> Vec<String> {
    let lower = word.to_lowercase();
    let mut candidates: Vec<(usize, String)> = dict
        .iter()
        .filter_map(|entry| {
            let dist = edit_distance(&lower, &entry.word.to_lowercase());
            if dist > 0 && dist <= MAX_DISTANCE {
                Some((dist, entry.word.clone()))
            } else {
                None
            }
        })
        .collect();

    // 按编辑距离排序，距离相同时按字母序
    candidates.sort_by(|a, b| a.0.cmp(&b.0).then_with(|| a.1.cmp(&b.1)));
    candidates.into_iter().take(limit).map(|(_, w)| w).collect()
}

// ═══════════════════════════════════════
// 内部实现
// ═══════════════════════════════════════

/// 最大编辑距离阈值
const MAX_DISTANCE: usize = 2;

/// 计算 Damerau-Levenshtein 编辑距离
///
/// 包含相邻字符转位操作，比标准 Levenshtein 更适合拼写纠错场景。
fn edit_distance(a: &str, b: &str) -> usize {
    // 动态规划实现...
    todo!()
}
```

---

## 附录：常见问题

### Q1: `///` 和 `//` 的区别？
**A**: `///` 是文档注释（会被 `cargo doc` 提取），`//` 是普通注释。公开 API 用 `///`，内部逻辑用 `//`。

### Q2: 需要注释每个 `if`/`match` 分支吗？
**A**: 不需要。只在分支逻辑非显而易见时添加（如处理边界条件、特殊协议格式）。

### Q3: 测试函数需要注释吗？
**A**: 简单测试不需要。复杂测试可以在函数名中表达意图（如 `test_parse_multipart_with_nested_boundary`）。

### Q4: 注释与代码不一致怎么办？
**A**: 以代码为准，更新注释。任何时候不得有误导性注释。
