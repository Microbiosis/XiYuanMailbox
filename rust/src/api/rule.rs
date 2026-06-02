// api/rule.rs — 规则引擎 API (Flutter → Rust)
//
// 规则 CRUD + 匹配执行 + 统计 + 导入导出。

use serde::{Deserialize, Serialize};
use std::collections::HashMap;

/// 规则信息（FRB 传输对象）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct RuleInfo {
    pub id: String,
    pub name: String,
    pub rule_type: String,
    pub status: String,
    pub priority: u8,
    pub logic: String,
    pub conditions: Vec<ConditionInfo>,
    pub actions: Vec<ActionInfo>,
    pub folders: Vec<String>,
    pub stop_on_match: bool,
    pub created_at: i64,
    pub enabled: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ConditionInfo {
    pub field: String,
    pub operator: String,
    pub value: String,
    #[serde(default)]
    pub header: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ActionInfo {
    pub action_type: String,
    #[serde(default)]
    pub params: HashMap<String, String>,
}

/// 规则执行结果
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct RuleExecuteResult {
    pub matched_rule_ids: Vec<String>,
    pub actions_executed: Vec<ActionResult>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ActionResult {
    pub action_type: String,
    pub success: bool,
}

fn rule_to_info(r: &crate::rule::Rule) -> RuleInfo {
    RuleInfo {
        id: r.id.clone(),
        name: r.name.clone(),
        rule_type: r.rule_type.clone(),
        status: r.status.clone(),
        priority: r.priority,
        logic: r.logic.clone(),
        conditions: r
            .conditions
            .iter()
            .map(|c| ConditionInfo {
                field: c.field.clone(),
                operator: c.operator.clone(),
                value: c.value.clone(),
                header: c.header.clone(),
            })
            .collect(),
        actions: r
            .actions
            .iter()
            .map(|a| ActionInfo {
                action_type: a.action_type.clone(),
                params: a.params.clone(),
            })
            .collect(),
        folders: r.folders.clone(),
        stop_on_match: r.stop_on_match,
        created_at: r.created_at,
        enabled: r.enabled,
    }
}

fn info_to_rule(info: &RuleInfo) -> crate::rule::Rule {
    crate::rule::Rule {
        id: info.id.clone(),
        name: info.name.clone(),
        rule_type: info.rule_type.clone(),
        status: info.status.clone(),
        priority: info.priority,
        logic: info.logic.clone(),
        conditions: info
            .conditions
            .iter()
            .map(|c| crate::rule::Condition {
                field: c.field.clone(),
                operator: c.operator.clone(),
                value: c.value.clone(),
                header: c.header.clone(),
            })
            .collect(),
        actions: info
            .actions
            .iter()
            .map(|a| crate::rule::Action {
                action_type: a.action_type.clone(),
                params: a.params.clone(),
            })
            .collect(),
        folders: info.folders.clone(),
        stop_on_match: info.stop_on_match,
        created_at: info.created_at,
        enabled: info.enabled,
    }
}

/// 添加规则
pub fn api_rule_add(rule: RuleInfo) -> anyhow::Result<String> {
    let id = rule.id.clone();
    crate::rule::engine::add_rule(info_to_rule(&rule));
    Ok(id)
}

/// 获取单条规则
pub fn api_rule_get(id: String) -> anyhow::Result<Option<RuleInfo>> {
    Ok(crate::rule::engine::get_rule(&id)
        .as_ref()
        .map(rule_to_info))
}

/// 列出所有规则 ID
pub fn api_rule_list() -> anyhow::Result<Vec<String>> {
    Ok(crate::rule::engine::get_rules())
}

/// 删除规则
pub fn api_rule_delete(id: String) -> anyhow::Result<bool> {
    Ok(crate::rule::engine::remove_rule(&id))
}

/// 更新规则
pub fn api_rule_update(id: String, patch: HashMap<String, String>) -> anyhow::Result<bool> {
    Ok(crate::rule::engine::update_rule(&id, &patch))
}

/// 设置启用状态
pub fn api_rule_set_enabled(id: String, enabled: bool) -> anyhow::Result<bool> {
    Ok(crate::rule::engine::set_enabled(&id, enabled))
}

/// 复制规则
pub fn api_rule_duplicate(id: String, new_name: Option<String>) -> anyhow::Result<Option<String>> {
    Ok(crate::rule::engine::duplicate_rule(
        &id,
        new_name.as_deref(),
    ))
}

/// 执行规则匹配 + 动作
pub fn api_rule_execute(
    fields: HashMap<String, String>,
    folder: Option<String>,
    mode: Option<String>,
    mail_id: String,
) -> anyhow::Result<RuleExecuteResult> {
    let (matched_ids, actions) =
        crate::rule::engine::execute(&fields, folder.as_deref(), mode.as_deref());
    let action_results = crate::rule::engine::execute_actions(&actions, &mail_id);
    Ok(RuleExecuteResult {
        matched_rule_ids: matched_ids,
        actions_executed: action_results
            .into_iter()
            .map(|(t, ok)| ActionResult {
                action_type: t,
                success: ok,
            })
            .collect(),
    })
}

/// 规则统计
pub fn api_rule_stats() -> anyhow::Result<HashMap<String, u32>> {
    Ok(crate::rule::engine::get_stats())
}

/// 导出规则 JSON
pub fn api_rule_export() -> anyhow::Result<String> {
    crate::rule::engine::export_rules().map_err(|e| anyhow::anyhow!("{e}"))
}

/// 导入规则 JSON
pub fn api_rule_import(json: String) -> anyhow::Result<u32> {
    crate::rule::engine::import_rules(&json)
        .map(|c| c as u32)
        .map_err(|e| anyhow::anyhow!("{e}"))
}

/// 清空规则
pub fn api_rule_clear() -> anyhow::Result<bool> {
    crate::rule::engine::clear_rules();
    Ok(true)
}
