// check.rs — 单词提取、标准化、拼写检查

use mlua::{Lua, Result as LuaResult, Value};

struct WordInfo {
    word: String,
    line: i64,
    column: usize,
    offset: usize,
}

fn extract_words(text: &str) -> Vec<WordInfo> {
    let mut words = Vec::new();
    let mut global_offset = 0usize;
    for (line_idx, line) in text.lines().enumerate() {
        let mut col = 0usize;
        let line_num = (line_idx + 1) as i64;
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
                    line: line_num,
                    column: start + 1,
                    offset: global_offset + start,
                });
            }
            col = end;
        }
        global_offset += line.len() + 1; // +1 for newline
    }
    words
}

pub fn matches_ignore_pattern(word: &str, patterns: &[String]) -> bool {
    for p in patterns {
        if p == "%d+" && word.chars().all(|c| c.is_ascii_digit()) {
            return true;
        }
        if p.starts_with("https?://") && word.contains("http") {
            return true;
        }
        if p.contains('@') && word.contains('@') {
            return true;
        }
        if p.contains("0x") && word.starts_with("0x") {
            return true;
        }
        if p.starts_with('<') && p.ends_with('>') && word.starts_with('<') && word.ends_with('>') {
            return true;
        }
        if p.starts_with('&') && p.ends_with(';') && word.starts_with('&') && word.ends_with(';') {
            return true;
        }
    }
    false
}

pub fn should_skip(word: &str, patterns: &[String], min_word_length: usize) -> bool {
    if word.len() < min_word_length {
        return true;
    }
    if !word.chars().any(|c| c.is_alphabetic()) {
        return true;
    }
    if matches_ignore_pattern(word, patterns) {
        return true;
    }
    false
}

/// ext.spell.check_word(word) → true | false, "err msg"
pub fn check_word(lua: &Lua, word: String) -> LuaResult<Value> {
    let state = super::get_state();
    let s = state.read().unwrap();
    let lower = word.to_lowercase();
    if s.dictionary.contains(&lower) {
        return Ok(Value::Boolean(true));
    }
    if matches_ignore_pattern(&word, &s.ignore_patterns) {
        return Ok(Value::Boolean(true));
    }
    Ok(Value::String(
        lua.create_string("Word not found in dictionary")?,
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
            let mut candidates: Vec<(usize, String)> = s
                .dictionary
                .iter()
                .filter_map(|dw| {
                    let dist = super::suggest::levenshtein_direct(&lower, dw);
                    if dist <= 2 {
                        Some((dist, dw.clone()))
                    } else {
                        None
                    }
                })
                .collect();
            candidates.sort_by_key(|(d, _)| *d);
            for (i, (_, w)) in candidates.iter().take(3).enumerate() {
                suggestions.set(i + 1, w.as_str())?;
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
