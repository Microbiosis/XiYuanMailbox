# XiYuan Mailbox 代码注释规范 v2.0

> **版本**: v2.0
> **更新时间**: 2026-12-12
> **目标**: 清晰、简洁、有价值的注释
> 最后核对：2026-12-12（依据：`rust/src/` 全量 `.rs` 实读、`grep` 统计 `pub` 项文档注释覆盖率与 `///` 行样式）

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
| 模块头部 | 中文 | `// mime/parse.rs — MIME 解析` |
| 函数文档 | 中文 | `/// 解析 MIME 头部，返回键值对` |
| 行内注释 | 中文 | `// 跳过空行` |
| 复杂逻辑 | 中文 + 必要时英文 | `// RFC 2047: encoded-word = "=?" charset "?" encoding "?" encoded-text "?="` |

---

## 第二章：Rust 注释格式

### 2.1 模块头部注释

仓库实际采用「一行定位 + 一行职责」的精简写法：首行是 `// <路径> — <简述>`，其后可跟 1–3 行自由文本说明用途或设计要点。**没有**结构化的「职责：/ 依赖：」字段清单。

```rust
// mime/parse.rs — MIME 解析
// 纯 Rust MIME 解析。

use crate::encoding;
```

带设计要点的写法（`rust/src/event_bus.rs`）：

```rust
// event_bus.rs — 异步事件总线
//
// 基于 tokio::sync::broadcast 的多消费者事件广播系统。
// 支持两类订阅者:
//   1. Rust 内部订阅者 — 通过 subscribe() 获取 broadcast::Receiver
//   2. Flutter 订阅者 — 通过 frb Stream 推送到 Dart 层
```

路径写法有两种，仓库内并存：

- 带目录前缀：`// api/account.rs — 账户管理 API (Flutter → Rust)`、`// spell/suggest.rs — Levenshtein 距离、建议生成、常见错词映射`
- 仅文件名：`// ai.rs — 本地 + 自建 + 云端 AI 客户端（重构版）`、`// bayes.rs — Naive Bayes 垃圾邮件分类器`

### 2.2 分隔线格式

```rust
// ══════════════════════════════════════════════════════════════
// 章节标题
// ══════════════════════════════════════════════════════════════
```

> 仓库内 `═` 分隔线实际有 3 种宽度（按整行长度计，含 `// ` 前缀）：42（72 处）、58（12 处）、62（185 处，最常见）；对应 `═` 连续个数为 39 / 55 / 59。新增时与所在文件保持一致即可。

### 2.3 函数文档注释

仓库实际以**单行 `///` 摘要**为主，复杂说明在下一行续写；未使用 rustdoc 的 `# 参数` / `# 返回` 分节标题。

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

> `# 参数` / `# 返回` 是 rustdoc 标准写法，仓库中目前**没有**实际用例（`grep "# 参数"` 无命中）。日常以单行 `///` 摘要为主，需要成段说明时才展开多行。

### 2.4 结构体/枚举文档

```rust
/// 邮件附件
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Attachment {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content_id: String,
    /// 附件二进制内容（base64 编码或原始字节）
    #[serde(default)]
    pub content: Vec<u8>,
}
```

> 字段级注释只在语义不能从字段名推断时添加（如上例的 `content`）。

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

> 仓库中同类写法的实例：`rust/src/net/http.rs` 的 `const DEFAULT_TIMEOUT: Duration = Duration::from_secs(60);`（**无** `///` 文档注释）。常量文档注释为可选。

---

## 第三章：注释检查清单

### 3.1 模块级别

- [ ] 模块头部注释（首行 `// <路径> — <简述>`）
- [ ] 大段落用 `═` 分隔线 + 章节标题
- [ ] `pub fn` 有文档注释（`///`）
- [ ] `pub struct` / `pub enum` 有文档注释
- [ ] 重要常量有文档注释

> 现状参考：`rust/src/` 中 `pub fn` / `pub struct` / `pub enum` / `pub const` / `pub static` 共 639 项，其中 387 项（≈61%）的前一行是 `///`。清单是**目标**而非当前全覆盖。
> 仓库**不使用** `//!` 内联文档（`grep "^//! "` 无命中），也不用 `TODO` / `FIXME` / `HACK` 标记。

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
// spell/suggest.rs — Levenshtein 距离、建议生成、常见错词映射
// 纯 Rust 建议生成。

use std::collections::HashMap;

// ══════════════════════════════════════════════════════════════
// 公开 API
// ══════════════════════════════════════════════════════════════

/// 生成拼写建议（纯 Rust）
pub fn suggest(word: &str, limit: Option<usize>) -> Vec<String> {
    let limit = limit.unwrap_or(5);
    let word_lower = word.to_lowercase();

    // 1. 先检查常见错词映射
    let misspellings = common_misspellings();
    if let Some(correct) = misspellings.get(word_lower.as_str()) {
        return vec![correct.to_string()];
    }

    // 2. 遍历词典计算编辑距离
    let state = super::get_state();
    let s = crate::read_or_recover(state, "Spell.state");
    let mut candidates: Vec<(usize, String)> = s
        .dictionary
        .iter()
        .filter_map(|dict_word| {
            let dist = levenshtein(&word_lower, dict_word);
            if dist <= 2 {
                Some((dist, dict_word.clone()))
            } else {
                None
            }
        })
        .collect();

    // 按编辑距离排序，距离相同时按字母序
    candidates.sort_by(|a, b| a.0.cmp(&b.0).then_with(|| a.1.cmp(&b.1)));
    candidates.into_iter().take(limit).map(|(_, w)| w).collect()
}

// ══════════════════════════════════════════════════════════════
// 内部实现
// ══════════════════════════════════════════════════════════════

/// 计算 Levenshtein 编辑距离（DP 优化：单行滚动）
pub fn levenshtein(s1: &str, s2: &str) -> usize {
    // 动态规划实现...
}
```

> 上例取自 `rust/src/spell/suggest.rs` 的真实结构（略去实现细节）。
> 注意：仓库实现的是**标准 Levenshtein**（`levenshtein`），**不是** Damerau-Levenshtein；也**没有** `MAX_DISTANCE` 常量（阈值 `dist <= 2` 直接内联）。

---

## 附录：常见问题

### Q1: `///` 和 `//` 的区别？
**A**: `///` 是文档注释（会被 `cargo doc` 提取），`//` 是普通注释。公开 API 用 `///`，内部逻辑用 `//`。

### Q2: 需要注释每个 `if`/`match` 分支吗？
**A**: 不需要。只在分支逻辑非显而易见时添加（如处理边界条件、特殊协议格式）。

### Q3: 测试函数需要注释吗？
**A**: 简单测试不需要。复杂测试可以在函数名中表达意图（如 `test_classify_privacy_trusted`）。测试统一放在 `#[cfg(test)] mod tests` 内，函数名以 `test_` 前缀命名。

### Q4: 注释与代码不一致怎么办？
**A**: 以代码为准，更新注释。任何时候不得有误导性注释。
