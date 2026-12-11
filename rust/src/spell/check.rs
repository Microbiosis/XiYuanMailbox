// check.rs — 单词提取、标准化、拼写检查
// 纯 Rust 拼写检查。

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

/// 检查单个单词（纯 Rust）
pub fn check_word(word: &str) -> bool {
    let state = super::get_state();
    let s = crate::read_or_recover(state, "Spell.state");
    let lower = word.to_lowercase();
    if s.dictionary.contains(&lower) {
        return true;
    }
    if matches_ignore_pattern(word, &s.ignore_patterns) {
        return true;
    }
    false
}

/// 拼写检查结果
pub struct SpellError {
    pub word: String,
    pub line: i64,
    pub column: usize,
    pub offset: usize,
    pub suggestions: Vec<String>,
}

/// 拼写检查统计
pub struct SpellStats {
    pub words_checked: i64,
    pub errors_found: i64,
    pub words_skipped: i64,
}

/// 检查文本（纯 Rust）
pub fn check_text(text: &str) -> (Vec<SpellError>, SpellStats) {
    let state = super::get_state();
    let s = crate::read_or_recover(state, "Spell.state");
    let min_word_length = 2usize;
    let mut words_checked = 0i64;
    let mut errors_found = 0i64;
    let mut words_skipped = 0i64;

    let words = extract_words(text);
    let mut errors = Vec::new();

    for wi in &words {
        words_checked += 1;
        if should_skip(&wi.word, &s.ignore_patterns, min_word_length) {
            words_skipped += 1;
            continue;
        }
        let lower = wi.word.to_lowercase();
        if !s.dictionary.contains(&lower) {
            errors_found += 1;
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
            let suggestions: Vec<String> =
                candidates.iter().take(3).map(|(_, w)| w.clone()).collect();
            errors.push(SpellError {
                word: wi.word.clone(),
                line: wi.line,
                column: wi.column,
                offset: wi.offset,
                suggestions,
            });
        }
    }

    let stats = SpellStats {
        words_checked,
        errors_found,
        words_skipped,
    };
    (errors, stats)
}

/// 添加忽略模式（纯 Rust）
pub fn add_ignore(pattern: &str) {
    let state = super::get_state();
    let mut s = crate::write_or_recover(state, "Spell.state");
    s.ignore_patterns.push(pattern.to_string());
}

/// 清空忽略模式（纯 Rust）
pub fn clear_ignores() {
    let state = super::get_state();
    let mut s = crate::write_or_recover(state, "Spell.state");
    s.ignore_patterns.clear();
}
