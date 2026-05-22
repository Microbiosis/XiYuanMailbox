// spell/mod.rs — 拼写检查模块组入口
// OnceLock<RwLock<SpellState>> 全局状态 + ext.spell.* 注册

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

use mlua::{Lua, Result as LuaResult, Table};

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
