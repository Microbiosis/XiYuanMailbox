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
    /// 预排序的规则 ID 缓存（优先级降序 → 创建时间升序），
    /// 在 add/remove/set_enabled/clear 时重建，execute 时直接使用
    pub sorted_cache: Vec<String>,
}

impl RuleStore {
    fn rebuild_cache(&mut self) {
        let mut entries: Vec<(&String, &Rule)> = self.rules.iter().collect();
        entries.sort_by(|a, b| {
            b.1.priority
                .cmp(&a.1.priority)
                .then(a.1.created_at.cmp(&b.1.created_at))
        });
        self.sorted_cache = entries.into_iter().map(|(id, _)| id.clone()).collect();
    }
}

static STORE: OnceLock<RwLock<RuleStore>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<RuleStore> {
    STORE.get_or_init(|| {
        RwLock::new(RuleStore {
            rules: HashMap::new(),
            sorted_cache: Vec::new(),
        })
    })
}

use mlua::{Lua, Result as LuaResult, Table};

/// 注册 ext.rule 子表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let rule = lua.create_table()?;
    rule.set("add_rule", lua.create_function(engine::add_rule)?)?;
    rule.set("remove_rule", lua.create_function(engine::remove_rule)?)?;
    rule.set("get_rule", lua.create_function(engine::get_rule)?)?;
    rule.set("get_rules", lua.create_function(engine::get_rules)?)?;
    rule.set("evaluate", lua.create_function(engine::evaluate)?)?;
    rule.set("execute", lua.create_function(engine::execute)?)?;
    rule.set("set_enabled", lua.create_function(engine::set_enabled)?)?;
    rule.set("clear_rules", lua.create_function(engine::clear_rules)?)?;
    rule.set("evaluate_smart_folder", lua.create_function(engine::evaluate_smart_folder)?)?;
    rule.set("update_rule", lua.create_function(engine::update_rule)?)?;
    rule.set("duplicate_rule", lua.create_function(engine::duplicate_rule)?)?;
    rule.set("export_rules", lua.create_function(engine::export_rules)?)?;
    rule.set("import_rules", lua.create_function(engine::import_rules)?)?;
    rule.set("get_stats", lua.create_function(engine::get_stats)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("rule", rule)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
