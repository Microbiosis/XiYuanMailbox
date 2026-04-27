--[[
    Spam Filter Module - Rules
    垃圾邮件过滤模块 - 规则管理
    Contains rule management functions.
    包含规则管理函数。
]]
-- ============================================================================
-- Load core module / 加载核心模块
-- ============================================================================
local spam_filter_core = require("xiyuan.core.spam_filter.spam_filter_core")
local RuleCategory = spam_filter_core.RuleCategory
local state = spam_filter_core.state
local logger = {}
pcall(function() logger = require("xiyuan.core.logger") end)
-- ============================================================================
-- Rule Management / 规则管理
-- ============================================================================
function spam_filter_core.create_rule(rule)
    if not rule.id or not rule.name then return false, "Rule must have id and name" end
    rule.category = rule.category or RuleCategory.KEYWORD
    rule.score = rule.score or 1.0
    rule.weight = rule.weight or 1.0
    rule.enabled = rule.enabled ~= false
    rule.description = rule.description or ""
    state.rules[rule.id] = rule
    return true
end
function spam_filter_core.get_rule(rule_id)
    return state.rules[rule_id]
end
function spam_filter_core.update_rule(rule_id, updates)
    local rule = state.rules[rule_id]
    if not rule then return false, "Rule not found" end
    for key, value in pairs(updates) do rule[key] = value end
    return true
end
function spam_filter_core.delete_rule(rule_id)
    if state.rules[rule_id] then
        state.rules[rule_id] = nil
        return true
    end
    return false, "Rule not found"
end
function spam_filter_core.get_all_rules(category)
    local rules = {}
    for _, rule in pairs(state.rules) do
        if not category or rule.category == category then
            table.insert(rules, rule)
        end
    end
    return rules
end
function spam_filter_core.enable_rule(rule_id)
    return spam_filter_core.update_rule(rule_id, {enabled = true})
end
function spam_filter_core.disable_rule(rule_id)
    return spam_filter_core.update_rule(rule_id, {enabled = false})
end
-- ============================================================================
-- Default Rules / 默认规则
-- ============================================================================
local default_rules = {
    {id = "kw_spam_01", name = "Promotional Keywords", category = RuleCategory.KEYWORD, pattern = "free|winner|prize|lottery|casino|bet|earn money", score = 2.0},
    {id = "kw_spam_02", name = "Urgency Keywords", category = RuleCategory.KEYWORD, pattern = "act now|immediate|limited time|expires today|urgent", score = 1.5},
    {id = "kw_spam_03", name = "Financial Keywords", category = RuleCategory.KEYWORD, pattern = "credit card|bank account|ssn|social security|invoice|payment", score = 2.5},
    {id = "kw_spam_04", name = "Adult Content", category = RuleCategory.KEYWORD, pattern = "xxx|adult|nude|webcam|meet singles", score = 3.0},
    {id = "hd_spam_01", name = "Multiple From Headers", category = RuleCategory.HEADER, pattern = "^from:.+(,|%s)+from:", score = 3.0, score_field = "from"},
    {id = "hd_spam_02", name = "Missing Date Header", category = RuleCategory.HEADER, pattern = "^date$", score = 1.0, score_field = "date"},
    {id = "sd_spam_01", name = "Numeric Domain", category = RuleCategory.SENDER, pattern = "%d+%.%d+%.%d+%.%d+", score = 2.0, score_field = "domain"},
    {id = "sd_spam_02", name = "Suspicious TLD", category = RuleCategory.SENDER, pattern = "%.xyz$|%.top$|%.work$|%.click$|%.loan$", score = 1.5, score_field = "domain"},
    {id = "ct_spam_01", name = "All Caps Content", category = RuleCategory.CONTENT, pattern = "^[A-Z%s]+$", score = 1.5, score_field = "subject"},
    {id = "ct_spam_02", name = "Excessive Exclamation", category = RuleCategory.CONTENT, pattern = "!{5,}", score = 1.0},
    {id = "lk_spam_01", name = "Shortened URL", category = RuleCategory.LINK, pattern = "bit%.ly|tinyurl|goo%.gl|is%.gd|buff%.ly", score = 2.0},
    {id = "lk_spam_02", name = "IP-based URL", category = RuleCategory.LINK, pattern = "https?://%d+%.%d+%.%d+%.%d+", score = 3.0},
    {id = "at_spam_01", name = "Executable Attachment", category = RuleCategory.ATTACHMENT, pattern = "%.exe$|%.bat$|%.cmd$|%.scr$|%.vbs$", score = 4.0},
    {id = "at_spam_02", name = "Archive Attachment", category = RuleCategory.ATTACHMENT, pattern = "%.zip$|%.rar$|%.7z$", score = 1.5},
    {id = "at_spam_03", name = "Double Extension", category = RuleCategory.ATTACHMENT, pattern = "%.%w+%.%w+$", score = 2.5}
}
function spam_filter_core.load_rules()
    for _, rule in ipairs(default_rules) do
        state.rules[rule.id] = rule
    end
    return true
end
function spam_filter_core.save_rules()
    return true
end
return spam_filter_core
