--[[
    Smart Labels Module - Rule Class & Engine
    智能标签模块 - 规则类与规则引擎
]]
-- ============================================================================
-- Load base module / 加载基础模块
-- ============================================================================
local base = require("xiyuan.core.smart_labels_types")
local _M = base._M
local state = base.state
local config = base.config
local __logger = base.logger
local ConditionField = base.ConditionField
local ConditionOperator = base.ConditionOperator
local LabelPriority = base.LabelPriority
local _deep_copy = base.deep_copy
local _generate_id = base.generate_id
local _Label = base.Label
-- ============================================================================
-- Label Rule Class / 标签规则类
-- ============================================================================
local LabelRule = {}
LabelRule.__index = LabelRule
function LabelRule.new(data)
    local self = setmetatable({}, LabelRule)
    self.id = data.id or generate_id("rule")
    self.name = data.name or "Unnamed Rule"
    self.description = data.description or ""
    self.label_id = data.label_id
    self.conditions = data.conditions or {}
    self.condition_logic = data.condition_logic or "AND"
    self.priority = data.priority or LabelPriority.NORMAL
    self.enabled = data.enabled ~= false
    self.match_count = 0
    self.last_matched = nil
    self.created_at = data.created_at or os.time()
    self.updated_at = data.updated_at or os.time()
    return self
end
function LabelRule:add_condition_group(conditions)
    table.insert(self.conditions, {
        logic = "OR",
        conditions = conditions or {}
    })
    self.updated_at = os.time()
    return self
end
function LabelRule:add_condition(field, operator, value)
    if #self.conditions == 0 then
        self:add_condition_group({})
    end
    table.insert(self.conditions[#self.conditions].conditions, {
        field = field,
        operator = operator,
        value = value
    })
    self.updated_at = os.time()
    return self
end
function LabelRule:set_logic(logic)
    self.condition_logic = logic
    self.updated_at = os.time()
end
function LabelRule:set_priority(priority)
    self.priority = priority
    self.updated_at = os.time()
end
function LabelRule:enable()
    self.enabled = true
    self.updated_at = os.time()
end
function LabelRule:disable()
    self.enabled = false
    self.updated_at = os.time()
end
function LabelRule:to_table()
    return deep_copy({
        id = self.id,
        name = self.name,
        description = self.description,
        label_id = self.label_id,
        conditions = self.conditions,
        condition_logic = self.condition_logic,
        priority = self.priority,
        enabled = self.enabled,
        match_count = self.match_count,
        last_matched = self.last_matched,
        created_at = self.created_at,
        updated_at = self.updated_at
    })
end
_M.Rule = LabelRule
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
_M.evaluate_rule = evaluate_rule
_M.get_field_value = get_field_value
return {
    _M = _M,
    state = state,
    config = config,
    LabelRule = LabelRule,
    evaluate_rule = evaluate_rule,
    evaluate_condition = evaluate_condition
}
