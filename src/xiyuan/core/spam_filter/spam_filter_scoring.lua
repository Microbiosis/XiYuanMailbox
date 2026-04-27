--[[
    Spam Filter Module - Scoring
    垃圾邮件过滤模块 - 评分引擎
    Contains spam scoring functions.
    包含垃圾邮件评分函数。
]]
-- ============================================================================
-- Load dependencies / 加载依赖
-- ============================================================================
local spam_filter_core = require("xiyuan.core.spam_filter.spam_filter_core")
local _spam_filter_rules = require("xiyuan.core.spam_filter.spam_filter_rules")
local RuleCategory = spam_filter_core.RuleCategory
local SpamLevel = spam_filter_core.SpamLevel
local SpamAction = spam_filter_core.SpamAction
local config = spam_filter_core.config
local state = spam_filter_core.state
local parse_email = spam_filter_core.parse_email
local normalize_text = spam_filter_core.normalize_text
local __logger = {}
pcall(function() logger = require("xiyuan.core.logger") end)
-- ============================================================================
-- Field Extraction / 字段提取
-- ============================================================================
local function extract_fields(email)
    local fields = {
        from = parse_email(email.from or email.sender or ""),
        sender = parse_email(email.sender or ""),
        reply_to = parse_email(email.reply_to or ""),
        to = parse_email(email.to or ""),
        subject = normalize_text(email.subject or ""),
        body = normalize_text(email.body or ""),
        headers = email.headers or {},
        attachments = email.attachments or {},
        links = email.links or {}
    }
    fields.domain = fields.from and fields.from:match("@(.+)") or ""
    fields.username = fields.from and fields.from:match("^([^@]+)") or ""
    return fields
end
local function match_pattern(text, pattern)
    if not text or not pattern then return false, 0 end
    local success, result = pcall(function() return string.match(text, pattern) end)
    if success and result then return true, 1 end
    return false, 0
end
local function score_rule(email_fields, rule)
    if not rule.enabled then return 0 end
    local score = 0
    local text_to_match
    if rule.score_field then
        text_to_match = email_fields[rule.score_field] or ""
    else
        text_to_match = table.concat({email_fields.from or "", email_fields.subject or "", email_fields.body or "", email_fields.sender or ""}, " ")
    end
    local matched, _ = match_pattern(text_to_match, rule.pattern)
    if matched then score = rule.score * rule.weight end
    return score
end
local function score_content(email_fields, category)
    local total_score = 0
    if category == RuleCategory.LINK then
        for _, link in ipairs(email_fields.links or {}) do
            for _, rule in pairs(state.rules) do
                if rule.category == RuleCategory.LINK then
                    local matched, _ = match_pattern(link, rule.pattern)
                    if matched then total_score = total_score + (rule.score * rule.weight) end
                end
            end
        end
    elseif category == RuleCategory.ATTACHMENT then
        for _, attachment in ipairs(email_fields.attachments or {}) do
            for _, rule in pairs(state.rules) do
                if rule.category == RuleCategory.ATTACHMENT then
                    local matched, _ = match_pattern(attachment.filename or "", rule.pattern)
                    if matched then total_score = total_score + (rule.score * rule.weight) end
                end
            end
        end
    end
    return total_score
end
local function get_spam_level(score)
    if score <= config.thresholds.safe then return SpamLevel.SAFE
    elseif score <= config.thresholds.low then return SpamLevel.LOW
    elseif score <= config.thresholds.medium then return SpamLevel.MEDIUM
    elseif score <= config.thresholds.high then return SpamLevel.HIGH
    else return SpamLevel.SPAM end
end
local function get_action_for_level(level)
    return config.actions[level] or SpamAction.DELIVER
end
-- ============================================================================
-- Main Scoring Function / 主评分函数
-- ============================================================================
local function check_whitelist(sender)
    if not config.enable_whitelist then return false, 0 end
    if spam_filter_core.is_whitelisted(sender) then return true, 0 end
    return false, 0
end
local function check_blacklist(sender)
    if not config.enable_blacklist then return false, 0 end
    local is_blacklisted, blacklist_score = spam_filter_core.is_blacklisted(sender)
    if is_blacklisted then return true, blacklist_score end
    return false, 0
end
local function apply_scoring_rules(fields)
    local total_score = 0
    local matched_rules = {}
    local breakdown = {}
    for rule_id, rule in pairs(state.rules) do
        if rule.enabled then
            local rule_score
            if rule.category == RuleCategory.LINK or rule.category == RuleCategory.ATTACHMENT then
                rule_score = score_content(fields, rule.category)
            else
                rule_score = score_rule(fields, rule)
            end
            if rule_score > 0 then
                total_score = total_score + rule_score
                table.insert(matched_rules, {rule_id = rule_id, rule_name = rule.name, score = rule_score, category = rule.category})
                breakdown[rule.category] = (breakdown[rule.category] or 0) + rule_score
            end
        end
    end
    return total_score, matched_rules, breakdown
end
function spam_filter_core.score_email(email)
    if not state.initialized then spam_filter_core.init() end
    local fields = extract_fields(email)
    local is_whitelisted = check_whitelist(fields.from)
    if is_whitelisted then
        return {score = 0, level = SpamLevel.SAFE, action = SpamAction.DELIVER, is_spam = false, from_whitelist = true, matched_rules = {}, breakdown = {}}
    end
    local is_blacklisted, blacklist_score = check_blacklist(fields.from)
    if is_blacklisted then
        return {score = blacklist_score, level = SpamLevel.SPAM, action = SpamAction.REJECT, is_spam = true, from_blacklist = true, matched_rules = {}, breakdown = {}}
    end
    local raw_score, matched_rules, breakdown = apply_scoring_rules(fields)
    local total_score = (raw_score * 10 + 0.5) // 10
    local level = get_spam_level(total_score)
    local action = get_action_for_level(level)
    local is_spam = level == SpamLevel.HIGH or level == SpamLevel.SPAM
    state.stats.total_checked = state.stats.total_checked + 1
    if is_spam then state.stats.spam_caught = state.stats.spam_caught + 1 end
    return {score = total_score, level = level, action = action, is_spam = is_spam, from_whitelist = false, from_blacklist = false, matched_rules = matched_rules, breakdown = breakdown, sender = fields.from, subject = fields.subject}
end
return spam_filter_core
