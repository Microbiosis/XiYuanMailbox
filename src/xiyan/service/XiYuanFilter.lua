--[[
XiYuanFilter - XiYuan Mailbox 邮件过滤器

汐源邮箱 - 潮汐之源，连接无限

提供邮件过滤、规则匹配、自动化处理等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanFilter = {}
XiYuanFilter.__index = XiYuanFilter

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 条件操作符
local OPERATOR = {
    -- 字符串
    EQUALS = "equals",
    NOT_EQUALS = "not_equals",
    CONTAINS = "contains",
    NOT_CONTAINS = "not_contains",
    STARTS_WITH = "starts_with",
    ENDS_WITH = "ends_with",
    MATCHES_REGEX = "matches_regex",
    -- 数字
    GREATER_THAN = "greater_than",
    LESS_THAN = "less_than",
    GREATER_EQUAL = "greater_equal",
    LESS_EQUAL = "less_equal",
    BETWEEN = "between",
    -- 日期
    WITHIN_DAYS = "within_days",
    BEFORE_DATE = "before_date",
    AFTER_DATE = "after_date",
    -- 集合
    IN_LIST = "in_list",
    NOT_IN_LIST = "not_in_list",
    HAS_ATTACHMENT = "has_attachment",
    NO_ATTACHMENT = "no_attachment",
    -- 标志
    IS_READ = "is_read",
    IS_UNREAD = "is_unread",
    IS_STARRED = "is_starred",
    IS_FLAGGED = "is_flagged",
}

--- 条件字段
local FIELD = {
    FROM = "from",
    TO = "to",
    CC = "cc",
    SUBJECT = "subject",
    BODY = "body",
    HEADER = "header",
    DATE = "date",
    SIZE = "size",
    FLAGS = "flags",
    ATTACHMENT = "attachment",
    PRIORITY = "priority",
}

--- 动作类型
local ACTION = {
    MOVE = "move",
    COPY = "copy",
    MARK_READ = "mark_read",
    MARK_FLAGGED = "mark_flagged",
    MARK_ANSWERED = "mark_answered",
    DELETE = "delete",
    FORWARD = "forward",
    REPLY = "reply",
    BOUNCE = "bounce",
    STOP = "stop",
    LABEL = "label",
}

--- 规则类型
local RULE_TYPE = {
    INBOX = "inbox",           -- 收件箱规则
    SENT = "sent",            -- 已发送规则
    DRAFT = "draft",          -- 草稿规则
    SPAM = "spam",            -- 垃圾邮件规则
    CUSTOM = "custom",         -- 自定义规则
}

--- 匹配模式
local MATCH_MODE = {
    ALL = "all",             -- 所有条件匹配 (AND)
    ANY = "any",             -- 任一条件匹配 (OR)
}

--- 优先级
local PRIORITY = {
    LOW = 1,
    NORMAL = 5,
    HIGH = 10,
}

--- 默认配置
local DEFAULTS = {
    enabled = true,
    default_action = ACTION.MARK_READ,
    stop_on_match = true,
    max_rules = 100,
    max_conditions = 10,
    match_mode = MATCH_MODE.ALL,
}

------------------------------------------------------------------------------
-- 过滤器对象
------------------------------------------------------------------------------

---@class FilterRule
---@field id string 规则 ID
---@field name string 规则名称
---@field type string 规则类型
---@field enabled boolean 是否启用
---@field priority number 优先级
---@field conditions table 条件列表
---@field match_mode string 匹配模式
---@field actions table 动作列表
---@field created_at number 创建时间
---@field updated_at number 更新时间

---@class FilterCondition
---@field field string 字段
---@field operator string 操作符
---@field value any 比较值
---@field header string 头部名称 (仅 HEADER 字段)

---@class FilterAction
---@field type string 动作类型
---@field params table 动作参数

------------------------------------------------------------------------------
-- XiYuanFilter 实现
------------------------------------------------------------------------------

--- 创建过滤器管理器 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanFilter 过滤器管理器 @en Create new instance
--- 初始化过滤器 @en Initialize filter
function XiYuanFilter.new(options)
    local self = setmetatable({}, XiYuanFilter)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 规则存储
    self._rules = {}
    self._rules_by_type = {}

    -- 统计
    self._stats = {
        processed = 0,
        matched = 0,
        actions = {},
    }

    -- 事件处理器
    self._handlers = {}

    return self
end

------------------------------------------------------------------------------
-- 规则管理
------------------------------------------------------------------------------

--- 创建规则
-- @function create_rule
-- @tparam table rule 规则定义
-- @treturn string 规则 ID
--- 创建规则 @en Create rule
--- 创建规则 @en Create filter rule
-- @tparam table rule 规则数据 @en Rule data
-- @treturn string 规则 ID @en Rule ID
function XiYuanFilter:create_rule(rule)
    local id = "rule_" .. os.time() .. "_" .. math.random(1000, 9999)

    local new_rule = {
        id = id,
        name = rule.name or "Unnamed Rule",
        type = rule.type or RULE_TYPE.INBOX,
        enabled = rule.enabled ~= false,
        priority = rule.priority or PRIORITY.NORMAL,
        conditions = rule.conditions or {},
        match_mode = rule.match_mode or self._options.match_mode,
        actions = rule.actions or {},
        created_at = os.time(),
        updated_at = os.time(),
    }

    self._rules[id] = new_rule

    if not self._rules_by_type[new_rule.type] then
        self._rules_by_type[new_rule.type] = {}
    end
    table.insert(self._rules_by_type[new_rule.type], id)

    return id
end

--- 获取规则
-- @function get_rule
-- @tparam string rule_id 规则 ID
-- @treturn table|nil 规则定义
--- 获取规则 @en Get rule
--- 获取规则 @en Get rule by ID
-- @tparam string rule_id 规则 ID @en Rule ID
-- @treturn table|nil 规则 @en Rule
function XiYuanFilter:get_rule(rule_id)
    return self._rules[rule_id]
end

--- 更新规则
-- @function update_rule
-- @tparam string rule_id 规则 ID
-- @tparam table updates 更新内容
-- @treturn boolean 是否成功
--- 更新规则 @en Update rule
--- 更新规则 @en Update rule
-- @tparam string rule_id 规则 ID @en Rule ID
-- @tparam table updates 更新内容 @en Update data
-- @treturn boolean 是否成功 @en Success
function XiYuanFilter:update_rule(rule_id, updates)
    local rule = self._rules[rule_id]
    if not rule then
        return false
    end

    for k, v in pairs(updates) do
        if k ~= "id" and k ~= "created_at" then
            rule[k] = v
        end
    end

    rule.updated_at = os.time()
    return true
end

--- 删除规则
-- @function delete_rule
-- @tparam string rule_id 规则 ID
-- @treturn boolean 是否成功
--- 删除规则 @en Delete rule
--- 删除规则 @en Delete rule
-- @tparam string rule_id 规则 ID @en Rule ID
-- @treturn boolean 是否成功 @en Success
function XiYuanFilter:delete_rule(rule_id)
    local rule = self._rules[rule_id]
    if not rule then
        return false
    end

    -- 从类型索引中移除
    if self._rules_by_type[rule.type] then
        local ids = self._rules_by_type[rule.type]
        for i = #ids, 1, -1 do
            if ids[i] == rule_id then
                table.remove(ids, i)
            end
        end
    end

    self._rules[rule_id] = nil
    return true
end

--- 启用规则
-- @function enable_rule
-- @tparam string rule_id 规则 ID
-- @treturn boolean 是否成功
--- 启用规则 @en Enable rule
--- 启用规则 @en Enable rule
-- @tparam string rule_id 规则 ID @en Rule ID
-- @treturn boolean 是否成功 @en Success
function XiYuanFilter:enable_rule(rule_id)
    return self:update_rule(rule_id, {enabled = true})
end

--- 禁用规则
-- @function disable_rule
-- @tparam string rule_id 规则 ID
-- @treturn boolean 是否成功
--- 禁用规则 @en Disable rule
--- 禁用规则 @en Disable rule
-- @tparam string rule_id 规则 ID @en Rule ID
-- @treturn boolean 是否成功 @en Success
function XiYuanFilter:disable_rule(rule_id)
    return self:update_rule(rule_id, {enabled = false})
end

--- 列出规则
-- @function list_rules
-- @tparam[opt] table filter 过滤条件
-- @treturn table 规则列表
--- 列出规则 @en List rules
--- 列出规则 @en List rules
-- @tparam[opt] table filter 过滤器 @en Filter
-- @treturn table 规则列表 @en Rule list
function XiYuanFilter:list_rules(filter)
    filter = filter or {}
    local rules = {}

    for _, rule in pairs(self._rules) do
        if self:_rule_matches_filter(rule, filter) then
            table.insert(rules, rule)
        end
    end

    -- 按优先级排序
    table.sort(rules, function(a, b)
        if a.priority ~= b.priority then
            return a.priority > b.priority
        end
        return a.created_at < b.created_at
    end)

    return rules
end

--- 获取类型的规则
-- @function get_rules_by_type
-- @tparam string rule_type 规则类型
-- @treturn table 规则列表
--- 按类型获取规则 @en Get rules by type
--- 按类型获取规则 @en Get rules by type
-- @tparam string rule_type 规则类型 @en Rule type
-- @treturn table 规则列表 @en Rule list
function XiYuanFilter:get_rules_by_type(rule_type)
    local ids = self._rules_by_type[rule_type] or {}
    local rules = {}

    for _, id in ipairs(ids) do
        local rule = self._rules[id]
        if rule and rule.enabled then
            table.insert(rules, rule)
        end
    end

    return rules
end

--- 复制规则
-- @function duplicate_rule
-- @tparam string rule_id 规则 ID
-- @tparam[opt] string new_name 新名称
-- @treturn string|nil 新规则 ID
--- 复制规则 @en Duplicate rule
--- 复制规则 @en Duplicate rule
-- @tparam string rule_id 原规则 ID @en Original rule ID
-- @tparam string new_name 新名称 @en New name
-- @treturn string 新规则 ID @en New rule ID
function XiYuanFilter:duplicate_rule(rule_id, new_name)
    local rule = self._rules[rule_id]
    if not rule then
        return nil
    end

    local new_rule = {}
    for k, v in pairs(rule) do
        if k ~= "id" and k ~= "created_at" and k ~= "updated_at" then
            if type(v) == "table" then
                new_rule[k] = self:_deep_copy(v)
            else
                new_rule[k] = v
            end
        end
    end

    new_rule.name = new_name or (rule.name .. " (Copy)")
    new_rule.enabled = false  -- 复制后默认禁用

    return self:create_rule(new_rule)
end

--- 导入规则
-- @function import_rule
-- @tparam table rule 规则定义
-- @treturn string 规则 ID
--- 导入规则 @en Import rule
--- 导入规则 @en Import rule
-- @tparam table rule 规则数据 @en Rule data
-- @treturn string 规则 ID @en Rule ID
function XiYuanFilter:import_rule(rule)
    -- 移除 ID 和时间戳
    local new_rule = {}
    for k, v in pairs(rule) do
        if k ~= "id" and k ~= "created_at" and k ~= "updated_at" then
            if type(v) == "table" then
                new_rule[k] = self:_deep_copy(v)
            else
                new_rule[k] = v
            end
        end
    end

    return self:create_rule(new_rule)
end

--- 导出规则
-- @function export_rule
-- @tparam string rule_id 规则 ID
-- @treturn table|nil 导出的规则
--- 导出规则 @en Export rule
--- 导出规则 @en Export rule
-- @tparam string rule_id 规则 ID @en Rule ID
-- @treturn table 规则数据 @en Rule data
function XiYuanFilter:export_rule(rule_id)
    local rule = self._rules[rule_id]
    if not rule then
        return nil
    end

    return self:_deep_copy(rule)
end

--- 导出所有规则
-- @function export_all_rules
-- @tparam[opt] string rule_type 规则类型
-- @treturn table 导出的规则列表
--- 导出所有规则 @en Export all rules
--- 导出所有规则 @en Export all rules
-- @tparam[opt] string rule_type 规则类型 @en Rule type
-- @treturn table 规则列表 @en Rule list
function XiYuanFilter:export_all_rules(rule_type)
    local rules = self:list_rules(rule_type and {type = rule_type} or nil)
    local exported = {}

    for _, rule in ipairs(rules) do
        table.insert(exported, self:export_rule(rule.id))
    end

    return exported
end

------------------------------------------------------------------------------
-- 过滤处理
------------------------------------------------------------------------------

--- 处理邮件
-- @function process
-- @tparam table message 邮件对象
-- @tparam[opt] string folder 当前文件夹 @en Process
-- @tparam[opt] function callback 回调函数
-- @treturn table 处理结果
--- 处理消息 @en Process message
--- 处理邮件 @en Process message
-- @tparam table message 邮件对象 @en Message
-- @tparam string folder 文件夹 @en Folder
-- @tparam[opt] function callback 回调 @en Callback
function XiYuanFilter:process(message, folder, callback)
    local result = {
        matched = false,
        rules = {},
        actions = {},
    }

    self._stats.processed = self._stats.processed + 1

    -- 获取适用的规则
    local rule_type = folder and self:_folder_to_rule_type(folder) or RULE_TYPE.INBOX
    local rules = self:get_rules_by_type(rule_type)

    -- 按优先级排序
    table.sort(rules, function(a, b)
        return a.priority > b.priority
    end)

    -- 匹配规则
    for _, rule in ipairs(rules) do
        if not rule.enabled then
            goto continue
        end

        if self:_match_rule(rule, message) then
            result.matched = true
            result.rules[rule.id] = rule.name
            result.actions[rule.id] = rule.actions

            self._stats.matched = self._stats.matched + 1

            -- 执行动作
            for _, action in ipairs(rule.actions) do
                self:_execute_action(action, message)
                self:_update_action_stats(action.type)
            end

            -- 停止处理
            if rule.stop_on_match or self._options.stop_on_match then
                break
            end
        end

        ::continue::
    end

    if callback then
        callback(result)
    end

    return result
end

--- 匹配规则
-- @function _match_rule
-- @local
-- @tparam table rule 规则
-- @tparam table message 邮件
-- @treturn boolean 是否匹配
--- 匹配规则 @en Match rule
--- 匹配规则 @en Match rule against message
-- @tparam table rule 规则 @en Rule
-- @tparam table message 邮件 @en Message
-- @treturn boolean 是否匹配 @en Matches
function XiYuanFilter:_match_rule(rule, message)
    if #rule.conditions == 0 then
        return false
    end

    local results = {}
    for i, condition in ipairs(rule.conditions) do
        local matched = self:_match_condition(condition, message)
        results[i] = matched
    end

    if rule.match_mode == MATCH_MODE.ALL then
        -- 所有条件必须匹配
        for _, matched in ipairs(results) do
            if not matched then
                return false
            end
        end
        return true
    else
        -- 任一条件匹配
        for _, matched in ipairs(results) do
            if matched then
                return true
            end
        end
        return false
    end
end

--- 匹配条件
-- @function _match_condition
-- @local
-- @tparam table condition 条件
-- @tparam table message 邮件
-- @treturn boolean 是否匹配
--- 匹配条件 @en Match condition
--- 匹配条件 @en Match condition against message
-- @tparam table condition 条件 @en Condition
-- @tparam table message 邮件 @en Message
-- @treturn boolean 是否匹配 @en Matches
function XiYuanFilter:_match_condition(condition, message)
    local value = self:_get_field_value(condition.field, message, condition.header)
    if value == nil then
        return false
    end

    local compare = condition.value

    return self:_compare(value, condition.operator, compare)
end

--- 获取字段值
-- @function _get_field_value
-- @local
-- @tparam string field 字段名
-- @tparam table message 邮件
-- @tparam[opt] string header_name 头部名称
-- @treturn any 字段值
--- 获取字段值 @en Get field value
--- 获取字段值 @en Get field value from message
-- @tparam string field 字段名 @en Field name
-- @tparam table message 邮件 @en Message
-- @tparam[opt] string header_name 头部名称 @en Header name
-- @treturn string 字段值 @en Field value
function XiYuanFilter:_get_field_value(field, message, header_name)
    if field == FIELD.FROM then
        return message.from or message.headers and message.headers.From
    elseif field == FIELD.TO then
        return message.to or message.headers and message.headers.To
    elseif field == FIELD.CC then
        return message.cc or message.headers and message.headers.Cc
    elseif field == FIELD.SUBJECT then
        return message.subject or message.headers and message.headers.Subject
    elseif field == FIELD.BODY then
        return message.body or ""
    elseif field == FIELD.HEADER then
        if message.headers and header_name then
            return message.headers[header_name]
        end
        return nil
    elseif field == FIELD.DATE then
        return message.date or message.headers and message.headers.Date
    elseif field == FIELD.SIZE then
        return message.size or 0
    elseif field == FIELD.FLAGS then
        return message.flags or ""
    elseif field == FIELD.ATTACHMENT then
        return message.attachments and #message.attachments > 0
    elseif field == FIELD.PRIORITY then
        return message.priority or "normal"
    end

    return nil
end

--- 比较值
-- @function _compare
-- @local
-- @tparam any value 当前值
-- @tparam string operator 操作符
-- @tparam any compare 比较值
-- @treturn boolean 是否匹配
--- 邮箱模糊匹配：支持 "Name <addr>" 和域名包含
local function _email_match(a, b)
    if a == b then return true end
    if a:find("<" .. b .. ">", 1, true) then return true end
    if a:find(b .. "@", 1, true) or a:find("@" .. b, 1, true) then return true end
    return false
end

--- 邮箱 in_list 匹配
local function _email_in_list(value, list)
    for _, item in ipairs(list) do
        local item_v = type(item) == "string" and item:lower() or item
        if type(value) == "string" and type(item_v) == "string" then
            if _email_match(value, item_v) then return true end
        elseif value == item_v then
            return true
        end
    end
    return false
end

--- 操作符分发表
local COMPARE_DISPATCH = {
    [OPERATOR.CONTAINS]      = function(v, c) return type(v) == "string" and v:find(c, 1, true) ~= nil end,
    [OPERATOR.NOT_CONTAINS]  = function(v, c) return type(v) ~= "string" or v:find(c, 1, true) == nil end,
    [OPERATOR.STARTS_WITH]   = function(v, c) return type(v) == "string" and v:sub(1, #c) == c end,
    [OPERATOR.ENDS_WITH]     = function(v, c) return type(v) == "string" and v:sub(-#c) == c end,
    [OPERATOR.MATCHES_REGEX] = function(v, c) local ok, r = pcall(string.match, v, c); return ok and r ~= nil end,
    [OPERATOR.GREATER_THAN]  = function(v, c) return tonumber(v) ~= nil and tonumber(c) ~= nil and tonumber(v) > tonumber(c) end,
    [OPERATOR.LESS_THAN]     = function(v, c) return tonumber(v) ~= nil and tonumber(c) ~= nil and tonumber(v) < tonumber(c) end,
    [OPERATOR.GREATER_EQUAL] = function(v, c) return tonumber(v) ~= nil and tonumber(c) ~= nil and tonumber(v) >= tonumber(c) end,
    [OPERATOR.LESS_EQUAL]    = function(v, c) return tonumber(v) ~= nil and tonumber(c) ~= nil and tonumber(v) <= tonumber(c) end,
    [OPERATOR.BETWEEN]       = function(v, c)
        if type(c) == "table" and #c >= 2 then
            local n = tonumber(v)
            if not n then return false end
            return n >= tonumber(c[1]) and n <= tonumber(c[2])
        end
        return false
    end,
}

--- 通用值比较（静态，可被 SmartFolder 等外部模块复用）
-- @tparam any value 被比较值
-- @tparam string operator_str 操作符字符串（OPERATOR 表中的值）
-- @tparam any compare 比较目标值
-- @treturn boolean
function XiYuanFilter.compare_values(value, operator_str, compare)
    if type(value) == "string" then value = value:lower() end
    if type(compare) == "string" then compare = compare:lower() end

    -- 分发表命中
    local fn = COMPARE_DISPATCH[operator_str]
    if fn then return fn(value, compare) end

    -- equals / not_equals（含邮箱模糊匹配）
    if operator_str == OPERATOR.EQUALS then
        if type(value) == "string" and type(compare) == "string" then
            return _email_match(value, compare)
        end
        return value == compare
    elseif operator_str == OPERATOR.NOT_EQUALS then
        if type(value) == "string" and type(compare) == "string" then
            return not _email_match(value, compare)
        end
        return value ~= compare
    elseif operator_str == OPERATOR.IN_LIST then
        return type(compare) == "table" and _email_in_list(value, compare) or false
    elseif operator_str == OPERATOR.NOT_IN_LIST then
        return not XiYuanFilter.compare_values(value, OPERATOR.IN_LIST, compare)
    end

    return false
end

--- 比较值（内部委托到 compare_values）@en Compare values
function XiYuanFilter:_compare(value, operator, compare)
    return XiYuanFilter.compare_values(value, operator, compare)
end

--- 执行动作
-- @function _execute_action
-- @local
-- @tparam table action 动作
-- @tparam table message 邮件
--- 执行动作 @en Execute action
--- 执行动作 @en Execute action on message
-- @tparam table action 动作 @en Action
-- @tparam table message 邮件 @en Message
function XiYuanFilter:_execute_action(action, message)
    if action.type == ACTION.MOVE then
        -- 移动到文件夹
        self:_emit("action_move", message, action.params)
    elseif action.type == ACTION.COPY then
        -- 复制到文件夹
        self:_emit("action_copy", message, action.params)
    elseif action.type == ACTION.MARK_READ then
        message.flags = (message.flags or "") .. "\\Seen"
    elseif action.type == ACTION.MARK_FLAGGED then
        message.flags = (message.flags or "") .. "\\Flagged"
    elseif action.type == ACTION.MARK_ANSWERED then
        message.flags = (message.flags or "") .. "\\Answered"
    elseif action.type == ACTION.DELETE then
        message.flags = (message.flags or "") .. "\\Deleted"
    elseif action.type == ACTION.FORWARD then
        self:_emit("action_forward", message, action.params)
    elseif action.type == ACTION.REPLY then
        self:_emit("action_reply", message, action.params)
    elseif action.type == ACTION.STOP then
        self:_emit("action_stop", message)
    elseif action.type == ACTION.LABEL then
        message.labels = message.labels or {}
        table.insert(message.labels, action.params.label)
    end
end

--- 更新动作统计
-- @function _update_action_stats
-- @local
-- @tparam string action_type 动作类型
--- 更新动作统计 @en Update action stats
--- 更新动作统计 @en Update action statistics
-- @tparam string action_type 动作类型 @en Action type
function XiYuanFilter:_update_action_stats(action_type)
    self._stats.actions[action_type] = (self._stats.actions[action_type] or 0) + 1
end

------------------------------------------------------------------------------
-- 规则构建器
------------------------------------------------------------------------------

--- 创建条件
-- @function condition
-- @tparam string field 字段
-- @tparam string operator 操作符
-- @tparam any value 比较值
-- @tparam[opt] string header 头部名称
-- @treturn table 条件
function XiYuanFilter.condition(field, operator, value, header)
    return {
        field = field,
        operator = operator,
        value = value,
        header = header,
    }
end

--- 创建动作
-- @function action
-- @tparam string action_type 动作类型
-- @tparam table params 动作参数
-- @treturn table 动作
function XiYuanFilter.action(action_type, params)
    return {
        type = action_type,
        params = params or {},
    }
end

--- 创建移动动作
-- @function action_move
-- @tparam string folder 目标文件夹
-- @treturn table 动作
function XiYuanFilter.action_move(folder)
    return XiYuanFilter.action(ACTION.MOVE, {folder = folder})
end

--- 创建标记已读动作
-- @function action_mark_read
-- @treturn table 动作
function XiYuanFilter.action_mark_read()
    return XiYuanFilter.action(ACTION.MARK_READ)
end

--- 创建标记星标动作
-- @function action_mark_flagged
-- @treturn table 动作
function XiYuanFilter.action_mark_flagged()
    return XiYuanFilter.action(ACTION.MARK_FLAGGED)
end

--- 创建删除动作
-- @function action_delete
-- @treturn table 动作
function XiYuanFilter.action_delete()
    return XiYuanFilter.action(ACTION.DELETE)
end

--- 创建转发动作
-- @function action_forward
-- @tparam string address 转发地址
-- @tparam[opt] boolean keep_copy 是否保留副本
-- @treturn table 动作
function XiYuanFilter.action_forward(address, keep_copy)
    return XiYuanFilter.action(ACTION.FORWARD, {
        address = address,
        keep_copy = keep_copy ~= false,
    })
end

--- 创建停止动作
-- @function action_stop
-- @treturn table 动作
function XiYuanFilter.action_stop()
    return XiYuanFilter.action(ACTION.STOP)
end

--- 创建标签动作
-- @function action_label
-- @tparam string label 标签
-- @treturn table 动作
function XiYuanFilter.action_label(label)
    return XiYuanFilter.action(ACTION.LABEL, {label = label})
end

------------------------------------------------------------------------------
-- 事件处理
------------------------------------------------------------------------------

--- 注册事件处理器 @en Register listener
-- @function on @en Register listener
-- @tparam string event 事件名 @en Register listener
-- @tparam function handler 处理函数 @en Register listener
--- 监听事件 @en Register event handler
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler
function XiYuanFilter:on(event, handler)
    if not self._handlers[event] then
        self._handlers[event] = {}
    end
    table.insert(self._handlers[event], handler)
end

--- 触发事件
-- @function _emit
-- @local
-- @tparam string event 事件名
-- @param ... 参数
--- 触发事件 @en Emit event
-- @tparam string event 事件名 @en Event name
-- @param ... 参数 @en Arguments
function XiYuanFilter:_emit(event, ...)
    if self._handlers[event] then
        for _, handler in ipairs(self._handlers[event]) do
            pcall(handler, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 统计信息
------------------------------------------------------------------------------

--- 获取统计
-- @function get_stats
-- @treturn table 统计信息
--- 获取统计 @en Get statistics
-- @treturn table 统计数据 @en Statistics
function XiYuanFilter:get_stats()
    return self:_deep_copy(self._stats)
end

--- 重置统计
-- @function reset_stats
--- 重置统计 @en Reset statistics
function XiYuanFilter:reset_stats()
    self._stats = {
        processed = 0,
        matched = 0,
        actions = {},
    }
end

--- 获取匹配率
-- @function get_match_rate
-- @treturn number 匹配率 (0-1)
--- 获取匹配率 @en Get match rate
-- @treturn number 匹配率 @en Match rate
function XiYuanFilter:get_match_rate()
    if self._stats.processed == 0 then
        return 0
    end
    return self._stats.matched / self._stats.processed
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 文件夹转规则类型
--- 文件夹转规则类型 @en Convert folder to rule type
-- @tparam string folder 文件夹 @en Folder
-- @treturn string 规则类型 @en Rule type
function XiYuanFilter:_folder_to_rule_type(folder)
    folder = folder:upper()

    if folder == "INBOX" then
        return RULE_TYPE.INBOX
    elseif folder == "SENT" or folder == "SENT MAIL" then
        return RULE_TYPE.SENT
    elseif folder == "DRAFTS" or folder == "DRAFT" then
        return RULE_TYPE.DRAFT
    elseif folder == "SPAM" or folder == "JUNK" then
        return RULE_TYPE.SPAM
    end

    return RULE_TYPE.CUSTOM
end

--- 规则匹配过滤
--- 规则过滤器匹配 @en Check if rule matches filter
-- @tparam table rule 规则 @en Rule
-- @tparam table filter 过滤器 @en Filter
-- @treturn boolean 是否匹配 @en Matches
function XiYuanFilter:_rule_matches_filter(rule, filter)
    if filter.type and rule.type ~= filter.type then
        return false
    end

    if filter.enabled ~= nil and rule.enabled ~= filter.enabled then
        return false
    end

    if filter.priority and rule.priority ~= filter.priority then
        return false
    end

    return true
end

--- 深拷贝
--- 深拷贝 @en Deep copy table
-- @tparam table obj 对象 @en Object
-- @treturn table 拷贝 @en Copy
function XiYuanFilter:_deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end

    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = self:_deep_copy(v)
    end

    return copy
end

------------------------------------------------------------------------------
-- 预设规则
------------------------------------------------------------------------------

--- 创建预设规则
-- @function create_preset_rules
-- @treturn table 创建的规则 ID 列表
--- 创建预设规则 @en Create preset rules
function XiYuanFilter:create_preset_rules()
    local ids = {}

    -- 新邮件通知
    table.insert(ids, self:create_rule({
        name = "新邮件通知",
        type = RULE_TYPE.INBOX,
        conditions = {
            XiYuanFilter.condition(FIELD.FLAGS, OPERATOR.NOT_EQUALS, "\\Seen"),
        },
        actions = {
            XiYuanFilter.action_label("unread"),
        },
    }))

    -- 大邮件归档
    table.insert(ids, self:create_rule({
        name = "大邮件归档",
        type = RULE_TYPE.INBOX,
        priority = PRIORITY.LOW,
        conditions = {
            XiYuanFilter.condition(FIELD.SIZE, OPERATOR.GREATER_THAN, 10 * 1024 * 1024),  -- 10MB
        },
        actions = {
            XiYuanFilter.action_move("Archive"),
            XiYuanFilter.action_label("large"),
        },
    }))

    -- 发件人白名单
    table.insert(ids, self:create_rule({
        name = "VIP 邮件标记",
        type = RULE_TYPE.INBOX,
        conditions = {
            XiYuanFilter.condition(FIELD.FROM, OPERATOR.IN_LIST, {"vip@example.com", "boss@company.com"}),
        },
        actions = {
            XiYuanFilter.action_mark_flagged(),
            XiYuanFilter.action_label("vip"),
        },
    }))

    -- 自动回复
    table.insert(ids, self:create_rule({
        name = "度假自动回复",
        type = RULE_TYPE.INBOX,
        enabled = false,
        conditions = {
            XiYuanFilter.condition(FIELD.SUBJECT, OPERATOR.CONTAINS, "[度假]"),
        },
        actions = {
            XiYuanFilter.action_reply({template = "vacation_reply"}),
            XiYuanFilter.action_stop(),
        },
    }))

    return ids
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

-- 挂载常量到类表
XiYuanFilter.OPERATOR = OPERATOR
XiYuanFilter.FIELD = FIELD
XiYuanFilter.ACTION = ACTION
XiYuanFilter.RULE_TYPE = RULE_TYPE
XiYuanFilter.MATCH_MODE = MATCH_MODE
XiYuanFilter.PRIORITY = PRIORITY

return XiYuanFilter
