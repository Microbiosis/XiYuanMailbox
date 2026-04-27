--[[
    Spam Filter Module - Main Entry
    垃圾邮件过滤模块 - 主入口
    Provides rule-based spam scoring with configurable thresholds,
    whitelist/blacklist management, and email quarantine features.
    提供基于规则的垃圾邮件评分系统，支持可配置阈值、白名单/黑名单管理
    和邮件隔离功能。

    Submodules:
    - spam_filter_core: Core constants, utilities, and state
    - spam_filter_rules: Rule management
    - spam_filter_scoring: Spam scoring engine
    - spam_filter_lists: Whitelist/blacklist management
]]
-- ============================================================================
-- Load submodules / 加载子模块
-- ============================================================================
local spam_filter_core = require("xiyuan.core.spam_filter.spam_filter_core")
local spam_filter_rules = require("xiyuan.core.spam_filter.spam_filter_rules")
local spam_filter_scoring = require("xiyuan.core.spam_filter.spam_filter_scoring")
local spam_filter_lists = require("xiyuan.core.spam_filter.spam_filter_lists")
-- ============================================================================
-- Re-export core functions / 重导出核心函数
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    Level = spam_filter_core.Level,
    Action = spam_filter_core.Action,
    RuleCategory = spam_filter_core.RuleCategory
}
for k, v in pairs(spam_filter_core) do
    _M[k] = v
end
-- ============================================================================
-- Initialize / 初始化
-- ============================================================================
local platform = require("xiyuan.lib.utils.platform")
local logger = {}
pcall(function() logger = require("xiyuan.core.logger") end)
function _M.init(user_config)
    spam_filter_core.deep_copy(spam_filter_core.default_config)
    if user_config then
        for key, value in pairs(user_config) do
            if type(value) == 'table' then
                spam_filter_core.config[key] = spam_filter_core.config[key] or {}
                for k, v in pairs(value) do spam_filter_core.config[key][k] = v end
            else
                spam_filter_core.config[key] = value
            end
        end
    end
    local dirs = {spam_filter_core.config.storage_path, spam_filter_core.config.quarantine_path}
    for _, dir in ipairs(dirs) do
        local mkdir_ok = platform.mkdir(dir)
        if not mkdir_ok then
            if logger.warn then logger.warn("Failed to create directory: " .. dir) end
        end
    end
    _M.load_rules()
    _M.load_whitelist()
    _M.load_blacklist()
    spam_filter_core.state.initialized = true
    if logger.info then logger.info("Spam filter module initialized") end
    return true
end
function _M.get_config()
    return spam_filter_core.deep_copy(spam_filter_core.config)
end
-- ============================================================================
-- Rule Management / 规则管理
-- ============================================================================
_M.create_rule = spam_filter_rules.create_rule
_M.get_rule = spam_filter_rules.get_rule
_M.update_rule = spam_filter_rules.update_rule
_M.delete_rule = spam_filter_rules.delete_rule
_M.get_all_rules = spam_filter_rules.get_all_rules
_M.enable_rule = spam_filter_rules.enable_rule
_M.disable_rule = spam_filter_rules.disable_rule
_M.load_rules = spam_filter_rules.load_rules
_M.save_rules = spam_filter_rules.save_rules
-- ============================================================================
-- Scoring / 评分
-- ============================================================================
_M.score_email = spam_filter_scoring.score_email
-- ============================================================================
-- Lists / 名单
-- ============================================================================
_M.add_to_whitelist = spam_filter_lists.add_to_whitelist
_M.remove_from_whitelist = spam_filter_lists.remove_from_whitelist
_M.is_whitelisted = spam_filter_lists.is_whitelisted
_M.get_whitelist = spam_filter_lists.get_whitelist
_M.load_whitelist = spam_filter_lists.load_whitelist
_M.add_to_blacklist = spam_filter_lists.add_to_blacklist
_M.remove_from_blacklist = spam_filter_lists.remove_from_blacklist
_M.is_blacklisted = spam_filter_lists.is_blacklisted
_M.get_blacklist = spam_filter_lists.get_blacklist
_M.load_blacklist = spam_filter_lists.load_blacklist
_M.quarantine_email = spam_filter_lists.quarantine_email
_M.get_quarantined = spam_filter_lists.get_quarantined
_M.release_from_quarantine = spam_filter_lists.release_from_quarantine
_M.delete_from_quarantine = spam_filter_lists.delete_from_quarantine
_M.get_all_quarantined = spam_filter_lists.get_all_quarantined
_M.get_stats = spam_filter_lists.get_stats
_M.reset_stats = spam_filter_lists.reset_stats
-- ============================================================================
-- User Feedback / 用户反馈
-- ============================================================================
function _M.report_false_positive(scoring_result)
    spam_filter_core.state.stats.false_positives = spam_filter_core.state.stats.false_positives + 1
    if scoring_result.matched_rules then
        for _, matched in ipairs(scoring_result.matched_rules) do
            local rule = spam_filter_core.state.rules[matched.rule_id]
            if rule then rule.score = math.max(0.1, rule.score * 0.9) end
        end
    end
    if scoring_result.sender then _M.add_to_whitelist(scoring_result.sender, "false_positive_auto_learn") end
    return true
end
function _M.report_false_negative(email)
    spam_filter_core.state.stats.false_negatives = spam_filter_core.state.stats.false_negatives + 1
    local sender = _M.parse_email(email.from or email.sender or "")
    if sender then _M.add_to_blacklist(sender, "false_negative_auto_learn", 10.0) end
    return true
end
function _M.generate_report(start_date, end_date)
    local stats = _M.get_stats()
    return {
        report_type = "spam_filter_compliance",
        generated_at = spam_filter_core.get_timestamp(),
        period = {start = start_date, ["end"] = end_date},
        statistics = stats,
        summary = {
            total_emails_checked = stats.total_checked,
            spam_detected = stats.spam_caught,
            detection_rate = stats.spam_detection_rate .. "%"
        }
    }
end
return _M
