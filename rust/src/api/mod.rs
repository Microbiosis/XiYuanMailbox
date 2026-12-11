// api/mod.rs — Flutter ↔ Rust 桥接层 (flutter_rust_bridge 生成入口)
//
// 编译期 frb_codegen 从此文件生成 Dart 类。
//
// 调用路径:
//   直通轨 (已迁移): Dart → FRB → api/storage.rs → storage/store.rs (redb)
//     - fetch_inbox, fetch_mail, toggle_read, toggle_star, delete, search, search_query
//     - account_info (从 ACTIVE_ACCOUNT 全局解析)
//   直通轨: 所有函数均走 Rust 直调

use std::sync::{Arc, OnceLock};

// storage 子模块在 api/storage.rs 中导入，此处保留全局句柄类型引用
use crate::storage::{Searcher, Store};

/// 双核存储引擎全局句柄（首次访问时惰性初始化，Flutter/CLI 共享）
static STORE: OnceLock<Arc<Store>> = OnceLock::new();
static SEARCHER: OnceLock<Arc<Searcher>> = OnceLock::new();
static STORAGE_INIT: std::sync::Mutex<()> = std::sync::Mutex::new(());

// frb_generated.rs 生成代码需要此类型在 api 模块作用域内
#[doc(hidden)]
pub use serde_json::Value;

// ═══════════════════════════════════════════════════════════
// 子模块拆分（每个子模块按域组织，mod.rs 仅做声明与 re-export）
// ═══════════════════════════════════════════════════════════

pub mod app;
pub mod events;
pub mod idle;
pub mod models;
pub mod plugin_actions;
pub mod plugin_install;
pub mod plugin_lifecycle;
pub mod plugin_repo;
pub mod template;
pub use app::*;
pub use events::*;
pub use idle::*;
pub use models::*;
pub use plugin_actions::*;
pub use plugin_install::*;
pub use plugin_lifecycle::*;
pub use plugin_repo::*;
pub use template::*;

// ═══════════════════════════════════════════════════════════
// API 函数
// ═══════════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════════
// 插件 API
// ═══════════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════════
// 联系人 API
// ═══════════════════════════════════════════════════════════

// ContactInfo 定义在 models.rs

// ═══════════════════════════════════════════════════════════
// 联系人 API — 委托 contact 子模块 (redb 持久化)
// ═══════════════════════════════════════════════════════════

/// 获取联系人列表
pub fn api_fetch_contacts() -> anyhow::Result<Vec<ContactInfo>> {
    contact::api_contact_fetch_all()
}

/// 添加联系人
pub fn api_add_contact(
    name: String,
    email: String,
    phone: Option<String>,
    group_name: Option<String>,
) -> anyhow::Result<ContactInfo> {
    contact::api_contact_add(name, email, phone, group_name)
}

/// 更新联系人
pub fn api_update_contact(
    id: String,
    name: Option<String>,
    email: Option<String>,
    phone: Option<String>,
    group_name: Option<String>,
) -> anyhow::Result<bool> {
    contact::api_contact_update(id, name, email, phone, group_name)
}

/// 删除联系人
pub fn api_delete_contact(id: String) -> anyhow::Result<bool> {
    contact::api_contact_delete(id)
}

// ═══════════════════════════════════════════════════════════
// 子模块声明 — 按子系统拆分，消除 589 行单文件
// ═══════════════════════════════════════════════════════════

pub mod account;
pub mod ai;
pub mod canvas;
pub mod cleanup;
pub mod contact;
pub mod e2ee;
pub mod export;
pub mod offline;
pub mod rule;
pub mod storage;

// Canvas 像素画布 API
pub use canvas::*;

// ═══════════════════════════════════════════════════════════
// 存储引擎直通轨 — 薄包装函数 (FRB codegen 扫描入口)
//
// FRB 只扫描 rust_input (crate::api) 中直接定义的 pub fn，
// 子模块函数需在此处显式委托，Dart 侧才能生成绑定。
// Rust 内部仍可直接调用 storage::* 函数。
// ═══════════════════════════════════════════════════════════

/// 初始化存储引擎（直通轨惰性初始化）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_init() -> anyhow::Result<bool> {
    storage::api_storage_init()
}

/// 搜索邮件（直通轨，支持多条件过滤）
pub fn api_storage_search(
    text: Option<String>,
    folder: Option<String>,
    is_read: Option<bool>,
    is_starred: Option<bool>,
    has_attachments: Option<bool>,
    limit: Option<usize>,
    offset: Option<usize>,
) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_search(
        text,
        folder,
        is_read,
        is_starred,
        has_attachments,
        limit,
        offset,
    )
}

/// 切换已读状态（直通轨）
pub fn api_storage_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_read(mail_id)
}

/// 切换星标状态（直通轨）
pub fn api_storage_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_star(mail_id)
}

/// 删除邮件（直通轨）
pub fn api_storage_delete(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_delete(mail_id)
}

/// 获取单封邮件（直通轨）
pub fn api_storage_fetch_mail(mail_id: String) -> anyhow::Result<Option<MailInfo>> {
    storage::api_storage_fetch_mail(mail_id)
}

/// 按文件夹获取邮件列表（直通轨）
pub fn api_storage_fetch_inbox(
    folder: String,
    limit: u32,
    offset: u32,
) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_fetch_inbox(folder, limit, offset)
}

/// IMAP 风格查询字符串搜索（直通轨）
pub fn api_storage_search_query(query: String) -> anyhow::Result<SearchResult> {
    storage::api_storage_search_query(query)
}

// ═══════════════════════════════════════════════════════════
// 兼容层 — FRB 生成代码仍引用旧函数名，委托到直通轨
// ═══════════════════════════════════════════════════════════

/// 获取收件箱（兼容旧名，委托 storage 直通轨）
pub fn api_fetch_inbox(folder: String, limit: u32, offset: u32) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_fetch_inbox(folder, limit, offset)
}

/// 获取单封邮件（兼容旧名，委托 storage 直通轨）
pub fn api_fetch_mail(mail_id: String) -> anyhow::Result<MailInfo> {
    storage::api_storage_fetch_mail(mail_id)?.ok_or_else(|| anyhow::anyhow!("邮件不存在"))
}

/// 删除邮件（兼容旧名，委托 storage 直通轨）
pub fn api_delete_mail(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_delete(mail_id)
}

/// 搜索邮件（兼容旧名，委托 storage 直通轨）
pub fn api_search_mails(query: String) -> anyhow::Result<SearchResult> {
    storage::api_storage_search_query(query)
}

/// 切换星标（兼容旧名，委托 storage 直通轨）
pub fn api_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_star(mail_id)
}

/// 切换已读（兼容旧名，委托 storage 直通轨）
pub fn api_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_read(mail_id)
}

// ═══════════════════════════════════════════════════════════
// 账户管理直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 保存账户（直通轨）
pub fn api_account_save(
    name: String,
    email: String,
    password: String,
    imap_host: String,
    imap_port: u16,
    smtp_host: String,
    smtp_port: u16,
    auth_type: String,
) -> anyhow::Result<account::AccountListItem> {
    account::api_account_save(
        name, email, password, imap_host, imap_port, smtp_host, smtp_port, auth_type,
    )
}

/// 列出所有账户（直通轨）
pub fn api_account_list() -> anyhow::Result<Vec<account::AccountListItem>> {
    account::api_account_list()
}

/// 删除账户（直通轨）
pub fn api_account_delete(id: String) -> anyhow::Result<bool> {
    account::api_account_delete(id)
}

/// 测试账户连接（直通轨）
pub fn api_account_test_connection(id: String) -> anyhow::Result<account::ConnectionTestResult> {
    account::api_account_test_connection(id)
}

/// 切换活跃账户（直通轨）
pub fn api_account_set_active(id: String) -> anyhow::Result<bool> {
    account::api_account_set_active(id)
}

// ═══════════════════════════════════════════════════════════
// E2EE 直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 生成 PGP 密钥对
pub fn api_e2ee_generate_keypair(
    user_id: String,
    passphrase: String,
) -> anyhow::Result<e2ee::E2EEKeyInfo> {
    e2ee::api_e2ee_generate_keypair(user_id, passphrase)
}

/// 导出公钥
pub fn api_e2ee_export_public_key(fingerprint: String) -> anyhow::Result<String> {
    e2ee::api_e2ee_export_public_key(fingerprint)
}

/// 导入公钥
pub fn api_e2ee_import_public_key(armored_key: String) -> anyhow::Result<e2ee::E2EEKeyInfo> {
    e2ee::api_e2ee_import_public_key(armored_key)
}

/// 加载私钥
pub fn api_e2ee_load_private_key(
    fingerprint: String,
    passphrase: String,
) -> anyhow::Result<e2ee::E2EEOperationResult> {
    e2ee::api_e2ee_load_private_key(fingerprint, passphrase)
}

/// 列出密钥
pub fn api_e2ee_list_keys() -> anyhow::Result<Vec<e2ee::E2EEKeyInfo>> {
    e2ee::api_e2ee_list_keys()
}

/// 删除密钥
pub fn api_e2ee_delete_key(fingerprint: String) -> anyhow::Result<e2ee::E2EEOperationResult> {
    e2ee::api_e2ee_delete_key(fingerprint)
}

/// 加密邮件
pub fn api_e2ee_encrypt_mail(plaintext: String, recipient_email: String) -> anyhow::Result<String> {
    e2ee::api_e2ee_encrypt_mail(plaintext, recipient_email)
}

/// 解密邮件
pub fn api_e2ee_decrypt_mail(ciphertext: String) -> anyhow::Result<String> {
    e2ee::api_e2ee_decrypt_mail(ciphertext)
}

// ═══════════════════════════════════════════════════════════
// 离线队列直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 入队离线操作
pub fn api_offline_enqueue(
    op_type: String,
    params: std::collections::HashMap<String, String>,
    priority: Option<u8>,
) -> anyhow::Result<bool> {
    offline::api_offline_enqueue(op_type, params, priority)
}

/// 列出所有离线操作
pub fn api_offline_list() -> anyhow::Result<Vec<offline::OfflineOpInfo>> {
    offline::api_offline_list()
}

/// 获取队列大小
pub fn api_offline_size() -> anyhow::Result<u32> {
    offline::api_offline_size()
}

/// 清空队列
pub fn api_offline_clear() -> anyhow::Result<bool> {
    offline::api_offline_clear()
}

/// 设置网络状态
pub fn api_offline_set_network(status: String) -> anyhow::Result<bool> {
    offline::api_offline_set_network(status)
}

/// 手动触发重放
pub fn api_offline_replay() -> anyhow::Result<u32> {
    offline::api_offline_replay()
}

// ═══════════════════════════════════════════════════════════
// 规则引擎直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 添加规则
pub fn api_rule_add(rule_info: rule::RuleInfo) -> anyhow::Result<String> {
    rule::api_rule_add(rule_info)
}

/// 获取规则
pub fn api_rule_get(id: String) -> anyhow::Result<Option<rule::RuleInfo>> {
    rule::api_rule_get(id)
}

/// 列出规则 ID
pub fn api_rule_list() -> anyhow::Result<Vec<String>> {
    rule::api_rule_list()
}

/// 删除规则
pub fn api_rule_delete(id: String) -> anyhow::Result<bool> {
    rule::api_rule_delete(id)
}

/// 更新规则
pub fn api_rule_update(
    id: String,
    patch: std::collections::HashMap<String, String>,
) -> anyhow::Result<bool> {
    rule::api_rule_update(id, patch)
}

/// 设置启用状态
pub fn api_rule_set_enabled(id: String, enabled: bool) -> anyhow::Result<bool> {
    rule::api_rule_set_enabled(id, enabled)
}

/// 复制规则
pub fn api_rule_duplicate(id: String, new_name: Option<String>) -> anyhow::Result<Option<String>> {
    rule::api_rule_duplicate(id, new_name)
}

/// 执行规则匹配 + 动作
pub fn api_rule_execute(
    fields: std::collections::HashMap<String, String>,
    folder: Option<String>,
    mode: Option<String>,
    mail_id: String,
) -> anyhow::Result<rule::RuleExecuteResult> {
    rule::api_rule_execute(fields, folder, mode, mail_id)
}

/// 规则统计
pub fn api_rule_stats() -> anyhow::Result<std::collections::HashMap<String, u32>> {
    rule::api_rule_stats()
}

/// 导出规则 JSON
pub fn api_rule_export() -> anyhow::Result<String> {
    rule::api_rule_export()
}

/// 导入规则 JSON
pub fn api_rule_import(json: String) -> anyhow::Result<u32> {
    rule::api_rule_import(json)
}

/// 清空规则
pub fn api_rule_clear() -> anyhow::Result<bool> {
    rule::api_rule_clear()
}

// ═══════════════════════════════════════════════════════════
// 数据导出直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 导出邮件为 CSV
pub fn api_export_mails_csv(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_csv(folder, limit)
}

/// 导出邮件为 HTML
pub fn api_export_mails_html(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_html(folder, limit)
}

/// 导出邮件为 JSON
pub fn api_export_mails_json(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_json(folder, limit)
}

/// 导出联系人为 vCard
pub fn api_export_contacts_vcf() -> anyhow::Result<String> {
    export::api_export_contacts_vcf()
}

/// 导出联系人为 CSV
pub fn api_export_contacts_csv() -> anyhow::Result<String> {
    export::api_export_contacts_csv()
}

/// 导出联系人为 JSON
pub fn api_export_contacts_json() -> anyhow::Result<String> {
    export::api_export_contacts_json()
}

// ═══════════════════════════════════════════════════════════
// 清理向导直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 获取清理预设列表
pub fn api_cleanup_presets() -> anyhow::Result<Vec<cleanup::CleanupPresetInfo>> {
    cleanup::api_cleanup_presets()
}

/// 分析存储
pub fn api_cleanup_analyze(preset_name: String) -> anyhow::Result<cleanup::CleanupAnalysisResult> {
    cleanup::api_cleanup_analyze(preset_name)
}

/// 执行清理
pub fn api_cleanup_execute(preset_name: String) -> anyhow::Result<u32> {
    cleanup::api_cleanup_execute(preset_name)
}

/// 估算可释放空间
pub fn api_cleanup_estimate(preset_name: String) -> anyhow::Result<u64> {
    cleanup::api_cleanup_estimate(preset_name)
}

// ═══════════════════════════════════════════════════════════
// AI 集成直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 配置 AI 后端（自动探测协议 + 自动判定信任等级）
pub fn api_ai_setup(
    endpoint: String,
    api_key: Option<String>,
    model: Option<String>,
) -> anyhow::Result<ai::AiBackendInfo> {
    ai::api_ai_setup(endpoint, api_key, model)
}

/// 确认隐私风险
pub fn api_ai_confirm_privacy() -> anyhow::Result<bool> {
    ai::api_ai_confirm_privacy()
}

/// 获取 AI 状态
pub fn api_ai_status() -> anyhow::Result<ai::AiStatus> {
    ai::api_ai_status()
}

/// 检查 AI 是否可用
pub fn api_ai_is_available() -> anyhow::Result<bool> {
    ai::api_ai_is_available()
}

/// 通用 Chat 请求
pub fn api_ai_chat(
    prompt: String,
    system_prompt: Option<String>,
    model: Option<String>,
) -> anyhow::Result<String> {
    ai::api_ai_chat(prompt, system_prompt, model)
}

/// 邮件摘要
pub fn api_ai_summarize(text: String) -> anyhow::Result<String> {
    ai::api_ai_summarize(text)
}

/// 邮件翻译
pub fn api_ai_translate(text: String, target_lang: Option<String>) -> anyhow::Result<String> {
    ai::api_ai_translate(text, target_lang)
}

/// AI 回复草稿
pub fn api_ai_reply_draft(original_email: String, tone: Option<String>) -> anyhow::Result<String> {
    ai::api_ai_reply_draft(original_email, tone)
}

// 向后兼容包装（frb_generated.rs 旧版引用，codegen 后删除）
pub fn api_ai_setup_ollama(host: String) -> anyhow::Result<bool> {
    ai::api_ai_setup(host, None, None).map(|_| true)
}
pub fn api_ai_setup_openai(
    endpoint: String,
    api_key: String,
    model: Option<String>,
) -> anyhow::Result<bool> {
    ai::api_ai_setup(endpoint, Some(api_key), model).map(|_| true)
}
