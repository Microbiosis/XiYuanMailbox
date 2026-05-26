// suggest.rs — Levenshtein 距离、建议生成、常见错词映射

use mlua::{Lua, Result as LuaResult, Value};
use std::collections::HashMap;

/// 常见英语拼写错误 → 正确拼写
pub fn common_misspellings() -> HashMap<&'static str, &'static str> {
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
pub fn levenshtein(s1: &str, s2: &str) -> usize {
    let b1 = s1.as_bytes();
    let b2 = s2.as_bytes();
    let len1 = b1.len();
    let len2 = b2.len();
    if len1 == 0 {
        return len2;
    }
    if len2 == 0 {
        return len1;
    }

    let mut prev: Vec<usize> = (0..=len2).collect();
    let mut curr = vec![0usize; len2 + 1];

    for i in 1..=len1 {
        curr[0] = i;
        for j in 1..=len2 {
            let cost = if b1[i - 1] == b2[j - 1] { 0 } else { 1 };
            curr[j] = (prev[j] + 1).min(curr[j - 1] + 1).min(prev[j - 1] + cost);
        }
        std::mem::swap(&mut prev, &mut curr);
    }
    prev[len2]
}

/// pub(crate): 供 check.rs 直接调用（无需通过 Lua 序列化）
pub(crate) fn levenshtein_direct(s1: &str, s2: &str) -> usize {
    levenshtein(s1, s2)
}

/// ext.spell.suggest(word, limit) → {word1, word2, ...}
pub fn suggest(lua: &Lua, (word, limit): (String, Option<usize>)) -> LuaResult<Value> {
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

    // 3. 按距离排序，取前 limit 个
    candidates.sort_by_key(|(d, _)| *d);
    let count = candidates.len().min(limit);
    let tbl = lua.create_table_with_capacity(count, 0)?;
    for (i, (_, w)) in candidates.iter().take(count).enumerate() {
        tbl.set(i + 1, w.as_str())?;
    }
    Ok(Value::Table(tbl))
}
