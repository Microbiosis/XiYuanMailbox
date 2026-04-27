--[[
    Smart Labels Module - Main Entry Point
    智能标签模块 - 主入口文件

    Intelligent Email Tagging System
    智能邮件标记系统

   拆分后的模块结构:
    - smart_labels_types.lua   : 常量、状态、Label类
    - smart_labels_engine.lua  : LabelRule类、规则评估引擎
    - smart_labels_core.lua    : 标记、推荐、持久化
    - smart_labels_api.lua     : 公共API接口

    使用方式保持不变:
    local smart_labels = require("xiyuan.core.smart_labels")
    smart_labels.init()
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local _platform = require("xiyuan.lib.utils.platform")
local _common = require("xiyuan.lib.utils.common")
local _, _ = pcall(require, "xiyuan.core.error_codes")
local logger
if not _ then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end,
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
local LabelPriority = {
    LOW = 1,
    NORMAL = 2,
    HIGH = 3,
    URGENT = 4
}
local MatchType = {
    EXACT = "exact",
    CONTAINS = "contains",
    STARTS_WITH = "starts_with",
    ENDS_WITH = "ends_with",
    REGEX = "regex",
    DOMAIN = "domain"
}
local ConditionOperator = {
    EQUALS = "equals",
    NOT_EQUALS = "not_equals",
    CONTAINS = "contains",
    NOT_CONTAINS = "not_contains",
    STARTS_WITH = "starts_with",
    ENDS_WITH = "ends_with",
    GREATER_THAN = "greater_than",
    LESS_THAN = "less_than",
    REGEX = "regex"
}
local ConditionField = {
    FROM = "from",
    TO = "to",
    CC = "cc",
    SUBJECT = "subject",
    BODY = "body",
    ATTACHMENT = "attachment",
    DATE = "date",
    SIZE = "size",
    HAS_ATTACHMENT = "has_attachment"
}
local LabelSystemType = {
    INBOX = "inbox",
    SENT = "sent",
    DRAFT = "draft",
    TRASH = "trash",
    SPAM = "spam",
    STARRED = "starred",
    ARCHIVE = "archive",
    CUSTOM = "custom"
}
local StatsPeriod = {
    DAY = "day",
    WEEK = "week",
    MONTH = "month",
    YEAR = "year",
    ALL = "all"
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    Priority = LabelPriority,
    MatchType = MatchType,
    ConditionOperator = ConditionOperator,
    ConditionField = ConditionField,
    SystemType = LabelSystemType,
    StatsPeriod = StatsPeriod
}
local config = {
    default_colors = {"#4285F4", "#34A853", "#FBBC05", "#EA4335", "#673AB7"},
    max_labels = 100,
    max_rules = 50,
    auto_apply_rules = true,
    enable_recommendations = true,
    min_confidence = 0.3,
    rule_evaluation_order = "all_matches",
    labels_path = "./data/smart_labels.json",
    rules_path = "./data/smart_rules.json",
    storage_path = "./data"
}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local state = {
    labels = {},
    rules = {},
    assignments = {},
    stats = {
        total_labeled = 0,
        auto_labeled = 0,
        manual_labeled = 0,
        rule_matches = 0,
        recommendations_made = 0
    },
    email_index = {}
}
-- ============================================================================
-- Load sub-modules / 加载子模块
-- ============================================================================
-- Re-export sub-modules for external access
_M.types = require("xiyuan.core.smart_labels_types")
_M.engine = require("xiyuan.core.smart_labels_engine")
_M.core = require("xiyuan.core.smart_labels_core")
-- ============================================================================
-- Re-export from sub-modules / 从子模块导出
-- ============================================================================
_M.Label = _M.types.Label
_M.Rule = _M.engine.LabelRule
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function deep_copy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return setmetatable(copy, getmetatable(obj))
end
local function generate_id(prefix)
    local timestamp = os.time()
    local random = math.random(1000, 9999)
    return string.format("%s_%d_%d", prefix or "label", timestamp, random)
end
local function tokenize(text)
    if not text then return {} end
    local words = {}
    for word in string.gmatch(string.lower(text), "%w+") do
        if #word >= 2 then
            table.insert(words, word)
        end
    end
    return words
end
-- ============================================================================
-- Label Class / 标签类
-- ============================================================================
local _Label = _M.Label
-- ============================================================================
-- Rule Evaluation Functions / 规则评估函数
-- ============================================================================
local function get_field_value(email, field)
    if field == ConditionField.FROM then
        return email.from or ""
    elseif field == ConditionField.TO then
        return email.to or ""
    elseif field == ConditionField.CC then
        return email.cc or ""
    elseif field == ConditionField.SUBJECT then
        return email.subject or ""
    elseif field == ConditionField.BODY then
        return email.body or email.text or ""
    elseif field == ConditionField.ATTACHMENT then
        local atts = email.attachments or {}
        local names = {}
        for _, att in ipairs(atts) do
            if type(att) == "string" then
                table.insert(names, att)
            else
                table.insert(names, att.name or "")
            end
        end
        return table.concat(names, " ")
    elseif field == ConditionField.DATE then
        return email.date or email.timestamp or 0
    elseif field == ConditionField.SIZE then
        return email.size or 0
    elseif field == ConditionField.HAS_ATTACHMENT then
        local atts = email.attachments or {}
        return #atts > 0
    end
    return ""
end
local function evaluate_condition(email, condition)
    local field_value = get_field_value(email, condition.field)
    local cond_value = condition.value
    if condition.field == ConditionField.HAS_ATTACHMENT then
        local has_att = type(field_value) == "boolean" and field_value or (#(email.attachments or {}) > 0)
        if cond_value == true or cond_value == "true" then
            return has_att
        else
            return not has_att
        end
    end
    if condition.field == ConditionField.DATE or condition.field == ConditionField.SIZE then
        local num_value = tonumber(field_value) or 0
        local num_cond = tonumber(cond_value) or 0
        if condition.operator == ConditionOperator.EQUALS then
            return num_value == num_cond
        elseif condition.operator == ConditionOperator.NOT_EQUALS then
            return num_value ~= num_cond
        elseif condition.operator == ConditionOperator.GREATER_THAN then
            return num_value > num_cond
        elseif condition.operator == ConditionOperator.LESS_THAN then
            return num_value < num_cond
        end
    end
    local str_value = tostring(field_value)
    local str_cond = tostring(cond_value)
    if condition.operator == ConditionOperator.EQUALS then
        return str_value == str_cond
    elseif condition.operator == ConditionOperator.NOT_EQUALS then
        return str_value ~= str_cond
    elseif condition.operator == ConditionOperator.CONTAINS then
        return string.find(string.lower(str_value), string.lower(str_cond), 1, true) ~= nil
    elseif condition.operator == ConditionOperator.NOT_CONTAINS then
        return string.find(string.lower(str_value), string.lower(str_cond), 1, true) == nil
    elseif condition.operator == ConditionOperator.STARTS_WITH then
        return string.find(string.lower(str_value), string.lower(str_cond), 1, true) == 1
    elseif condition.operator == ConditionOperator.ENDS_WITH then
        local s = string.lower(str_value)
        local p = string.lower(str_cond)
        return #s >= #p and string.sub(s, -#p) == p
    elseif condition.operator == ConditionOperator.REGEX then
        local match_ok, match_result = pcall(string.match, str_value, cond_value)
        return match_ok and match_result ~= nil
    end
    return false
end
local function evaluate_rule(email, rule)
    if not rule.enabled then return false end
    local group_results = {}
    for _, group in ipairs(rule.conditions) do
        local group_match = false
        for _, condition in ipairs(group.conditions) do
            local cond_result = evaluate_condition(email, condition)
            if group.logic == "OR" and cond_result then
                group_match = true
                break
            elseif group.logic == "AND" and not cond_result then
                group_match = false
                break
            elseif group.logic == "AND" then
                group_match = true
            end
        end
        table.insert(group_results, group_match)
    end
    if rule.condition_logic == "AND" then
        for _, result in ipairs(group_results) do
            if not result then return false end
        end
        return true
    else
        for _, result in ipairs(group_results) do
            if result then return true end
        end
        return false
    end
end
-- ============================================================================
-- Persistence Functions / 持久化功能
-- ============================================================================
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
                        state.rules[id] = _M.Rule.new(data)
                    end
                end
            end
        end
    end)
end
-- ============================================================================
-- Labeling Functions / 标记功能
-- ============================================================================
local LabelRule = _M.Rule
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
-- Public API / 公共接口
-- ============================================================================
function _M.init(user_config)
    if user_config then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end
    pcall(function()
        platform.mkdir(config.storage_path)
    end)
    load_labels()
    load_rules()
    logger.info("Smart labels module initialized")
    return _M
end
function _M.create_label(data)
    if #state.labels >= config.max_labels then
        return nil, "Maximum label count reached"
    end
    local label = Label.new(data)
    state.labels[label.id] = label
    if label.parent_id and state.labels[label.parent_id] then
        state.labels[label.parent_id]:add_child(label.id)
    end
    save_labels()
    return label
end
function _M.get_label(id)
    return state.labels[id]
end
function _M.get_all_labels()
    local labels = {}
    for _, label in pairs(state.labels) do
        table.insert(labels, label)
    end
    table.sort(labels, function(a, b)
        if a.priority ~= b.priority then
            return a.priority > b.priority
        end
        return a.name < b.name
    end)
    return labels
end
function _M.update_label(id, data)
    local label = state.labels[id]
    if not label then return nil end
    if data.name then label.name = data.name end
    if data.description then label.description = data.description end
    if data.color then label:set_color(data.color) end
    if data.icon then label:set_icon(data.icon) end
    if data.priority then label:set_priority(data.priority) end
    if data.is_hidden ~= nil then label.is_hidden = data.is_hidden end
    if data.metadata then label.metadata = data.metadata end
    label.updated_at = os.time()
    save_labels()
    return label
end
function _M.delete_label(id)
    local label = state.labels[id]
    if not label then return false end
    if label.parent_id and state.labels[label.parent_id] then
        state.labels[label.parent_id]:remove_child(id)
    end
    for child_id, _ in pairs(label.children) do
        _M.delete_label(child_id)
    end
    for email_id, label_ids in pairs(state.assignments) do
        local new_ids = {}
        for _, lid in ipairs(label_ids) do
            if lid ~= id then table.insert(new_ids, lid) end
        end
        state.assignments[email_id] = new_ids
    end
    state.labels[id] = nil
    save_labels()
    return true
end
function _M.apply_labels(email_id, label_ids)
    state.assignments[email_id] = label_ids or {}
    for _, label in pairs(state.labels) do
        label.email_count = 0
    end
    for _, ids in pairs(state.assignments) do
        for _, lid in ipairs(ids) do
            if state.labels[lid] then
                state.labels[lid].email_count = state.labels[lid].email_count + 1
            end
        end
    end
    state.stats.manual_labeled = state.stats.manual_labeled + 1
    state.stats.total_labeled = state.stats.total_labeled + 1
    return true
end
function _M.get_email_labels(email_id)
    local label_ids = state.assignments[email_id] or {}
    local labels = {}
    for _, lid in ipairs(label_ids) do
        local label = state.labels[lid]
        if label then
            table.insert(labels, label)
        end
    end
    return labels
end
function _M.auto_label(email)
    local email_id = email.id or email.uid or tostring(email)
    local matched_label_ids = apply_rules_to_email(email)
    if #matched_label_ids > 0 then
        local existing = state.assignments[email_id] or {}
        for _, lid in ipairs(matched_label_ids) do
            local found = false
            for _, eid in ipairs(existing) do
                if eid == lid then found = true break end
            end
            if not found then
                table.insert(existing, lid)
            end
        end
        state.assignments[email_id] = existing
        state.stats.auto_labeled = state.stats.auto_labeled + 1
        state.stats.rule_matches = state.stats.rule_matches + 1
        return existing
    end
    return state.assignments[email_id] or {}
end
function _M.remove_label(email_id, label_id)
    local label_ids = state.assignments[email_id] or {}
    local new_ids = {}
    for _, lid in ipairs(label_ids) do
        if lid ~= label_id then
            table.insert(new_ids, lid)
        end
    end
    state.assignments[email_id] = new_ids
    return true
end
function _M.get_unlabeled_emails()
    local result = {}
    for email_id, label_ids in pairs(state.assignments) do
        if #label_ids == 0 then
            table.insert(result, email_id)
        end
    end
    return result
end
-- Rule Management / 规则管理
function _M.create_rule(data)
    if #state.rules >= config.max_rules then
        return nil, "Maximum rule count reached"
    end
    local rule = LabelRule.new(data)
    state.rules[rule.id] = rule
    save_rules()
    return rule
end
function _M.get_rule(id)
    return state.rules[id]
end
function _M.get_all_rules()
    local rules = {}
    for _, rule in pairs(state.rules) do
        table.insert(rules, rule)
    end
    table.sort(rules, function(a, b)
        if a.priority ~= b.priority then
            return a.priority > b.priority
        end
        return a.created_at < b.created_at
    end)
    return rules
end
function _M.update_rule(id, data)
    local rule = state.rules[id]
    if not rule then return nil end
    if data.name then rule.name = data.name end
    if data.description then rule.description = data.description end
    if data.label_id then rule.label_id = data.label_id end
    if data.conditions then rule.conditions = data.conditions end
    if data.condition_logic then rule.condition_logic = data.condition_logic end
    if data.priority then rule.priority = data.priority end
    if data.enabled ~= nil then
        if data.enabled then rule:enable() else rule:disable() end
    end
    rule.updated_at = os.time()
    save_rules()
    return rule
end
function _M.delete_rule(id)
    if state.rules[id] then
        state.rules[id] = nil
        save_rules()
        return true
    end
    return false
end
function _M.test_rule(rule_id, email)
    local rule = state.rules[rule_id]
    if not rule then return false end
    return evaluate_rule(email, rule)
end
function _M.get_rules_for_label(label_id)
    local rules = {}
    for _, rule in pairs(state.rules) do
        if rule.label_id == label_id then
            table.insert(rules, rule)
        end
    end
    return rules
end
-- Statistics / 统计
function _M.get_stats()
    return deep_copy(state.stats)
end
function _M.get_label_stats(label_id, period)
    return calculate_label_stats(label_id, period or StatsPeriod.ALL)
end
function _M.get_labels_with_stats()
    local labels = _M.get_all_labels()
    for _, label in ipairs(labels) do
        label.stats = calculate_label_stats(label.id, StatsPeriod.MONTH)
    end
    return labels
end
-- Recommendations / 推荐
function _M.get_recommendations(email)
    return calculate_label_recommendations(email)
end
-- Hierarchy Management / 层级管理
function _M.get_hierarchy()
    local roots = {}
    for _, label in pairs(state.labels) do
        if not label.parent_id then
            table.insert(roots, label)
        end
    end
    table.sort(roots, function(a, b)
        return a.name < b.name
    end)
    local function build_tree(label)
        local node = label:to_table()
        node.children = {}
        for child_id, _ in pairs(label.children) do
            local child = state.labels[child_id]
            if child then
                table.insert(node.children, build_tree(child))
            end
        end
        return node
    end
    local tree = {}
    for _, root in ipairs(roots) do
        table.insert(tree, build_tree(root))
    end
    return tree
end
function _M.move_label(label_id, new_parent_id)
    local label = state.labels[label_id]
    if not label then return false end
    if new_parent_id then
        local current = state.labels[new_parent_id]
        while current do
            if current.id == label_id then
                return false, "Circular reference detected"
            end
            current = current.parent_id and state.labels[current.parent_id]
        end
    end
    if label.parent_id and state.labels[label.parent_id] then
        state.labels[label.parent_id]:remove_child(label_id)
    end
    label.parent_id = new_parent_id
    if new_parent_id and state.labels[new_parent_id] then
        state.labels[new_parent_id]:add_child(label_id)
    end
    save_labels()
    return true
end
-- Search and Filter / 搜索和筛选
function _M.search_labels(query)
    local results = {}
    local query_lower = string.lower(query)
    for _, label in pairs(state.labels) do
        if string.find(string.lower(label.name), query_lower, 1, true) then
            table.insert(results, label)
        end
    end
    return results
end
local function label_matches_criteria(label, criteria)
    if criteria.system_type and label.system_type ~= criteria.system_type then
        return false
    end
    if criteria.priority and label.priority ~= criteria.priority then
        return false
    end
    if criteria.min_email_count and label.email_count < criteria.min_email_count then
        return false
    end
    if criteria.has_children and not next(label.children) then
        return false
    end
    if criteria.hidden ~= nil and label.is_hidden == criteria.hidden then
        return false
    end
    return true
end
function _M.filter_labels(criteria)
    local results = {}
    for _, label in pairs(state.labels) do
        if label_matches_criteria(label, criteria) then
            table.insert(results, label)
        end
    end
    return results
end
-- Bulk Operations / 批量操作
function _M.bulk_apply_label(email_ids, label_id)
    local count = 0
    for _, email_id in ipairs(email_ids) do
        local labels = state.assignments[email_id] or {}
        local found = false
        for _, lid in ipairs(labels) do
            if lid == label_id then found = true break end
        end
        if not found then
            table.insert(labels, label_id)
            state.assignments[email_id] = labels
            count = count + 1
        end
    end
    return count
end
function _M.bulk_remove_label(email_ids, label_id)
    local count = 0
    for _, email_id in ipairs(email_ids) do
        local labels = state.assignments[email_id] or {}
        local new_labels = {}
        for _, lid in ipairs(labels) do
            if lid ~= label_id then
                table.insert(new_labels, lid)
            else
                count = count + 1
            end
        end
        state.assignments[email_id] = new_labels
    end
    return count
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
