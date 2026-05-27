# spell

> 拼写检查引擎 (Levenshtein 距离)

## 文件

- `mod.rs` — register(lua)
- `check.rs` — 文本检查
- `dict.rs` — 字典管理
- `suggest.rs` — 拼写建议

## 全局状态

`OnceLock<RwLock<SpellState>>` — dictionary + user_words + ignore_patterns

## Lua API

```lua
ext.spell.init(dict_dir, lang)    → true
ext.spell.has_word(word)          → bool
ext.spell.add_word(word)          → true
ext.spell.remove_word(word)       → true
ext.spell.suggest(word, limit)    → [string]
ext.spell.check_text(text)        → {errors, stats}
```

## 设计模式

[[全局状态模式]]

## 关联

无外部模块依赖（self-contained）
