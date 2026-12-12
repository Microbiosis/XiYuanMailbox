# 拼写检查模块迁移至 Rust 实现计划

> **已归档**（2026-12-12）：「2026-05 的拼写检查模块迁移至 Rust」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将 XiYuanSpellChecker.lua (973行) + XiYuanDictionary.lua (810行) 整体迁移至 Rust `spell/` 模块组，暴露 `ext.spell.*` 子表 API。

**Architecture:** 新建 `rust/src/spell/` 目录，4 个文件 (mod.rs/dict.rs/check.rs/suggest.rs)。全局状态用 `OnceLock<RwLock<SpellState>>` 跨 VM 共享（参考 vault 的 OnceLock 模式）。零 Lua 适配（无外部调用方）。

**Tech Stack:** Rust stdlib（HashSet, RwLock, OnceLock），mlua Lua 绑定。

---

## 文件结构

```
新增:
  rust/src/spell/mod.rs      — OnceLock 全局状态 + ext.spell.* 注册入口
  rust/src/spell/dict.rs     — HashSet<String> 词典存储，加载/查找/增删
  rust/src/spell/check.rs    — 单词提取、标准化、拼写检查、文本检查
  rust/src/spell/suggest.rs  — Levenshtein 距离、建议生成、常见错词映射

修改:
  rust/src/lib.rs            — 添加 pub mod spell, 注册 ext.spell, 更新 is_available

删除:
  src/xiyan/spell/XiYuanSpellChecker.lua (973行)
  src/xiyan/spell/XiYuanDictionary.lua  (810行)
  src/xiyan/spell/index.lua             (30行)
```

---

### Task 1: 创建 `spell/dict.rs` — 词典存储与加载

**Files:**
- Create: `rust/src/spell/dict.rs`

- [ ] **Step 1: 编写 dict.rs**

```rust
// dict.rs — 词典存储与加载
// 全局状态通过 super::get_state() 访问

use mlua::{Lua, Result as LuaResult, Value};
use std::collections::HashSet;
use std::fs;

/// ext.spell.init(dict_dir, language) → bool
pub fn init(_lua: &Lua, (dict_dir, language): (String, String)) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    s.dict_dir = dict_dir.clone();
    s.language = language.clone();
    s.dictionary.clear();
    s.user_words.clear();

    // 1. 加载内置基础词表
    let basic = get_builtin_words(&language);
    s.dictionary.extend(basic);

    // 2. 尝试加载 .dic 文件
    let dict_path = format!("{}/{}.dic", dict_dir, language);
    if let Ok(contents) = fs::read_to_string(&dict_path) {
        for line in contents.lines() {
            let word = line.trim();
            if !word.is_empty() && !word.starts_with('#') {
                s.dictionary.insert(word.to_lowercase());
            }
        }
    }

    // 3. 加载用户词典
    let user_path = format!("{}/user.dic", dict_dir);
    if let Ok(contents) = fs::read_to_string(&user_path) {
        for line in contents.lines() {
            let word = line.trim();
            if !word.is_empty() && !word.starts_with('#') {
                let w = word.to_lowercase();
                s.user_words.insert(w.clone());
                s.dictionary.insert(w);
            }
        }
    }

    Ok(Value::Boolean(true))
}

fn get_builtin_words(language: &str) -> Vec<String> {
    let common = vec![
        "hello","world","the","be","to","of","and","a","in","that","have","i",
        "it","for","not","on","with","he","as","you","do","at",
        "this","but","his","by","from","they","we","say","her","she",
        "or","an","will","my","one","all","would","there","their","what",
        "so","up","out","if","about","who","get","which","go","me",
        "when","make","can","like","time","no","just","him","know","take",
        "people","into","year","your","good","some","could","them","see","other",
        "than","then","now","look","only","come","its","over","think","also",
        "back","after","use","two","how","our","work","first","well","way",
        "even","new","want","because","any","these","give","day","most","us",
        "is","are","was","were","been","being","has","had","having","does","did",
        "done","doing","should","could","would","may","might","must","shall","can",
        "please","thank","thanks","sorry","help","need","needs","yes","no","ok",
        "okay","great","nice","best","better","worse","worst","very","really",
        "true","false","right","wrong","correct","incorrect","left","down",
        "here","there","where","when","why","how","who","whom","whose","which","what",
        // 邮件相关
        "email","mail","message","send","receive","inbox","sent","draft","trash",
        "attachment","forward","reply","subject","body","cc","bcc","to","from",
        "account","contact","address","folder","label","filter","signature",
        "compose","attach","schedule","reminder","archive","spam","important",
        "read","unread","starred","unstarred","flagged","unflagged","priority",
        "recipient","sender","header","thread","conversation","drafts","junk",
        "outbox","urgent","normal","low","high",
        // 技术词汇
        "http","https","ftp","smtp","imap","pop3","tcp","ip","dns","url",
        "server","client","database","query","search","filter","sort","page",
        "api","json","xml","html","css","javascript","lua","python","java",
        "config","setting","option","preference","profile","sync",
        "encrypt","decrypt","signature","certificate","password","authenticate",
        "cpu","gpu","ram","rom","ssd","hdd","usb","hdmi",
        "wifi","bluetooth","ethernet","lan","wan","vpn","proxy","cache","cookie",
        // 常见动词
        "click","open","close","save","delete","edit","create","update","remove",
        "login","logout","register","subscribe","unsubscribe","upload","download",
        "refresh","reload","navigate","select","choose","submit","cancel","confirm",
        "check","uncheck","enable","disable","show","hide","start","stop","pause",
        "reset","retry","skip","copy","cut","paste","undo","redo","share","print",
        // 常见名词
        "file","folder","document","image","video","audio","text","content",
        "data","information","report","list","table","chart","graph","view",
        "menu","button","link","icon","window","dialog","panel","sidebar",
        "toolbar","header","footer","section","column","row","cell","form",
        "name","date","time","size","type","path","status","code","key","value",
        "test","testing","tested","tests","well-known","wellknown",
        "user","users","admin","administrator","guest","owner",
        "system","network","internet","web","browser","desktop","mobile",
        "word","words","page","pages","line","lines","char","chars",
        "letter","letters","number","numbers","digit","digits",
    ];

    let lang_prefix = language.split('_').next().unwrap_or("en");
    if lang_prefix == "zh" {
        return vec![
            "的","了","在","是","我","有","和","就","不","人",
            "邮件","收件箱","发件箱","草稿箱","垃圾箱","附件","主题",
            "正文","发送","接收","回复","转发","删除","标记","搜索",
        ].into_iter().map(|s| s.to_string()).collect();
    }

    common.into_iter().map(|s| s.to_string()).collect()
}

/// ext.spell.has_word(word) → bool
pub fn has_word(_lua: &Lua, word: String) -> LuaResult<Value> {
    let state = super::get_state();
    let s = state.read().unwrap();
    Ok(Value::Boolean(s.dictionary.contains(&word.to_lowercase())))
}

/// ext.spell.add_word(word)
pub fn add_word(_lua: &Lua, word: String) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    let w = word.to_lowercase();
    s.user_words.insert(w.clone());
    s.dictionary.insert(w);
    Ok(Value::Boolean(true))
}

/// ext.spell.remove_word(word)
pub fn remove_word(_lua: &Lua, word: String) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    let w = word.to_lowercase();
    s.user_words.remove(&w);
    s.dictionary.remove(&w);
    Ok(Value::Boolean(true))
}

/// ext.spell.set_language(lang)
pub fn set_language(_lua: &Lua, lang: String) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    s.language = lang;
    Ok(Value::Boolean(true))
}
```

- [ ] **Step 2: cargo build 验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过（需先创建 mod.rs 声明模块）

---

### Task 2: 创建 `spell/suggest.rs` — Levenshtein 距离与建议

**Files:**
- Create: `rust/src/spell/suggest.rs`

- [ ] **Step 1: 编写 suggest.rs**

```rust
// suggest.rs — Levenshtein 距离、建议生成、常见错词映射

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::collections::HashMap;

/// 常见英语拼写错误 → 正确拼写
fn common_misspellings() -> HashMap<&'static str, &'static str> {
    HashMap::from([
        ("recieve", "receive"),
        ("beleive", "believe"),
        ("acheive", "achieve"),
        ("occured", "occurred"),
        ("untill", "until"),
        ("tommorow", "tomorrow"),
        ("wierd", "weird"),
        ("seperate", "separate"),
        ("definately", "definitely"),
        ("occassion", "occasion"),
        ("accidently", "accidentally"),
        ("agressive", "aggressive"),
        ("comming", "coming"),
        ("completly", "completely"),
        ("concious", "conscious"),
        ("consistant", "consistent"),
        ("develope", "develop"),
        ("diffrent", "different"),
        ("embarass", "embarrass"),
        ("enviroment", "environment"),
        ("goverment", "government"),
        ("harrass", "harass"),
        ("immediatly", "immediately"),
        ("independant", "independent"),
        ("knowlege", "knowledge"),
        ("liason", "liaison"),
        ("maintainance", "maintenance"),
        ("mispell", "misspell"),
        ("neccessary", "necessary"),
        ("noticable", "noticeable"),
        ("occurrance", "occurrence"),
        ("persistant", "persistent"),
        ("posession", "possession"),
        ("prefered", "preferred"),
        ("privelege", "privilege"),
        ("priviledge", "privilege"),
        ("profesional", "professional"),
        ("recomend", "recommend"),
        ("relevent", "relevant"),
        ("succesful", "successful"),
        ("suprise", "surprise"),
        ("tendancy", "tendency"),
        ("thier", "their"),
        ("truely", "truly"),
        ("usefull", "useful"),
        ("writting", "writing"),
    ])
}

/// Levenshtein 编辑距离（DP 优化：单行滚动）
fn levenshtein(s1: &str, s2: &str) -> usize {
    let s1 = s1.as_bytes();
    let s2 = s2.as_bytes();
    let len1 = s1.len();
    let len2 = s2.len();
    if len1 == 0 { return len2; }
    if len2 == 0 { return len1; }

    let mut prev: Vec<usize> = (0..=len2).collect();
    let mut curr = vec![0usize; len2 + 1];

    for i in 1..=len1 {
        curr[0] = i;
        for j in 1..=len2 {
            let cost = if s1[i - 1] == s2[j - 1] { 0 } else { 1 };
            curr[j] = (prev[j] + 1)
                .min(curr[j - 1] + 1)
                .min(prev[j - 1] + cost);
        }
        std::mem::swap(&mut prev, &mut curr);
    }
    prev[len2]
}

/// ext.spell.suggest(word, limit) → {word1, word2, ...}
pub fn suggest(lua: &Lua, (word, limit): (String, Option<usize>) ) -> LuaResult<Value> {
    let limit = limit.unwrap_or(5);
    let word_lower = word.to_lowercase();

    // 1. 先检查常见错词映射
    let misspellings = common_misspellings();
    if let Some(correct) = misspellings.get(word_lower.as_str()) {
        let tbl = lua.create_table_with_capacity(1, 0)?;
        tbl.set(1, *correct)?;
        return Ok(Value::Table(tbl));
    }

    // 2. 遍历词典计算编辑距离
    let state = super::get_state();
    let s = state.read().unwrap();
    let mut candidates: Vec<(usize, &str)> = s.dictionary
        .iter()
        .filter_map(|dict_word| {
            let dist = levenshtein(&word_lower, dict_word);
            if dist <= 2 { Some((dist, dict_word.as_str())) } else { None }
        })
        .collect();

    // 3. 按距离排序，取前 limit 个
    candidates.sort_by_key(|(d, _)| *d);
    let count = candidates.len().min(limit);
    let tbl = lua.create_table_with_capacity(count, 0)?;
    for (i, (_, w)) in candidates.iter().take(count).enumerate() {
        tbl.set(i + 1, *w)?;
    }
    Ok(Value::Table(tbl))
}
```

- [ ] **Step 2: cargo build 验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过

---

### Task 3: 创建 `spell/check.rs` — 单词提取与拼写检查

**Files:**
- Create: `rust/src/spell/check.rs`

- [ ] **Step 1: 编写 check.rs**

```rust
// check.rs — 单词提取、标准化、拼写检查

use mlua::{Lua, Result as LuaResult, Table, Value};

/// 从文本中提取单词（含位置信息）
fn extract_words(text: &str) -> Vec<WordInfo> {
    let mut words = Vec::new();
    for (line_num, line) in text.lines().enumerate() {
        let mut col = 0usize;
        while col < line.len() {
            let rest = &line[col..];
            let start = match rest.find(|c: char| c.is_alphanumeric() || c == '_') {
                Some(p) => col + p,
                None => break,
            };
            let end = line[start..]
                .find(|c: char| !(c.is_alphanumeric() || c == '_'))
                .map(|p| start + p)
                .unwrap_or(line.len());
            let word = &line[start..end];
            if !word.is_empty() {
                words.push(WordInfo {
                    word: word.to_string(),
                    line: (line_num + 1) as i64,
                    column: start + 1,
                    offset: 0,
                });
            }
            col = end;
        }
    }
    // 计算全局偏移
    let mut offset = 0usize;
    for (_i, (line_num, line)) in text.lines().enumerate().enumerate() {
        for w in words.iter_mut().filter(|w| w.line == (_i + 1) as i64) {
            w.offset = offset + w.column - 1;
        }
        offset += line.len() + 1;
    }
    words
}

struct WordInfo {
    word: String,
    line: i64,
    column: usize,
    offset: usize,
}

fn matches_ignore_pattern(word: &str, patterns: &[String]) -> bool {
    // Lua 模式在 Rust 中简化为前缀/后缀/类型匹配
    for p in patterns {
        if p == "%d+" && word.chars().all(|c| c.is_ascii_digit()) {
            return true;
        }
        if p.starts_with("https?://") && word.starts_with("http") {
            return true;
        }
        if p.contains('@') && word.contains('@') {
            return true;
        }
        if p == "0x[%da-fA-F]+" && word.starts_with("0x") {
            return true;
        }
        if p == "<[^>]+>" && word.starts_with('<') && word.ends_with('>') {
            return true;
        }
        if p == "&[%w#]+;" && word.starts_with('&') && word.ends_with(';') {
            return true;
        }
    }
    false
}

fn should_skip(word: &str, patterns: &[String], min_word_length: usize) -> bool {
    if word.len() < min_word_length { return true; }
    if !word.chars().any(|c| c.is_alphabetic()) { return true; }
    if matches_ignore_pattern(word, patterns) { return true; }
    false
}

/// ext.spell.check_word(word) → true | false, "err msg"
pub fn check_word(_lua: &Lua, word: String) -> LuaResult<Value> {
    let state = super::get_state();
    let s = state.read().unwrap();
    let lower = word.to_lowercase();
    if s.dictionary.contains(&lower) {
        return Ok(Value::Boolean(true));
    }
    // 检查忽略模式
    if matches_ignore_pattern(&word, &s.ignore_patterns) {
        return Ok(Value::Boolean(true));
    }
    Ok(Value::String(
        _lua.create_string("Word not found in dictionary")?,
    ))
}

/// ext.spell.check_text(text) → {errors = {...}, stats = {...}}
pub fn check_text(lua: &Lua, text: String) -> LuaResult<Value> {
    let state = super::get_state();
    let s = state.read().unwrap();
    let min_word_length = 2usize;
    let mut words_checked = 0i64;
    let mut errors_found = 0i64;
    let mut words_skipped = 0i64;

    let words = extract_words(&text);
    let errors_table = lua.create_table()?;
    let mut err_idx = 1i64;

    for wi in &words {
        words_checked += 1;
        if should_skip(&wi.word, &s.ignore_patterns, min_word_length) {
            words_skipped += 1;
            continue;
        }
        let lower = wi.word.to_lowercase();
        if !s.dictionary.contains(&lower) {
            errors_found += 1;
            let err = lua.create_table()?;
            err.set("word", wi.word.as_str())?;
            err.set("line", wi.line)?;
            err.set("column", wi.column)?;
            err.set("offset", wi.offset)?;
            // 生成建议
            let suggestions = lua.create_table()?;
            let mut candidates: Vec<(usize, &str)> = s.dictionary
                .iter()
                .filter_map(|dw| {
                    let dist = super::suggest::levenshtein_direct(&lower, dw);
                    if dist <= 2 { Some((dist, dw.as_str())) } else { None }
                })
                .collect();
            candidates.sort_by_key(|(d, _)| *d);
            for (i, (_, w)) in candidates.iter().take(3).enumerate() {
                suggestions.set(i + 1, *w)?;
            }
            err.set("suggestions", suggestions)?;
            errors_table.set(err_idx, err)?;
            err_idx += 1;
        }
    }

    let stats = lua.create_table()?;
    stats.set("words_checked", words_checked)?;
    stats.set("errors_found", errors_found)?;
    stats.set("words_skipped", words_skipped)?;

    let result = lua.create_table()?;
    result.set("errors", errors_table)?;
    result.set("stats", stats)?;
    Ok(Value::Table(result))
}

/// ext.spell.add_ignore(pattern)
pub fn add_ignore(_lua: &Lua, pattern: String) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    s.ignore_patterns.push(pattern);
    Ok(Value::Boolean(true))
}

/// ext.spell.clear_ignores()
pub fn clear_ignores(_lua: &Lua, _: ()) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    s.ignore_patterns.clear();
    Ok(Value::Boolean(true))
}
```

- [ ] **Step 2: 在 suggest.rs 中暴露内部 levenshtein 函数**

在 `suggest.rs` 末尾添加：

```rust
/// pub(crate): 供 check.rs 直接调用（无需通过 Lua 序列化）
pub(crate) fn levenshtein_direct(s1: &str, s2: &str) -> usize {
    levenshtein(s1, s2)
}
```

- [ ] **Step 3: cargo build 验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过

---

### Task 4: 创建 `spell/mod.rs` — 全局状态 + 注册入口

**Files:**
- Create: `rust/src/spell/mod.rs`

- [ ] **Step 1: 编写 mod.rs**

```rust
// spell/mod.rs — 拼写检查模块组入口
// OnceLock<RwLock<SpellState>> 全局状态 + ext.spell.* 注册

pub mod check;
pub mod dict;
pub mod suggest;

use mlua::{Lua, Result as LuaResult, Table};
use std::collections::HashSet;
use std::sync::{OnceLock, RwLock};

pub struct SpellState {
    pub dictionary: HashSet<String>,
    pub user_words: HashSet<String>,
    pub ignore_patterns: Vec<String>,
    pub language: String,
    pub dict_dir: String,
}

static SPELL: OnceLock<RwLock<SpellState>> = OnceLock::new();

pub(crate) fn get_state() -> &'static RwLock<SpellState> {
    SPELL.get_or_init(|| {
        RwLock::new(SpellState {
            dictionary: HashSet::new(),
            user_words: HashSet::new(),
            ignore_patterns: {
                let mut v = Vec::new();
                v.push("%d+".to_string());
                v.push("https?://[%w%-%.%_]+".to_string());
                v.push("[%w%+%-%.]+@[%w%+%-%.%_]+".to_string());
                v.push("0x[%da-fA-F]+".to_string());
                v.push("<[^>]+>".to_string());
                v.push("&[%w#]+;".to_string());
                v
            },
            language: "en_US".to_string(),
            dict_dir: String::new(),
        })
    })
}

/// 注册 ext.spell 子表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let spell = lua.create_table()?;
    spell.set("init", lua.create_function(dict::init)?)?;
    spell.set("has_word", lua.create_function(dict::has_word)?)?;
    spell.set("add_word", lua.create_function(dict::add_word)?)?;
    spell.set("remove_word", lua.create_function(dict::remove_word)?)?;
    spell.set("set_language", lua.create_function(dict::set_language)?)?;
    spell.set("check_word", lua.create_function(check::check_word)?)?;
    spell.set("check_text", lua.create_function(check::check_text)?)?;
    spell.set("add_ignore", lua.create_function(check::add_ignore)?)?;
    spell.set("clear_ignores", lua.create_function(check::clear_ignores)?)?;
    spell.set("suggest", lua.create_function(suggest::suggest)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("spell", spell)?;
    lua.globals().set("ext", ext)?;

    Ok(())
}
```

- [ ] **Step 2: cargo check 验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过

---

### Task 5: 更新 `lib.rs` — 注册 spell 模块

**Files:**
- Modify: `rust/src/lib.rs`

- [ ] **Step 1: 添加 pub mod spell**

在 `pub mod socket;` 之后添加：

```diff
 pub mod socket;
+pub mod spell;
 pub mod storage;
```

- [ ] **Step 2: is_available 列表添加 "spell"**

```diff
                     | "platform"
                     | "mime"
+                    | "spell"
             ))
```

- [ ] **Step 3: 注册 spell 子模块**

```diff
     // 注册 mime 子模块
     mime::register(lua)?;

+    // 注册 spell 子模块
+    spell::register(lua)?;
```

- [ ] **Step 4: Lua reg 块添加 spell**

```diff
         reg("mime",     ext.mime)
+        reg("spell",    ext.spell)
```

- [ ] **Step 5: cargo check 验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过

---

### Task 6: 添加集成测试

**Files:**
- Modify: `rust/src/lib.rs` (tests 模块)

- [ ] **Step 1: 在 tests 模块添加 spell 测试**

```rust
    #[test]
    fn spell_module_registered() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.spell ~= nil)").exec().unwrap();
        lua.load("assert(ext.spell.init ~= nil)").exec().unwrap();
        lua.load("assert(ext.spell.has_word ~= nil)").exec().unwrap();
        lua.load("assert(ext.spell.suggest ~= nil)").exec().unwrap();
    }

    #[test]
    fn spell_is_available() {
        let lua = new_vm().unwrap();
        let r: bool = lua.load("return ext.is_available('spell')").eval().unwrap();
        assert!(r);
    }

    #[test]
    fn spell_init_and_check() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.spell.init("./data/dictionaries", "en_US")
            assert(ext.spell.has_word("hello"), "hello should exist")
            assert(ext.spell.has_word("email"), "email should exist")
            assert(not ext.spell.has_word("xyznonexistent"), "fake word should not exist")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn spell_add_and_remove_word() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.spell.init("./data/dictionaries", "en_US")
            ext.spell.add_word("microbiosis")
            assert(ext.spell.has_word("microbiosis"), "added word should exist")
            ext.spell.remove_word("microbiosis")
            assert(not ext.spell.has_word("microbiosis"), "removed word should not exist")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn spell_suggest() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.spell.init("./data/dictionaries", "en_US")
            local suggestions = ext.spell.suggest("recieve", 3)
            assert(#suggestions > 0, "should have suggestions")
            assert(suggestions[1] == "receive", "first suggestion should be receive")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn spell_check_text() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.spell.init("./data/dictionaries", "en_US")
            local result = ext.spell.check_text("hello wrld xyz123")
            assert(result.errors ~= nil, "errors table missing")
            assert(result.stats ~= nil, "stats table missing")
            assert(result.stats.words_checked >= 2, "should check at least 2 words")
        "#,
        )
        .exec()
        .unwrap();
    }
```

- [ ] **Step 2: 运行测试**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo test --lib 2>&1
```
Expected: 所有测试通过（含新增 spell 测试）

---

### Task 7: 删除旧 Lua 文件

**Files:**
- Delete: `src/xiyan/spell/XiYuanSpellChecker.lua`
- Delete: `src/xiyan/spell/XiYuanDictionary.lua`
- Delete: `src/xiyan/spell/index.lua`

- [ ] **Step 1: 删除文件**

```powershell
Set-Location "D:\Github\XiYuanMailbox"; git rm src/xiyan/spell/XiYuanSpellChecker.lua src/xiyan/spell/XiYuanDictionary.lua src/xiyan/spell/index.lua
```

- [ ] **Step 2: 验证编译和测试**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo build 2>&1; cargo test --lib 2>&1
```
Expected: 编译通过，全量测试通过

---

### Task 8: 最终验证

- [ ] **Step 1: 全量 cargo test**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo test 2>&1
```
Expected: ALL tests pass

- [ ] **Step 2: cargo build 零警告**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo build 2>&1
```
Expected: 编译成功

- [ ] **Step 3: 检查残留引用**

```powershell
Set-Location "D:\Github\XiYuanMailbox"; git grep "XiYuanSpellChecker\|XiYuanDictionary" src/ 2>&1
```
Expected: 无结果

- [ ] **Step 4: 最终提交**
