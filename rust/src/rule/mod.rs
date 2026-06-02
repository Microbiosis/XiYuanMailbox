// rule/mod.rs — 规则引擎
//
// 邮件自动分类/转发/标记规则。
// 数据结构 + redb 持久化 + 全局状态。

pub mod engine;
pub mod matcher;

use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Condition {
    pub field: String,
    pub operator: String,
    pub value: String,
    #[serde(default)]
    pub header: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Action {
    pub action_type: String,
    #[serde(default)]
    pub params: HashMap<String, String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Rule {
    pub id: String,
    pub name: String,
    #[serde(default = "default_rule_type")]
    pub rule_type: String,
    #[serde(default = "default_status")]
    pub status: String,
    #[serde(default = "default_priority")]
    pub priority: u8,
    #[serde(default = "default_logic")]
    pub logic: String,
    #[serde(default)]
    pub conditions: Vec<Condition>,
    #[serde(default)]
    pub actions: Vec<Action>,
    #[serde(default)]
    pub folders: Vec<String>,
    #[serde(default = "default_true")]
    pub stop_on_match: bool,
    #[serde(default)]
    pub created_at: i64,
    #[serde(default = "default_true")]
    pub enabled: bool,
}

fn default_rule_type() -> String {
    "inbox".into()
}
fn default_status() -> String {
    "enabled".into()
}
fn default_priority() -> u8 {
    5
}
fn default_logic() -> String {
    "all".into()
}
fn default_true() -> bool {
    true
}

pub struct RuleStore {
    pub rules: HashMap<String, Rule>,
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
        let mut rules = HashMap::new();
        // 启动时从 redb 恢复规则
        if let Ok(db) = crate::api::storage::ensure_store() {
            if let Ok(saved) = db.get_rules() {
                for rule in saved {
                    rules.insert(rule.id.clone(), rule);
                }
            }
        }
        let mut store = RuleStore {
            rules,
            sorted_cache: Vec::new(),
        };
        store.rebuild_cache();
        RwLock::new(store)
    })
}
