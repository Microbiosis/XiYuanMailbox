// spell/mod.rs — 拼写检查模块组入口
// 纯 Rust 数据结构和子模块。

pub mod check;
pub mod dict;
pub mod suggest;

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
            ignore_patterns: vec![
                "%d+".to_string(),
                "https?://[%w%-%.%_]+".to_string(),
                "[%w%+%-%.]+@[%w%+%-%.%_]+".to_string(),
                "0x[%da-fA-F]+".to_string(),
                "<[^>]+>".to_string(),
                "&[%w#]+;".to_string(),
            ],
            language: "en_US".to_string(),
            dict_dir: String::new(),
        })
    })
}
