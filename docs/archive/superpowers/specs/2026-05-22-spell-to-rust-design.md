# 拼写检查模块迁移至 Rust 设计规范

> **已归档**（2026-12-12）：「2026-05 的拼写检查模块迁移至 Rust 设计」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)
> **路径变更**：文中 `docs/CROSS_PLATFORM_PLAN.md` 现已归档为 [`docs/archive/CROSS_PLATFORM_PLAN.md`](../../../archive/CROSS_PLATFORM_PLAN.md)。

**版本**: V1.0
**日期**: 2026-05-22
**关联**: 平台层迁移规范 (2026-05-22), MIME 迁移规范 (2026-05-22), ARCHITECTURE.md V3.5.0
**优先级**: 高（后续模块迁移清单 #2）

---

## 1. 问题陈述

### 1.1 现状

`src/xiyan/spell/` 目录包含 3 个文件（合计 ~1813 行 Lua 代码）：

| 文件 | 行数 | 职责 |
|------|------|------|
| `XiYuanSpellChecker.lua` | 973 | 拼写检查、Levenshtein 距离、单词提取/标准化、建议生成 |
| `XiYuanDictionary.lua` | 810 | 词典加载（文件/内置）、用户词典管理、增删查 |
| `index.lua` | 30 | 模块索引 |

**零外部调用方**，纯基础设施模块。

### 1.2 核心问题

- **Levenshtein 距离**：每次检查对所有词典词计算编辑距离，O(n*m) DP 在 Lua 中逐字节操作极慢
- **建议生成**：遍历整个词典（~200+ 词），`require 浅色` 对每个词调用编辑距离
- **大词典场景不可用**：实际拼写检查需万级词表，853 词 * 50 字符 * 20000 词 = 大量运算

---

## 2. 设计目标

1. **全部迁移**：XiYuanSpellChecker.lua + XiYuanDictionary.lua + index.lua 整体移入 Rust `spell/` 模块组
2. **零向后兼容**：不保留 Lua 旧 API，不保留 shim 层
3. **全局状态**：`OnceLock<RwLock<SpellState>>` 跨 VM 共享词典（与 vault 模式一致）
4. **文件 I/O 在 Rust**：词间直接读取 `.dic` 文件
5. **零新增依赖**：纯 Rust stdlib

---

## 3. Rust 侧设计

### 3.1 模块结构

```
rust/src/spell/
├── mod.rs      — OnceLock 全局状态 + ext.spell.* 注册入口
├── dict.rs     — HashSet<String> 词典存储，加载/查找/增删
├── check.rs    — 单词提取、标准化、拼写检查、文本检查
└── suggest.rs  — Levenshtein 距离、建议生成、常见错词映射
```

### 3.2 API 设计

所有函数通过 `ext.spell.*` 子表暴露给 Lua：

#### dict.rs

| Rust 函数 | Lua API | 说明 |
|-----------|---------|------|
| `spell_init` | `ext.spell.init(dict_dir, language)` | 加载词典目录 + 语言 |
| `spell_has_word` | `ext.spell.has_word(word)` | 词典查找 |
| `spell_add_word` | `ext.spell.add_word(word)` | 添加用户词 |
| `spell_remove_word` | `ext.spell.remove_word(word)` | 移除用户词 |
| `spell_set_language` | `ext.spell.set_language(lang)` | 切换语言 |

#### check.rs

| Rust 函数 | Lua API | 说明 |
|-----------|---------|------|
| `spell_check_word` | `ext.spell.check_word(word)` | 检查单个单词 → `true` / `false, err` |
| `spell_check_text` | `ext.spell.check_text(text)` | 全文检查 → `{errors, stats}` table |
| `spell_add_ignore` | `ext.spell.add_ignore(pattern)` | 添加忽略模式 |
| `spell_clear_ignores` | `ext.spell.clear_ignores()` | 清空忽略模式 |

#### suggest.rs

| Rust 函数 | Lua API | 说明 |
|-----------|---------|------|
| `spell_suggest` | `ext.spell.suggest(word, limit)` | 返回距离 ≤2 的建议词列表 |

### 3.3 全局状态

```rust
// mod.rs
use std::collections::HashSet;
use std::sync::{OnceLock, RwLock};

pub struct SpellState {
    pub dictionary: HashSet<String>,     // 系统 + 内置 + 用户词典
    pub user_words: HashSet<String>,     // 用户添加的词（持久化用）
    pub ignore_patterns: Vec<String>,    // Lua 模式字符串
    pub language: String,                // 当前语言代码
    pub dict_dir: String,                // 词典目录路径
}

pub(crate) static SPELL: OnceLock<RwLock<SpellState>> = OnceLock::new();

fn get_state() -> &'static RwLock<SpellState> {
    SPELL.get_or_init(|| RwLock::new(SpellState {
        dictionary: HashSet::new(),
        user_words: HashSet::new(),
        ignore_patterns: Vec::new(),
        language: String::new(),
        dict_dir: String::new(),
    }))
}
```

### 3.4 模块注册

```rust
// mod.rs
pub fn register(lua: &Lua) -> LuaResult<()> {
    let spell = lua.create_table()?;
    spell.set("init",           lua.create_function(dict::init)?)?;
    spell.set("has_word",       lua.create_function(dict::has_word)?)?;
    spell.set("add_word",       lua.create_function(dict::add_word)?)?;
    spell.set("remove_word",    lua.create_function(dict::remove_word)?)?;
    spell.set("set_language",   lua.create_function(dict::set_language)?)?;
    spell.set("check_word",     lua.create_function(check::check_word)?)?;
    spell.set("check_text",     lua.create_function(check::check_text)?)?;
    spell.set("add_ignore",     lua.create_function(check::add_ignore)?)?;
    spell.set("clear_ignores",  lua.create_function(check::clear_ignores)?)?;
    spell.set("suggest",        lua.create_function(suggest::suggest)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("spell", spell)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
```

### 3.5 check_text 返回值结构

```lua
{
    errors = {
        { word = "recieve", line = 3, column = 12, offset = 45,
          suggestions = { "receive", "relieve" } },
    },
    stats = {
        words_checked = 150,
        errors_found = 2,
        words_skipped = 20,
    },
}
```

---

## 4. Lua 侧设计

### 4.1 删除

| 文件 | 原因 |
|------|------|
| `src/xiyan/spell/XiYuanSpellChecker.lua` (973行) | 全部迁移至 Rust |
| `src/xiyan/spell/XiYuanDictionary.lua` (810行) | 全部迁移至 Rust |
| `src/xiyan/spell/index.lua` (30行) | 不再需要 |

### 4.2 无需适配

零外部调用方，无业务代码需修改。

---

## 5. 迁移步骤

### Step 1: Rust `spell/` 模块组（纯增量）

- [ ] 新建 `rust/src/spell/mod.rs` + 3 个子模块
- [ ] 实现所有函数
- [ ] `lib.rs` 添加 `pub mod spell`，注册 `ext.spell.*`
- [ ] `cargo test --lib`

### Step 2: 删除旧文件 + 验证

- [ ] 删除 3 个 Lua 文件
- [ ] `cargo build`（include_dir! 重新嵌入）
- [ ] `cargo test` 全量通过

### Step 3: 文档更新

- [ ] 更新 `ARCHITECTURE.md`（模块表新增 spell）
- [ ] 更新 `CROSS_PLATFORM_PLAN.md`（标记拼写检查为已迁移）

---

## 6. 风险与缓解

| 风险 | 概率 | 缓解 |
|------|------|------|
| 内置词表与 Lua 版不完全一致 | 低 | 直接复制 Lua 版基础词表 |
| `.dic` 文件编码问题 | 低 | 假定 UTF-8，非 UTF-8 回退到内置词表 |
| 大词典内存占用 | 中 | HashSet 每词 ~50 bytes，万级词表 ~0.5MB 可接受 |

---

## 7. 代码量预估

| 操作 | 行数 |
|------|------|
| 新增 `spell/dict.rs` | ~250 |
| 新增 `spell/check.rs` | ~200 |
| 新增 `spell/suggest.rs` | ~300 |
| 新增 `spell/mod.rs` | ~60 |
| 删除 `XiYuanSpellChecker.lua` | -973 |
| 删除 `XiYuanDictionary.lua` | -810 |
| 删除 `spell/index.lua` | -30 |
| **净变化** | **~-1000 行** |
