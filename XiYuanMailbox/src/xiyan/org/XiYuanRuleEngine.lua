--[[
XiYuanRuleEngine - 邮件规则执行引擎

汐源邮箱 - 潮汐之源，连接无限

负责评估规则条件、执行动作、管理规则执行流程。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanRuleEngine = {}
XiYuanRuleEngine.__index = XiYuanRuleEngine
XiYuanRuleEngine.__name = "XiYuanRuleEngine"

-- 依赖
local XiYuanRule = require("xiyan.org.XiYuanRule")

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 执行模式
XiYuanRuleEngine.MODE = {
    FIRST_MATCH = "first_match",     -- 首个匹配后停止
    ALL_MATCHES = "all_matches",      -- 执行所有匹配规则
    BEST_MATCH = "best_match",        -- 执行优先级最高的
}

--- 执行状态
XiYuanRuleEngine.STATUS = {
    PENDING = "pending",
    RUNNING = "running",
    COMPLETED = "completed",
    FAILED = "failed",
    CANCELLED = "cancelled",
}

--- 默认配置
XiYuanRuleEngine.DEFAULTS = {
    mode = XiYuanRuleEngine.MODE.FIRST_MATCH,
    max_execution_time = 30,
    max_actions_per_rule = 20,
    enable_logging = true,
    stop_on_error = false,
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class ExecutionContext
---@field mail table 邮件对象
---@field folder string 当前文件夹
---@field user_data table 用户数据
---@field rule_results table 规则执行结果

---@class RuleResult
---@field rule_id string 规则 ID
---@field matched boolean 是否匹配
---@field actions_executed ActionResult[] 执行的动作
---@field error string|null 错误信息
---@field duration number 执行耗时

---@class ActionResult
---@field action_type string 动作类型
---@field success boolean 是否成功
---@field result any 执行结果
---@field error string|null 错误信息

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建规则引擎 @en Create new instance
-- @tparam[opt] table options 配置 @en Create new instance
-- @treturn XiYuanRuleEngine 引擎实例 @en Create new instance
--- function XiYuanRuleEngine.new @en Function XiYuanRuleEngine.new
function XiYuanRuleEngine.new(options)
    local self = setmetatable({}, XiYuanRuleEngine)

    self._options = {}
    for k, v in pairs(XiYuanRuleEngine.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 规则列表
    self._rules = {}

    -- 执行上下文
    self._context = nil

    -- 统计
    self._stats = {
        total_runs = 0,
        total_matches = 0,
        total_actions = 0,
        total_errors = 0,
        total_duration = 0,
        last_run_at = 0,
    }

    -- 回调
    self._callbacks = {
        on_before_run = nil,
        on_after_run = nil,
        on_rule_matched = nil,
        on_action_executed = nil,
        on_error = nil,
    }

    -- 动作执行器
    self._action_handlers = {}

    -- 注册默认动作处理器
    self:_register_default_handlers()

    return self
end

------------------------------------------------------------------------------
-- 规则管理
------------------------------------------------------------------------------

--- 添加规则
-- @tparam XiYuanRule rule 规则
-- @treturn boolean 是否成功
function XiYuanRuleEngine:add_rule(rule)
    if getmetatable(rule) ~= XiYuanRule then
        rule = XiYuanRule.new(rule)
    end

    self._rules[rule:get_id()] = rule
    return true
end

--- 移除规则
-- @tparam string rule_id 规则 ID
-- @treturn boolean 是否成功
function XiYuanRuleEngine:remove_rule(rule_id)
    if self._rules[rule_id] then
        self._rules[rule_id] = nil
        return true
    end
    return false
end

--- 获取规则
-- @tparam string rule_id 规则 ID
-- @treturn XiYuanRule|nil 规则
function XiYuanRuleEngine:get_rule(rule_id)
    return self._rules[rule_id]
end

--- 获取所有规则
-- @tparam[opt] table filter 过滤条件
-- @treturn XiYuanRule[] 规则列表
function XiYuanRuleEngine:get_rules(filter)
    local rules = {}
    filter = filter or {}

    for _, rule in pairs(self._rules) do
        if self:_rule_matches_filter(rule, filter) then
            table.insert(rules, rule)
        end
    end

    -- 按优先级排序
    table.sort(rules, function(a, b)
        if a:get_priority() ~= b:get_priority() then
            return a:get_priority() > b:get_priority()
        end
        return a:get_created_at() < b:get_created_at()
    end)

    return rules
end

function XiYuanRuleEngine:_rule_matches_filter(rule, filter)
    if filter.status then
        if rule:get_status() ~= filter.status then
            return false
        end
    end

    if filter.type then
        if rule:get_type() ~= filter.type then
            return false
        end
    end

    if filter.enabled ~= nil then
        if rule:is_enabled() ~= filter.enabled then
            return false
        end
    end

    if filter.folder then
        local folders = rule:get_folders()
        if #folders > 0 then
            local found = false
            for _, f in ipairs(folders) do
                if f == filter.folder then
                    found = true
                    break
                end
            end
            if not found then
                return false
            end
        end
    end

    return true
end

--- 清空所有规则
function XiYuanRuleEngine:clear_rules()
    self._rules = {}
end

--- 设置规则列表
-- @tparam XiYuanRule[] rules 规则列表
function XiYuanRuleEngine:set_rules(rules)
    self._rules = {}
    for _, rule in ipairs(rules) do
        self:add_rule(rule)
    end
end

------------------------------------------------------------------------------
-- 规则执行
------------------------------------------------------------------------------

--- 执行所有规则 @en Execute
-- @tparam table mail 邮件对象 @en Execute
-- @tparam[opt] string folder 当前文件夹 @en Execute
-- @tparam[opt] table options 执行选项 @en Execute
-- @treturn RuleResult[] 执行结果 @en Execute
function XiYuanRuleEngine:execute(mail, folder, options)
    options = options or {}

    local start_time = os.clock()

    -- 创建执行上下文
    self._context = {
        mail = mail,
        folder = folder or "INBOX",
        user_data = options.user_data or {},
        rule_results = {},
        start_time = start_time,
    }

    -- 回调：开始执行
    if self._callbacks.on_before_run then
        self._callbacks.on_before_run(self._context)
    end

    -- 获取要执行的规则
    local rules = self:get_rules({
        status = XiYuanRule.STATUS.ENABLED,
        folder = folder,
    })

    local results = {}
    local matched_any = false

    for _, rule in ipairs(rules) do
        -- 检查规则是否适用于当前文件夹
        local folders = rule:get_folders()
        if #folders == 0 or self:_folder_matches(rule, folder) then
            local result = self:_execute_rule(rule, mail)

            if result.matched then
                matched_any = true
                self._stats.total_matches = self._stats.total_matches + 1

                -- 回调：规则匹配
                if self._callbacks.on_rule_matched then
                    self._callbacks.on_rule_matched(rule, result)
                end

                if self._options.mode == XiYuanRuleEngine.MODE.FIRST_MATCH then
                    table.insert(results, result)
                    break
                end
            end

            table.insert(results, result)

            if rule:is_stop_on_match() and result.matched then
                break
            end
        end
    end

    -- 更新统计
    self._stats.total_runs = self._stats.total_runs + 1
    self._stats.last_run_at = os.time()
    self._stats.total_duration = self._stats.total_duration + (os.clock() - start_time)

    -- 回调：执行完成
    if self._callbacks.on_after_run then
        self._callbacks.on_after_run(results, self._context)
    end

    self._context = nil

    return results
end

--- 执行单个规则
-- @tparam XiYuanRule rule 规则
-- @tparam table mail 邮件
-- @treturn RuleResult 结果
function XiYuanRuleEngine:_execute_rule(rule, mail)
    local start_time = os.clock()
    local result = {
        rule_id = rule:get_id(),
        matched = false,
        actions_executed = {},
        error = nil,
        duration = 0,
    }

    -- 记录运行
    rule:record_run()

    -- 评估条件
    local conditions = rule:get_conditions()
    if #conditions == 0 then
        result.error = "No conditions"
        return result
    end

    local matched = self:_evaluate_conditions(conditions, mail, rule:get_logic())

    if not matched then
        result.duration = os.clock() - start_time
        return result
    end

    result.matched = true
    rule:record_match()

    -- 执行动作
    local actions = rule:get_actions()
    local action_count = 0

    for _, action in ipairs(actions) do
        if action_count >= self._options.max_actions_per_rule then
            break
        end

        local action_result = self:_execute_action(action, mail)

        if action_result then
            table.insert(result.actions_executed, action_result)
            self._stats.total_actions = self._stats.total_actions + 1

            -- 回调：动作执行
            if self._callbacks.on_action_executed then
                self._callbacks.on_action_executed(rule, action, action_result)
            end

            if not action_result.success and self._options.stop_on_error then
                result.error = action_result.error
                break
            end
        end

        action_count = action_count + 1
    end

    result.duration = os.clock() - start_time
    return result
end

--- 评估条件
-- @tparam RuleCondition[] conditions 条件列表
-- @tparam table mail 邮件
-- @tparam string logic 逻辑操作符
-- @treturn boolean 是否匹配
function XiYuanRuleEngine:_evaluate_conditions(conditions, mail, logic)
    if #conditions == 0 then
        return false
    end

    local results = {}
    for _, condition in ipairs(conditions) do
        table.insert(results, self:_evaluate_condition(condition, mail))
    end

    logic = logic or XiYuanRule.LOGIC.ALL

    if logic == XiYuanRule.LOGIC.ALL then
        for _, r in ipairs(results) do
            if not r then
                return false
            end
        end
        return true

    elseif logic == XiYuanRule.LOGIC.ANY then
        for _, r in ipairs(results) do
            if r then
                return true
            end
        end
        return false

    elseif logic == XiYuanRule.LOGIC.NONE then
        for _, r in ipairs(results) do
            if r then
                return false
            end
        end
        return true

    elseif logic == XiYuanRule.LOGIC.NOT_ALL then
        for _, r in ipairs(results) do
            if not r then
                return true
            end
        end
        return false
    end

    return false
end

--- 评估单个条件
-- @tparam RuleCondition condition 条件
-- @tparam table mail 邮件
-- @treturn boolean 是否匹配
function XiYuanRuleEngine:_evaluate_condition(condition, mail)
    local field = condition.field
    local operator = condition.operator
    local value = condition.value

    -- 获取字段值
    local field_value = self:_get_field_value(field, mail, condition.header)

    -- 处理 EXISTS/NOT_EXISTS
    if operator == XiYuanRule.OPERATOR.EXISTS then
        return field_value ~= nil and field_value ~= ""
    end
    if operator == XiYuanRule.OPERATOR.NOT_EXISTS then
        return field_value == nil or field_value == ""
    end

    -- 处理 IS_TRUE/IS_FALSE
    if operator == XiYuanRule.OPERATOR.IS_TRUE then
        return field_value == true or field_value == 1
    end
    if operator == XiYuanRule.OPERATOR.IS_FALSE then
        return field_value == false or field_value == 0 or field_value == nil
    end

    -- 其他操作符需要值
    if value == nil then
        return false
    end

    return self:_compare(field_value, operator, value)
end

--- 比较值
-- @tparam any field_value 字段值
-- @tparam string operator 操作符
-- @tparam any compare_value 比较值
-- @treturn boolean 是否匹配
function XiYuanRuleEngine:_compare(field_value, operator, compare_value)
    -- 处理 nil
    if field_value == nil then
        return operator == XiYuanRule.OPERATOR.NOT_EQUALS or
               operator == XiYuanRule.OPERATOR.NOT_CONTAINS or
               operator == XiYuanRule.OPERATOR.NOT_IN_LIST
    end

    -- 字符串比较
    if operator == XiYuanRule.OPERATOR.CONTAINS then
        if type(field_value) ~= "string" then
            field_value = tostring(field_value)
        end
        return field_value:lower():find(tostring(compare_value):lower(), 1, true) ~= nil
    end

    if operator == XiYuanRule.OPERATOR.NOT_CONTAINS then
        if type(field_value) ~= "string" then
            field_value = tostring(field_value)
        end
        return field_value:lower():find(tostring(compare_value):lower(), 1, true) == nil
    end

    if operator == XiYuanRule.OPERATOR.EQUALS then
        if type(field_value) == "string" then
            return field_value:lower() == tostring(compare_value):lower()
        end
        return field_value == compare_value
    end

    if operator == XiYuanRule.OPERATOR.NOT_EQUALS then
        if type(field_value) == "string" then
            return field_value:lower() ~= tostring(compare_value):lower()
        end
        return field_value ~= compare_value
    end

    if operator == XiYuanRule.OPERATOR.STARTS_WITH then
        if type(field_value) ~= "string" then
            field_value = tostring(field_value)
        end
        return field_value:lower():sub(1, #tostring(compare_value)) == tostring(compare_value):lower()
    end

    if operator == XiYuanRule.OPERATOR.ENDS_WITH then
        if type(field_value) ~= "string" then
            field_value = tostring(field_value)
        end
        local cmp = tostring(compare_value):lower()
        return field_value:lower():sub(-#cmp) == cmp
    end

    if operator == XiYuanRule.OPERATOR.MATCHES_REGEX then
        if type(field_value) ~= "string" then
            return false
        end
        local ok, _ = pcall(string.find, field_value, compare_value)
        return ok
    end

    if operator == XiYuanRule.OPERATOR.NOT_MATCHES_REGEX then
        if type(field_value) ~= "string" then
            return true
        end
        local ok, _ = pcall(string.find, field_value, compare_value)
        return not ok
    end

    -- 数值比较
    if type(field_value) == "number" then
        if operator == XiYuanRule.OPERATOR.GREATER_THAN then
            return field_value > compare_value
        end
        if operator == XiYuanRule.OPERATOR.LESS_THAN then
            return field_value < compare_value
        end
        if operator == XiYuanRule.OPERATOR.GREATER_EQUAL then
            return field_value >= compare_value
        end
        if operator == XiYuanRule.OPERATOR.LESS_EQUAL then
            return field_value <= compare_value
        end
        if operator == XiYuanRule.OPERATOR.BETWEEN then
            if type(compare_value) == "table" and #compare_value == 2 then
                return field_value >= compare_value[1] and field_value <= compare_value[2]
            end
        end
    end

    -- 列表操作符
    if operator == XiYuanRule.OPERATOR.IN_LIST then
        if type(compare_value) ~= "table" then
            compare_value = {compare_value}
        end
        for _, v in ipairs(compare_value) do
            if type(field_value) == "string" and field_value:lower() == tostring(v):lower() then
                return true
            elseif field_value == v then
                return true
            end
        end
        return false
    end

    if operator == XiYuanRule.OPERATOR.NOT_IN_LIST then
        return not self:_compare(field_value, XiYuanRule.OPERATOR.IN_LIST, compare_value)
    end

    if operator == XiYuanRule.OPERATOR.IS_IN_LIST then
        if type(field_value) ~= "table" then
            return false
        end
        for _, v in ipairs(field_value) do
            if tostring(v):lower() == tostring(compare_value):lower() then
                return true
            end
        end
        return false
    end

    return false
end

--- 获取字段值
-- @tparam string field 字段名
-- @tparam table mail 邮件
-- @tparam[opt] string header_name 头部名称（HEADER 字段）
-- @treturn any 字段值
function XiYuanRuleEngine:_get_field_value(field, mail, header_name)
    local field_lower = field:lower()

    -- 基础字段
    if field_lower == "from" then
        return mail.from or mail.sender or mail.from_address

    elseif field_lower == "to" then
        return mail.to or mail.recipients

    elseif field_lower == "cc" then
        return mail.cc

    elseif field_lower == "bcc" then
        return mail.bcc

    elseif field_lower == "subject" then
        return mail.subject

    elseif field_lower == "body" or field_lower == "body_plain" then
        return mail.body or mail.text or mail.content

    elseif field_lower == "body_html" then
        return mail.body_html or mail.html

    elseif field_lower == "date" or field_lower == "date_received" then
        return mail.date or mail.timestamp or mail.time

    elseif field_lower == "size" then
        return mail.size or mail.length or 0

    elseif field_lower == "has_attachment" then
        if mail.has_attachment ~= nil then
            return mail.has_attachment
        end
        if mail.attachments then
            return #mail.attachments > 0
        end
        return false

    elseif field_lower == "attachment_count" then
        if mail.attachment_count then
            return mail.attachment_count
        end
        if mail.attachments then
            return #mail.attachments
        end
        return 0

    elseif field_lower == "attachment_names" then
        if mail.attachments then
            local names = {}
            for _, att in ipairs(mail.attachments) do
                table.insert(names, att.name or att.filename or "")
            end
            return table.concat(names, " ")
        end
        return ""

    elseif field_lower == "flags" then
        return mail.flags or mail.status

    elseif field_lower == "priority" then
        return mail.priority or mail.importance or 3

    elseif field_lower == "label" then
        return mail.labels or mail.tags

    elseif field_lower == "folder" then
        return mail.folder or mail.mailbox

    elseif field_lower == "header" then
        if header_name and mail.headers then
            return mail.headers[header_name]
        end
        return nil

    else
        -- 尝试直接访问
        if mail[field] ~= nil then
            return mail[field]
        end
        return nil
    end
end

--- 检查文件夹是否匹配
function XiYuanRuleEngine:_folder_matches(rule, folder)
    local folders = rule:get_folders()
    if #folders == 0 then
        return true
    end

    for _, f in ipairs(folders) do
        if f == folder or f == "*" then
            return true
        end
    end

    return false
end

------------------------------------------------------------------------------
-- 动作执行
------------------------------------------------------------------------------

--- 执行动作
-- @tparam RuleAction action 动作
-- @tparam table mail 邮件
-- @treturn ActionResult 结果
function XiYuanRuleEngine:_execute_action(action, mail)
    local result = {
        action_type = action.type or "unknown",
        success = false,
        result = nil,
        error = nil,
    }

    if not action.type then
        result.error = "Action has no type"
        return result
    end

    local handler = self._action_handlers[action.type:upper()]

    if handler then
        local ok, res = pcall(handler, action, mail, self._context)

        if ok then
            result.success = true
            result.result = res
        else
            result.error = tostring(res)
            self._stats.total_errors = self._stats.total_errors + 1

            if self._callbacks.on_error then
                self._callbacks.on_error(action, result.error)
            end
        end
    else
        result.error = "No handler for action: " .. action.type
    end

    return result
end

--- 注册动作处理器
-- @tparam string action_type 动作类型
-- @tparam function handler 处理函数
function XiYuanRuleEngine:register_action_handler(action_type, handler)
    self._action_handlers[action_type:upper()] = handler
end

--- 注册默认动作处理器
function XiYuanRuleEngine:_register_default_handlers()
    -- 标记已读
    self:register_action_handler("mark_read", function(action, mail)
        mail.is_read = true
        mail.read = true
        mail.seen = true
        return true
    end)

    -- 标记未读
    self:register_action_handler("mark_unread", function(action, mail)
        mail.is_read = false
        mail.read = false
        mail.seen = false
        return true
    end)

    -- 标记星标
    self:register_action_handler("mark_flagged", function(action, mail)
        mail.flagged = true
        mail.starred = true
        return true
    end)

    -- 取消星标
    self:register_action_handler("mark_unflagged", function(action, mail)
        mail.flagged = false
        mail.starred = false
        return true
    end)

    -- 移动到文件夹
    self:register_action_handler("move_to_folder", function(action, mail)
        local folder = action.params and action.params.folder or "Archive"
        mail.folder = folder
        mail.moved_to = folder
        return folder
    end)

    -- 复制到文件夹
    self:register_action_handler("copy_to_folder", function(action, mail)
        local folder = action.params and action.params.folder or "Archive"
        mail.copied_to = mail.copied_to or {}
        table.insert(mail.copied_to, folder)
        return folder
    end)

    -- 添加标签
    self:register_action_handler("add_label", function(action, mail)
        local label = action.params and action.params.label
        if label then
            mail.labels = mail.labels or {}
            table.insert(mail.labels, label)
            return true
        end
        return false
    end)

    -- 移除标签
    self:register_action_handler("remove_label", function(action, mail)
        local label = action.params and action.params.label
        if label and mail.labels then
            for i, l in ipairs(mail.labels) do
                if l == label then
                    table.remove(mail.labels, i)
                    break
                end
            end
            return true
        end
        return false
    end)

    -- 归档
    self:register_action_handler("archive", function(action, mail)
        mail.folder = "Archive"
        mail.archived = true
        return true
    end)

    -- 移动到垃圾箱
    self:register_action_handler("move_to_trash", function(action, mail)
        mail.folder = "Trash"
        mail.deleted = true
        return true
    end)

    -- 永久删除
    self:register_action_handler("delete_permanently", function(action, mail)
        mail.permanently_deleted = true
        return true
    end)

    -- 停止处理
    self:register_action_handler("stop_processing", function(action, mail)
        self._context.stop_processing = true
        return true
    end)

    -- 通知
    self:register_action_handler("show_notification", function(action, mail)
        return {
            title = mail.subject or "新邮件",
            body = mail.from or "",
        }
    end)

    -- 播放声音
    self:register_action_handler("play_sound", function(action, mail)
        local sound = action.params and action.params.sound or "default"
        return sound
    end)
end

------------------------------------------------------------------------------
-- 回调管理
------------------------------------------------------------------------------

function XiYuanRuleEngine:on_before_run(callback)
    self._callbacks.on_before_run = callback
end

function XiYuanRuleEngine:on_after_run(callback)
    self._callbacks.on_after_run = callback
end

function XiYuanRuleEngine:on_rule_matched(callback)
    self._callbacks.on_rule_matched = callback
end

function XiYuanRuleEngine:on_action_executed(callback)
    self._callbacks.on_action_executed = callback
end

function XiYuanRuleEngine:on_error(callback)
    self._callbacks.on_error = callback
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

function XiYuanRuleEngine:get_stats()
    return {
        total_runs = self._stats.total_runs,
        total_matches = self._stats.total_matches,
        total_actions = self._stats.total_actions,
        total_errors = self._stats.total_errors,
        avg_duration = self._stats.total_runs > 0 and (self._stats.total_duration / self._stats.total_runs) or 0,
        last_run_at = self._stats.last_run_at,
    }
end

function XiYuanRuleEngine:reset_stats()
    self._stats.total_runs = 0
    self._stats.total_matches = 0
    self._stats.total_actions = 0
    self._stats.total_errors = 0
    self._stats.total_duration = 0
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

function XiYuanRuleEngine:set_option(key, value)
    self._options[key] = value
end

function XiYuanRuleEngine:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------ @en Serialize
-- 序列化 @en Serialize
------------------------------------------------------------------------------ @en Serialize

function XiYuanRuleEngine:serialize()
    local rules = {}
    for _, rule in pairs(self._rules) do
        table.insert(rules, rule:serialize())
    end

    return {
        rules = rules,
        stats = self:get_stats(),
    }
end

function XiYuanRuleEngine.deserialize(data)
    local engine = XiYuanRuleEngine.new()

    if data and data.rules then
        for _, rule_data in ipairs(data.rules) do
            local rule = XiYuanRule.deserialize(rule_data)
            if rule then
                engine:add_rule(rule)
            end
        end
    end

    return engine
end

return XiYuanRuleEngine
