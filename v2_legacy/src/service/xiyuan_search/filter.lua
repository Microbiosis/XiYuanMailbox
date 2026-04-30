--[[
  service/xiyuan_search/filter.lua - 邮件过滤引擎

  基于条件的邮件自动分类和处理
]]

local xiyuan_filter = {
    version = "2.0.0",
}

-- ============================================
-- 过滤器操作类型
-- ============================================

local ACTIONS = {
    MOVE = "move",           -- 移动到文件夹
    COPY = "copy",           -- 复制到文件夹
    MARK_READ = "mark_read", -- 标记已读
    MARK_UNREAD = "mark_unread", -- 标记未读
    STAR = "star",           -- 标记星标
    UNSTAR = "unstar",       -- 取消星标
    LABEL = "label",         -- 添加标签
    DELETE = "delete",       -- 删除
    FORWARD = "forward",     -- 转发
    REPLY = "reply",         -- 自动回复
    STOP = "stop",           -- 停止后续规则
}

-- ============================================
-- 条件操作符
-- ============================================

local OPERATORS = {
    EQUALS = "equals",           -- 等于
    NOT_EQUALS = "not_equals",   -- 不等于
    CONTAINS = "contains",       -- 包含
    NOT_CONTAINS = "not_contains", -- 不包含
    STARTS_WITH = "starts_with", -- 开头是
    ENDS_WITH = "ends_with",    -- 结尾是
    REGEX = "regex",             -- 正则匹配
    GREATER_THAN = "gt",         -- 大于
    LESS_THAN = "lt",            -- 小于
    IN_LIST = "in_list",         -- 在列表中
    NOT_IN_LIST = "not_in_list", -- 不在列表中
}

-- ============================================
-- 条件字段
-- ============================================

local FIELDS = {
    FROM = "from",           -- 发件人
    TO = "to",               -- 收件人
    CC = "cc",               -- 抄送
    SUBJECT = "subject",     -- 主题
    BODY = "body",           -- 正文
    DATE = "date",           -- 日期
    SIZE = "size",           -- 大小
    ATTACHMENTS = "attachments", -- 有附件
    FLAGS = "flags",         -- 标志
    FOLDER = "folder",       -- 文件夹
    LABEL = "label",         -- 标签
}

-- ============================================
-- 过滤器规则
-- ============================================

local FilterRule = {}
FilterRule.__index = FilterRule

--- 创建过滤器规则
function FilterRule.new(config)
    local self = setmetatable({}, FilterRule)

    self.id = config.id or xiyuan_utils.string.uuid()
    self.name = config.name or "未命名规则"
    self.enabled = config.enabled ~= false
    self.priority = config.priority or 0

    -- 条件组
    -- 格式: { operator = "and"|"or", conditions = { { field, operator, value }, ... } }
    self.conditions = config.conditions or {
        operator = "and",
        conditions = {}
    }

    -- 操作列表
    self.actions = config.actions or {}

    -- 创建时间
    self.created_at = config.created_at or os.time()

    -- 最后使用时间
    self.last_used_at = config.last_used_at or nil

    -- 使用次数
    self.usage_count = config.usage_count or 0

    return self
end

--- 验证规则
function FilterRule:validate()
    local errors = {}

    if not self.name or self.name == "" then
        table.insert(errors, "规则名称不能为空")
    end

    if #self.conditions.conditions == 0 then
        table.insert(errors, "规则必须包含至少一个条件")
    end

    if #self.actions == 0 then
        table.insert(errors, "规则必须包含至少一个操作")
    end

    -- 验证条件
    for i, condition in ipairs(self.conditions.conditions) do
        if not FIELDS[condition.field:upper()] then
            table.insert(errors, string.format("条件 %d: 无效的字段 '%s'", i, condition.field))
        end
        if not OPERATORS[condition.operator:upper()] then
            table.insert(errors, string.format("条件 %d: 无效的操作符 '%s'", i, condition.operator))
        end
    end

    -- 验证操作
    for i, action in ipairs(self.actions) do
        if not ACTIONS[action.type:upper()] then
            table.insert(errors, string.format("操作 %d: 无效的操作类型 '%s'", i, action.type))
        end
        if action.type == "move" or action.type == "copy" then
            if not action.params.folder then
                table.insert(errors, string.format("操作 %d: 移动/复制操作必须指定文件夹", i))
            end
        end
    end

    return #errors == 0, errors
end

--- 匹配邮件
function FilterRule:match(mail)
    if not self.enabled then
        return false
    end

    local conditions = self.conditions.conditions
    local operator = self.conditions.operator or "and"

    if operator == "and" then
        -- 所有条件都必须满足
        for _, condition in ipairs(conditions) do
            if not xiyuan_filter._match_condition(mail, condition) then
                return false
            end
        end
        return true
    else
        -- 任意一个条件满足即可
        for _, condition in ipairs(conditions) do
            if xiyuan_filter._match_condition(mail, condition) then
                return true
            end
        end
        return false
    end
end

--- 执行操作
function FilterRule:execute(mail, context)
    context = context or {}

    for _, action in ipairs(self.actions) do
        local ok, err = xiyuan_filter._execute_action(action, mail, context)
        if not ok then
            return false, err
        end
    end

    -- 更新使用统计
    self.usage_count = self.usage_count + 1
    self.last_used_at = os.time()

    return true
end

--- 转换为表
function FilterRule:to_table()
    return {
        id = self.id,
        name = self.name,
        enabled = self.enabled,
        priority = self.priority,
        conditions = self.conditions,
        actions = self.actions,
        created_at = self.created_at,
        last_used_at = self.last_used_at,
        usage_count = self.usage_count,
    }
end

-- ============================================
-- 过滤器管理器
-- ============================================

local FilterManager = {}
FilterManager.__index = FilterManager

--- 创建过滤器管理器
function xiyuan_filter.new(config)
    local self = setmetatable({}, FilterManager)

    self.rules = {}
    self.listeners = {}
    self.storage = config and config.storage

    -- 从存储加载规则
    if self.storage then
        self:_load_from_storage()
    end

    return self
end

--- 添加规则
function FilterManager:add_rule(config)
    local rule = FilterRule.new(config)

    local valid, errors = rule:validate()
    if not valid then
        return nil, table.concat(errors, "; ")
    end

    table.insert(self.rules, rule)

    -- 按优先级排序
    table.sort(self.rules, function(a, b)
        return a.priority > b.priority
    end)

    -- 保存到存储
    if self.storage then
        self:_save_to_storage()
    end

    -- 触发事件
    self:_emit("rule_added", { rule = rule })

    return rule
end

--- 更新规则
function FilterManager:update_rule(rule_id, config)
    for i, rule in ipairs(self.rules) do
        if rule.id == rule_id then
            -- 更新字段
            for key, value in pairs(config) do
                if key ~= "id" then
                    rule[key] = value
                end
            end

            local valid, errors = rule:validate()
            if not valid then
                return false, table.concat(errors, "; ")
            end

            -- 重新排序
            table.sort(self.rules, function(a, b)
                return a.priority > b.priority
            end)

            -- 保存到存储
            if self.storage then
                self:_save_to_storage()
            end

            -- 触发事件
            self:_emit("rule_updated", { rule = rule })

            return true
        end
    end

    return false, "规则不存在"
end

--- 删除规则
function FilterManager:remove_rule(rule_id)
    for i, rule in ipairs(self.rules) do
        if rule.id == rule_id then
            table.remove(self.rules, i)

            if self.storage then
                self:_save_to_storage()
            end

            self:_emit("rule_removed", { rule_id = rule_id })

            return true
        end
    end

    return false, "规则不存在"
end

--- 获取规则
function FilterManager:get_rule(rule_id)
    for _, rule in ipairs(self.rules) do
        if rule.id == rule_id then
            return rule
        end
    end
    return nil
end

--- 获取所有规则
function FilterManager:get_all_rules()
    return self.rules
end

--- 启用/禁用规则
function FilterManager:enable_rule(rule_id, enabled)
    local rule = self:get_rule(rule_id)
    if rule then
        rule.enabled = enabled

        if self.storage then
            self:_save_to_storage()
        end

        self:_emit("rule_" .. (enabled and "enabled" or "disabled"), { rule = rule })

        return true
    end
    return false, "规则不存在"
end

--- 执行过滤器
function FilterManager:execute(mail, context)
    context = context or {}

    for _, rule in ipairs(self.rules) do
        if rule:match(mail) then
            local ok, err = rule:execute(mail, context)
            if not ok then
                return false, err
            end

            -- 检查是否有 STOP 操作
            for _, action in ipairs(rule.actions) do
                if action.type == ACTIONS.STOP then
                    return true, { stopped = true, matched_rule = rule.name }
                end
            end
        end
    end

    return true
end

--- 批量执行
function FilterManager:execute_batch(mails, context)
    context = context or {}
    local results = {
        processed = 0,
        matched = 0,
        errors = 0,
    }

    for _, mail in ipairs(mails) do
        local ok, err = self:execute(mail, context)
        results.processed = results.processed + 1

        if err and err.stopped then
            results.matched = results.matched + 1
        elseif ok then
            -- 检查是否匹配了任何规则
            for _, rule in ipairs(self.rules) do
                if rule:match(mail) then
                    results.matched = results.matched + 1
                    break
                end
            end
        else
            results.errors = results.errors + 1
        end
    end

    return results
end

--- 测试规则
function FilterManager:test_rule(rule_id, mail)
    local rule = self:get_rule(rule_id)
    if not rule then
        return nil, "规则不存在"
    end

    local matched = rule:match(mail)
    local actions = {}

    if matched then
        for _, action in ipairs(rule.actions) do
            table.insert(actions, {
                type = action.type,
                params = action.params,
            })
        end
    end

    return {
        matched = matched,
        actions = actions,
        rule_name = rule.name,
    }
end

--- 监听事件
function FilterManager:on(event, callback)
    if not self.listeners[event] then
        self.listeners[event] = {}
    end
    table.insert(self.listeners[event], callback)
end

--- 触发事件
function FilterManager:_emit(event, data)
    if self.listeners[event] then
        for _, callback in ipairs(self.listeners[event]) do
            local ok, err = pcall(callback, data)
            if not ok then
                print("[Filter] Error in listener:", err)
            end
        end
    end
end

--- 从存储加载
function FilterManager:_load_from_storage()
    local ok, data = pcall(self.storage.get, self.storage, "filters")
    if ok and data then
        for _, rule_data in ipairs(data) do
            local rule = FilterRule.new(rule_data)
            table.insert(self.rules, rule)
        end
    end
end

--- 保存到存储
function FilterManager:_save_to_storage()
    local rules_data = {}
    for _, rule in ipairs(self.rules) do
        table.insert(rules_data, rule:to_table())
    end
    pcall(self.storage.set, self.storage, "filters", rules_data)
end

-- ============================================
-- 内部函数
-- ============================================

--- 匹配单个条件
function xiyuan_filter._match_condition(mail, condition)
    local field = condition.field
    local operator = condition.operator
    local value = condition.value

    -- 获取字段值
    local field_value

    if field == "from" then
        field_value = mail.from or mail.from_address or ""
    elseif field == "to" then
        field_value = mail.to and table.concat(mail.to, ", ") or ""
    elseif field == "cc" then
        field_value = mail.cc and table.concat(mail.cc, ", ") or ""
    elseif field == "subject" then
        field_value = mail.subject or ""
    elseif field == "body" then
        field_value = mail.body or mail.text_body or ""
    elseif field == "date" then
        field_value = mail.date or mail.internal_date
    elseif field == "size" then
        field_value = mail.size or 0
    elseif field == "attachments" then
        field_value = mail.attachments and #mail.attachments > 0
    elseif field == "flags" then
        field_value = mail.flags or {}
    elseif field == "folder" then
        field_value = mail.folder or ""
    else
        field_value = mail[field]
    end

    -- 转换为字符串进行匹配
    if type(field_value) ~= "string" then
        if type(field_value) == "boolean" then
            field_value = tostring(field_value)
        elseif type(field_value) == "number" then
            field_value = tostring(field_value)
        else
            field_value = ""
        end
    end

    -- 执行匹配
    return xiyuan_filter._apply_operator(field_value, operator, value, mail)
end

--- 应用操作符
function xiyuan_filter._apply_operator(field_value, operator, value, mail)
    operator = operator:lower()

    if operator == "equals" then
        return field_value:lower() == value:lower()
    elseif operator == "not_equals" then
        return field_value:lower() ~= value:lower()
    elseif operator == "contains" then
        return field_value:lower():find(value:lower(), 1, true) ~= nil
    elseif operator == "not_contains" then
        return field_value:lower():find(value:lower(), 1, true) == nil
    elseif operator == "starts_with" then
        return field_value:lower():sub(1, #value) == value:lower()
    elseif operator == "ends_with" then
        return field_value:lower():sub(-#value) == value:lower()
    elseif operator == "regex" then
        local pattern = value
        local ok, result = pcall(function()
            return field_value:match(pattern) ~= nil
        end)
        return ok and result or false
    elseif operator == "gt" then
        return tonumber(field_value) > tonumber(value)
    elseif operator == "lt" then
        return tonumber(field_value) < tonumber(value)
    elseif operator == "in_list" then
        local list = type(value) == "table" and value or { value }
        for _, item in ipairs(list) do
            if field_value:lower() == item:lower() then
                return true
            end
        end
        return false
    elseif operator == "not_in_list" then
        local list = type(value) == "table" and value or { value }
        for _, item in ipairs(list) do
            if field_value:lower() == item:lower() then
                return false
            end
        end
        return true
    end

    return false
end

--- 执行操作
function xiyuan_filter._execute_action(action, mail, context)
    local action_type = action.type:lower()
    local params = action.params or {}

    if action_type == "mark_read" then
        mail.flags = mail.flags or {}
        mail.flags.seen = true
    elseif action_type == "mark_unread" then
        mail.flags = mail.flags or {}
        mail.flags.seen = false
    elseif action_type == "star" then
        mail.flags = mail.flags or {}
        mail.flags.flagged = true
    elseif action_type == "unstar" then
        mail.flags = mail.flags or {}
        mail.flags.flagged = false
    elseif action_type == "move" then
        context.target_folder = params.folder
        context.should_move = true
    elseif action_type == "copy" then
        context.copied_to = params.folder
    elseif action_type == "label" then
        mail.labels = mail.labels or {}
        if type(params.label) == "table" then
            for _, label in ipairs(params.label) do
                table.insert(mail.labels, label)
            end
        else
            table.insert(mail.labels, params.label)
        end
    elseif action_type == "delete" then
        mail.flags = mail.flags or {}
        mail.flags.deleted = true
    elseif action_type == "forward" then
        context.forward_to = params.address
    elseif action_type == "reply" then
        context.auto_reply = params.template
    elseif action_type == "stop" then
        -- STOP 操作在执行层处理
    end

    return true
end

-- ============================================
-- 预设过滤器
-- ============================================

--- 创建预设过滤器
function xiyuan_filter.create_preset_filters()
    return {
        -- 垃圾邮件过滤器
        {
            name = "自动标记垃圾邮件",
            enabled = true,
            priority = 100,
            conditions = {
                operator = "or",
                conditions = {
                    { field = "from", operator = "contains", value = "spam" },
                    { field = "subject", operator = "contains", value = "广告" },
                    { field = "subject", operator = "contains", value = "推广" },
                }
            },
            actions = {
                { type = "label", params = { label = "spam" } },
                { type = "mark_read", params = {} },
                { type = "stop", params = {} },
            }
        },

        -- 新闻订阅过滤器
        {
            name = "归档新闻邮件",
            enabled = true,
            priority = 50,
            conditions = {
                operator = "and",
                conditions = {
                    { field = "subject", operator = "contains", value = "Newsletter" },
                    { field = "subject", operator = "contains", value = "订阅" },
                }
            },
            actions = {
                { type = "move", params = { folder = "News" } },
                { type = "mark_read", params = {} },
            }
        },

        -- 快递通知过滤器
        {
            name = "快递通知归档",
            enabled = true,
            priority = 80,
            conditions = {
                operator = "or",
                conditions = {
                    { field = "subject", operator = "contains", value = "快递" },
                    { field = "subject", operator = "contains", value = "配送" },
                    { field = "subject", operator = "contains", value = "签收" },
                }
            },
            actions = {
                { type = "move", params = { folder = "Delivery" } },
            }
        },

        -- 系统通知过滤器
        {
            name = "系统通知归档",
            enabled = true,
            priority = 90,
            conditions = {
                operator = "or",
                conditions = {
                    { field = "from", operator = "contains", value = "noreply" },
                    { field = "from", operator = "contains", value = "no-reply" },
                    { field = "subject", operator = "contains", value = "系统通知" },
                }
            },
            actions = {
                { type = "move", params = { folder = "Notifications" } },
                { type = "mark_read", params = {} },
            }
        },
    }
end

-- ============================================
-- 导出
-- ============================================

xiyuan_filter.ACTIONS = ACTIONS
xiyuan_filter.OPERATORS = OPERATORS
xiyuan_filter.FIELDS = FIELDS
xiyuan_filter.FilterRule = FilterRule

return xiyuan_filter
