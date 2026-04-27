--[[
    Auto Forward Manager
    自动转发管理器

    Manage email auto-forwarding rules
    管理邮件自动转发规则

    Author: Microbiosis (明微)
    @version 1.0
]]
local _M = {}
-- Forward actions / 转发动作
_M.Action = { FORWARD = "forward", REDIRECT = "redirect", COPY = "copy" }
-- Internal state / 内部状态
local rules = {}      -- ruleId -> rule
local enabled = false
local config = { max_rules = 50 }
-- Generate unique ID / 生成唯一ID
local function genId()
    return tostring(os.time()) .. "_" .. tostring(math.random(10000, 99999))
end
--[[
    Initialize module
    初始化模块
    @param opts table|nil
]]
function _M.init(opts)
    if opts then for k, v in pairs(opts) do config[k] = v end end
    enabled = true
end
--[[
    Enable auto-forwarding
    启用自动转发
]]
function _M.enable()
    enabled = true
end
--[[
    Disable auto-forwarding
    禁用自动转发
]]
function _M.disable()
    enabled = false
end
--[[
    Check if enabled
    检查是否启用
    @return boolean
]]
function _M.isEnabled()
    return enabled
end
--[[
    Create a forward rule
    创建转发规则
    @param opts table (from, to, action, condition)
    @return string ruleId
]]
function _M.createRule(opts)
    if not opts or not opts.from or not opts.to then
        return nil, "from and to required"
    end

    if #rules >= config.max_rules then
        return nil, "Max rules reached"
    end

    local id = genId()
    rules[id] = {
        id = id,
        from = opts.from,
        to = opts.to,
        action = opts.action or _M.Action.FORWARD,
        condition = opts.condition,  -- optional filter condition / 可选过滤条件
        enabled = true,
        created_at = os.time()
    }

    return id
end
--[[
    Update a rule
    更新规则
    @param ruleId string
    @param updates table
    @return boolean
]]
function _M.updateRule(ruleId, updates)
    local rule = rules[ruleId]
    if not rule then return false, "Rule not found" end

    for key, value in pairs(updates) do
        if rule[key] ~= nil then rule[key] = value end
    end
    rule.updated_at = os.time()

    return true
end
--[[
    Delete a rule
    删除规则
    @param ruleId string
    @return boolean
]]
function _M.deleteRule(ruleId)
    if not rules[ruleId] then return false, "Rule not found" end
    rules[ruleId] = nil
    return true
end
--[[
    Get a rule
    获取规则
    @param ruleId string
    @return table|nil
]]
function _M.getRule(ruleId)
    return rules[ruleId]
end
--[[
    Get all rules
    获取所有规则
    @return table
]]
function _M.getAllRules()
    local result = {}
    for _, rule in pairs(rules) do
        table.insert(result, rule)
    end
    return result
end
--[[
    Enable a rule
    启用规则
    @param ruleId string
]]
function _M.enableRule(ruleId)
    local rule = rules[ruleId]
    if rule then rule.enabled = true end
end
--[[
    Disable a rule
    禁用规则
    @param ruleId string
]]
function _M.disableRule(ruleId)
    local rule = rules[ruleId]
    if rule then rule.enabled = false end
end
--[[
    Process a message
    处理消息
    @param message table Message to process
    @return table forwarding actions to take
]]
function _M.process(message)
    if not enabled then return {} end

    local actions = {}

    for _, rule in pairs(rules) do
        if rule.enabled then
            local matches = false

            -- Check if message matches rule condition / 检查消息是否匹配规则条件
            if rule.from == "*" or rule.from == message.from then
                matches = true
            elseif rule.condition then
                -- Custom condition check / 自定义条件检查
                if type(rule.condition) == "function" then
                    matches = rule.condition(message)
                end
            end

            if matches then
                table.insert(actions, {
                    rule_id = rule.id,
                    action = rule.action,
                    to = rule.to,
                    original_message = message
                })
            end
        end
    end

    return actions
end
--[[
    Get statistics
    获取统计
    @return table
]]
function _M.getStats()
    local enabled_count = 0
    for _, rule in pairs(rules) do
        if rule.enabled then enabled_count = enabled_count + 1 end
    end

    return {
        enabled = enabled,
        total_rules = #rules,
        enabled_rules = enabled_count,
        max_rules = config.max_rules
    }
end
return _M
