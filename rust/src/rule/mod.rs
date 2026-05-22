// rule/mod.rs — 规则引擎模块组入口

pub mod engine;
pub mod matcher;

use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

#[derive(Clone)]
pub struct Condition {
    pub field: String,
    pub operator: String,
    pub value: String,
    pub header: Option<String>,
}

#[derive(Clone)]
pub struct Action {
    pub action_type: String,
    pub params: HashMap<String, String>,
}

#[derive(Clone)]
pub struct Rule {
    pub id: String,
    pub name: String,
    pub rule_type: String,
    pub status: String,
    pub priority: u8,
    pub logic: String,
    pub conditions: Vec<Condition>,
    pub actions: Vec<Action>,
    pub folders: Vec<String>,
    pub stop_on_match: bool,
    pub created_at: i64,
    pub enabled: bool,
}

pub struct RuleStore {
    pub rules: HashMap<String, Rule>,
}

static STORE: OnceLock<RwLock<RuleStore>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<RuleStore> {
    STORE.get_or_init(|| RwLock::new(RuleStore { rules: HashMap::new() }))
}

use mlua::{Lua, Result as LuaResult, Table};

/// 注册 ext.rule 子表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let rule = lua.create_table()?;
    rule.set("add_rule",    lua.create_function(engine::add_rule)?)?;
    rule.set("remove_rule", lua.create_function(engine::remove_rule)?)?;
    rule.set("get_rule",    lua.create_function(engine::get_rule)?)?;
    rule.set("get_rules",   lua.create_function(engine::get_rules)?)?;
    rule.set("evaluate",    lua.create_function(engine::evaluate)?)?;
    rule.set("execute",     lua.create_function(engine::execute)?)?;
    rule.set("set_enabled", lua.create_function(engine::set_enabled)?)?;
    rule.set("clear_rules", lua.create_function(engine::clear_rules)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("rule", rule)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
