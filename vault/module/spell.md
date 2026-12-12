# spell

> 最后核对：2026-12-12（依据：`rust/src/spell/` 全部源文件）

> 拼写检查引擎 (Levenshtein 距离)

## 文件

- `rust/src/spell/mod.rs` — 模块导出 + `SpellState` 全局状态 (38 行)
- `rust/src/spell/check.rs` — 文本检查 (176 行)
- `rust/src/spell/dict.rs` — 字典管理 (501 行)
- `rust/src/spell/suggest.rs` — 拼写建议 (120 行)

## 全局状态

`OnceLock<RwLock<SpellState>>` — dictionary + user_words + ignore_patterns + language + dict_dir

## Rust API

纯 Rust 模块，无 Lua 绑定。仓库内没有 `api_spell_*` 桥接函数，未通过 flutter_rust_bridge 暴露给 Flutter。

```
-- 字典
init(dict_dir, lang)    → ()      // rust/src/spell/dict.rs
has_word(word)          → bool
add_word(word)          → ()
remove_word(word)       → ()
set_language(lang)      → ()

-- 检查
check_word(word)        → bool
check_text(text)        → (Vec<SpellError>, SpellStats)
add_ignore(pattern)     → ()
clear_ignores()         → ()

-- 建议
suggest(word, limit)    → [string]
```

> 需复核：原笔记把 `init` 等写为返回 `true`；当前 `init` / `add_word` / `remove_word` / `set_language` / `add_ignore` / `clear_ignores` 均无返回值。

## 设计模式

[[全局状态模式]]

## 关联

无外部模块依赖（self-contained，仅用 std）
