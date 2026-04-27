--[[
    Smart Labels Module - Labeling, Recommendations & Persistence
    智能标签模块 - 标记、推荐与持久化
]]
-- ============================================================================
-- Load base modules / 加载基础模块
-- ============================================================================
local base = require("xiyuan.core.smart_labels_types")
local engine = require("xiyuan.core.smart_labels_engine")
local _M = base._M
local state = base.state
local config = base.config
local __logger = base.logger
local _Label = base.Label
local tokenize = base.tokenize
local _deep_copy = base.deep_copy
local evaluate_rule = engine.evaluate_rule
local LabelRule = engine.LabelRule
-- ============================================================================
-- Email Labeling Functions / 邮件标记功能
-- ============================================================================
local function apply_rules_to_email(email)
    if not config.auto_apply_rules then return {} end
    local matched_labels = {}
    local sorted_rules = {}
    for _, rule in pairs(state.rules) do
        table.insert(sorted_rules, rule)
    end
    table.sort(sorted_rules, function(a, b)
        if a.priority ~= b.priority then
            return a.priority > b.priority
        end
        return a.created_at < b.created_at
    end)
    for _, rule in ipairs(sorted_rules) do
        if evaluate_rule(email, rule) then
            if not matched_labels[rule.label_id] then
                matched_labels[rule.label_id] = true
                rule.match_count = rule.match_count + 1
                rule.last_matched = os.time()
                if config.rule_evaluation_order == "first_match" then
                    break
                end
            end
        end
    end
    local result = {}
    for label_id, _ in pairs(matched_labels) do
        table.insert(result, label_id)
    end
    return result
end
-- ============================================================================
-- Recommendation Functions / 推荐功能
-- ============================================================================
local function calculate_label_recommendations(email)
    if not config.enable_recommendations then return {} end
    local recommendations = {}
    local email_text = string.format("%s %s %s",
        email.from or "",
        email.subject or "",
        email.body or email.text or "")
    local email_words = tokenize(email_text)
    for label_id, label in pairs(state.labels) do
        local score = 0
        local label_keywords = label.metadata and label.metadata.keywords or {}
        for _, word in ipairs(email_words) do
            for _, kw in ipairs(label_keywords) do
                if string.find(word, kw, 1, true) or string.find(kw, word, 1, true) then
                    score = score + 1
                end
            end
        end
        local rule = state.rules[label_id]
        if rule and evaluate_rule(email, rule) then
            score = score + 5
        end
        if score > 0 then
            local confidence = math.min(score / 10, 1)
            if confidence >= config.min_confidence then
                table.insert(recommendations, {
                    label_id = label_id,
                    label_name = label.name,
                    confidence = confidence,
                    reasons = {"content_match"}
                })
            end
        end
    end
    table.sort(recommendations, function(a, b)
        return a.confidence > b.confidence
    end)
    return recommendations
end
-- ============================================================================
-- Statistics Functions / 统计功能
-- ============================================================================
local function calculate_label_stats(label_id, _)
    local stats = {
        label_id = label_id,
        total_emails = 0,
        unread_emails = 0,
        today = 0,
        this_week = 0,
        this_month = 0,
        avg_per_day = 0
    }
    for _, label_ids in pairs(state.assignments) do
        local has_label = false
        for _, lid in ipairs(label_ids) do
            if lid == label_id then has_label = true break end
        end
        if has_label then
            stats.total_emails = stats.total_emails + 1
        end
    end
    return stats
end
-- ============================================================================
-- Persistence Functions / 持久化功能
-- ============================================================================
local _platform = require("xiyuan.lib.utils.platform")
local _common = require("xiyuan.lib.utils.common")
local function save_labels()
    local save_ok, save_err = pcall(function()
        local file = io.open(config.labels_path, "w")
        if file then
            file:write("return " .. tostring(state.labels))
            file:close()
        end
    end)
    if not save_ok then
        logger.error("Failed to save labels: " .. tostring(save_err))
    end
end
local function load_labels()
    pcall(function()
        local file = io.open(config.labels_path, "r")
        if file then
            local content = file:read("*all")
            file:close()
            if content and content ~= "" then
                local loaded = common.safe_json_decode(content)
                if loaded then
                    for id, data in pairs(loaded or {}) do
                        state.labels[id] = Label.new(data)
                    end
                end
            end
        end
    end)
end
local function save_rules()
    local save_ok, save_err = pcall(function()
        local file = io.open(config.rules_path, "w")
        if file then
            file:write("return " .. tostring(state.rules))
            file:close()
        end
    end)
    if not save_ok then
        logger.error("Failed to save rules: " .. tostring(save_err))
    end
end
local function load_rules()
    pcall(function()
        local file = io.open(config.rules_path, "r")
        if file then
            local content = file:read("*all")
            file:close()
            if content and content ~= "" then
                local loaded = common.safe_json_decode(content)
                if loaded then
                    for id, data in pairs(loaded or {}) do
                        state.rules[id] = LabelRule.new(data)
                    end
                end
            end
        end
    end)
end
_M.save_labels = save_labels
_M.save_rules = save_rules
_M.load_labels = load_labels
_M.load_rules = load_rules
_M.apply_rules_to_email = apply_rules_to_email
_M.calculate_label_recommendations = calculate_label_recommendations
_M.calculate_label_stats = calculate_label_stats
return {
    _M = _M,
    state = state,
    config = config,
    save_labels = save_labels,
    load_labels = load_labels,
    save_rules = save_rules,
    load_rules = load_rules
}
