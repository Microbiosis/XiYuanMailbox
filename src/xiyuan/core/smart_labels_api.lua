--[[
    Smart Labels Module - Public API
    智能标签模块 - 公共API接口
    Provides label management, rule management, statistics,
    recommendations, hierarchy, search, filter, and bulk operations.
]]
-- ============================================================================
-- Load all sub-modules / 加载所有子模块
-- ============================================================================
local base = require("xiyuan.core.smart_labels_types")
local engine = require("xiyuan.core.smart_labels_engine")
local core = require("xiyuan.core.smart_labels_core")
local _M = base._M
local state = base.state
local config = base.config
local __logger = base.logger
local _Label = base.Label
local LabelRule = engine.LabelRule
local StatsPeriod = base.StatsPeriod
local _platform = require("xiyuan.lib.utils.platform")
-- Copy config defaults
config.default_colors = config.default_colors or {"#4285F4", "#34A853", "#FBBC05", "#EA4335", "#673AB7"}
config.max_labels = config.max_labels or 100
config.max_rules = config.max_rules or 50
config.auto_apply_rules = config.auto_apply_rules or true
config.enable_recommendations = config.enable_recommendations or true
config.min_confidence = config.min_confidence or 0.3
config.rule_evaluation_order = config.rule_evaluation_order or "all_matches"
config.labels_path = config.labels_path or "./data/smart_labels.json"
config.rules_path = config.rules_path or "./data/smart_rules.json"
config.storage_path = config.storage_path or "./data"
-- Copy functions from sub-modules
local evaluate_rule = engine.evaluate_rule
local apply_rules_to_email = core.apply_rules_to_email
local calculate_label_recommendations = core.calculate_label_recommendations
local calculate_label_stats = core.calculate_label_stats
local save_labels = core.save_labels
local save_rules = core.save_rules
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
-- ============================================================================
-- Module Initialization / 模块初始化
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
    core.load_labels()
    core.load_rules()
    logger.info("Smart labels module initialized")
    return _M
end
-- ============================================================================
-- Label Management / 标签管理
-- ============================================================================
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
-- ============================================================================
-- Email Label Assignment / 邮件标签分配
-- ============================================================================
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
-- ============================================================================
-- Rule Management / 规则管理
-- ============================================================================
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
-- ============================================================================
-- Statistics / 统计
-- ============================================================================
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
-- ============================================================================
-- Recommendations / 推荐
-- ============================================================================
function _M.get_recommendations(email)
    return calculate_label_recommendations(email)
end
-- ============================================================================
-- Hierarchy Management / 层级管理
-- ============================================================================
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
-- ============================================================================
-- Search and Filter / 搜索和筛选
-- ============================================================================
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
-- ============================================================================
-- Bulk Operations / 批量操作
-- ============================================================================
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
