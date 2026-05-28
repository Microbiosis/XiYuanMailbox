# spell

> 拼写检查引擎 (Levenshtein 距离)

## 文件

- `mod.rs` — 模块导出
- `check.rs` — 文本检查
- `dict.rs` — 字典管理
- `suggest.rs` — 拼写建议

## 全局状态

`OnceLock<RwLock<SpellState>>` — dictionary + user_words + ignore_patterns

## Rust API（通过 flutter_rust_bridge 暴露）

```
-- 字典
init(dict_dir, lang)    → true
has_word(word)          → bool
add_word(word)          → true
remove_word(word)       → true
set_language(lang)      → true

-- 检查
check_word(word)        → bool
check_text(text)        → {errors, stats}
add_ignore(pattern)     → true
clear_ignores()         → true

-- 建议
suggest(word, limit)    → [string]
```

## 设计模式

[[全局状态模式]]

## 关联

无外部模块依赖（self-contained）
