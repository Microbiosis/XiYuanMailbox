--- 补丁: D-009 邮件筛选器
--- 文件: src/service/xiyuan_filter/engine.lua
--- 功能: 邮件自动分类、移动、标记

local M = {}
M.__index = M

--- 筛选器存储键
M.STORAGE_KEY = "xiyuan.filters"

--- 筛选器操作
local ACTIONS = {
    MOVE = "move",           -- 移动到文件夹
    COPY = "copy",          -- 复制到文件夹
    FLAG = "flag",          -- 添加标记
    LABEL = "label",        -- 添加标签
    MARK_READ = "mark_read", -- 标记已读
    DELETE = "delete",       -- 删除
    FORWARD = "forward",    -- 转发
    REPLY = "reply",        -- 自动回复
    STOP = "stop",          -- 停止处理后续规则
}

--- 创建筛选器引擎
-- @param mailbox XiyuanMailbox 邮箱实例
-- @param storage XiyuanStorage 存储实例
function M.new(mailbox, storage)
    local self = setmetatable({}, M)
    self.mailbox = mailbox
    self.storage = storage
    self.filters = {}
    self.enabled = true
    self._load()
    return self
end

--- 加载筛选器
function M:_load()
    local data = self.storage:get(M.STORAGE_KEY)
    if data then
        self.filters = data.filters or {}
        self.enabled = data.enabled ~= false
    end
end

--- 保存筛选器
function M:_save()
    self.storage:set(M.STORAGE_KEY, {
        filters = self.filters,
        enabled = self.enabled
    })
end

--- 创建筛选器
-- @param opts table 筛选器配置
-- @return string 筛选器 ID
function M:create(opts)
    opts = opts or {}

    -- 验证条件
    if not opts.conditions or #opts.conditions == 0 then
        return nil, "至少需要一个条件"
    end

    -- 验证操作
    if not opts.actions or #opts.actions == 0 then
        return nil, "至少需要一个操作"
    end

    local id = opts.id or self:_generate_id()

    local filter = {
        id = id,
        name = opts.name or "未命名筛选器",
        description = opts.description or "",
        enabled = opts.enabled ~= false,
        priority = opts.priority or 0,
        conditions = opts.conditions, -- { field, op, value }
        condition_logic = opts.condition_logic or "all", -- all, any
        actions = opts.actions, -- { type, value }
        stop_on_match = opts.stop_on_match ~= false,
        created_at = os.time(),
        updated_at = os.time()
    }

    self.filters[id] = filter
    self:_sort_by_priority()
    self:_save()

    return id
end

--- 更新筛选器
function M:update(id, opts)
    if not self.filters[id] then
        return false, "筛选器不存在"
    end

    local filter = self.filters[id]

    if opts.name ~= nil then filter.name = opts.name end
    if opts.description ~= nil then filter.description = opts.description end
    if opts.enabled ~= nil then filter.enabled = opts.enabled end
    if opts.priority ~= nil then filter.priority = opts.priority end
    if opts.conditions ~= nil then filter.conditions = opts.conditions end
    if opts.condition_logic ~= nil then filter.condition_logic = opts.condition_logic end
    if opts.actions ~= nil then filter.actions = opts.actions end
    if opts.stop_on_match ~= nil then filter.stop_on_match = opts.stop_on_match end

    filter.updated_at = os.time()

    self:_sort_by_priority()
    self:_save()
    return true
end

--- 删除筛选器
function M:delete(id)
    if not self.filters[id] then
        return false, "筛选器不存在"
    end

    self.filters[id] = nil
    self:_save()
    return true
end

--- 获取筛选器
function M:get(id)
    return self.filters[id]
end

--- 获取所有筛选器
function M:get_all()
    local list = {}
    for _, filter in pairs(self.filters) do
        table.insert(list, filter)
    end
    return list
end

--- 执行筛选器
-- @param mail XiyuanMail 邮件对象
-- @return table 执行结果
function M:execute(mail)
    if not self.enabled then
        return { matched = false }
    end

    local result = {
        matched = false,
        filter_id = nil,
        filter_name = nil,
        actions_executed = {},
        stopped = false
    }

    for _, filter in ipairs(self.filters) do
        if not filter.enabled then
            goto continue
        end

        -- 检查条件
        if self:_match_conditions(mail, filter) then
            result.matched = true
            result.filter_id = filter.id
            result.filter_name = filter.name

            -- 执行操作
            for _, action in ipairs(filter.actions) do
                local ok, err = self:_execute_action(mail, action)
                if ok then
                    table.insert(result.actions_executed, action)
                end
            end

            -- 检查是否停止
            if filter.stop_on_match then
                result.stopped = true
                break
            end
        end

        ::continue::
    end

    return result
end

--- 批量执行筛选器
-- @param mails table 邮件列表
-- @param folder string 源文件夹
-- @return table 批量执行结果
function M:execute_batch(mails, folder)
    local result = {
        total = #mails,
        processed = 0,
        matched = 0,
        by_filter = {},
        errors = {}
    }

    for _, mail in ipairs(mails) do
        local mail_result = self:execute(mail)
        result.processed = result.processed + 1

        if mail_result.matched then
            result.matched = result.matched + 1
            local fid = mail_result.filter_id or "unknown"
            result.by_filter[fid] = (result.by_filter[fid] or 0) + 1
        end
    end

    return result
end

--- 检查邮件是否匹配条件
function M:_match_conditions(mail, filter)
    local results = {}

    for _, condition in ipairs(filter.conditions) do
        local matched = self:_match_condition(mail, condition)
        table.insert(results, matched)
    end

    if filter.condition_logic == "any" then
        -- 任意条件匹配
        for _, r in ipairs(results) do
            if r then return true end
        end
        return false
    else
        -- 所有条件匹配（默认）
        for _, r in ipairs(results) do
            if not r then return false end
        end
        return true
    end
end

--- 检查单个条件
function M:_match_condition(mail, condition)
    local field = condition.field
    local op = condition.op
    local value = condition.value

    -- 获取字段值
    local field_value
    if field == "from" then
        field_value = mail:get_from()
    elseif field == "to" then
        field_value = mail:get_to()
    elseif field == "cc" then
        field_value = mail:get_cc()
    elseif field == "subject" then
        field_value = mail:get_subject()
    elseif field == "body" then
        field_value = mail:get_body()
    elseif field == "has_attachment" then
        local attachments = mail:get_attachments()
        return attachments and #attachments > 0
    elseif field == "is_list" then
        field_value = mail:get_list_id()
    elseif field == "priority" then
        field_value = mail:get_priority()
    else
        field_value = mail:get_header(field)
    end

    if field_value == nil then
        field_value = ""
    end

    -- 执行比较
    if type(field_value) == "string" then
        field_value = field_value:lower()
        value = value:lower()
    end

    if op == "contains" then
        return field_value:find(value, 1, true) ~= nil
    elseif op == "not_contains" then
        return field_value:find(value, 1, true) == nil
    elseif op == "equals" then
        return field_value == value
    elseif op == "not_equals" then
        return field_value ~= value
    elseif op == "starts_with" then
        return field_value:sub(1, #value) == value
    elseif op == "ends_with" then
        return field_value:sub(-#value) == value
    elseif op == "matches" then
        -- 正则匹配
        return pcall(function()
            return field_value:match(value) ~= nil
        end)
    elseif op == "greater_than" then
        return tonumber(field_value) > tonumber(value)
    elseif op == "less_than" then
        return tonumber(field_value) < tonumber(value)
    end

    return false
end

--- 执行单个操作
function M:_execute_action(mail, action)
    local action_type = action.type
    local action_value = action.value

    if action_type == ACTIONS.MOVE then
        return self.mailbox:move(mail, action_value)
    elseif action_type == ACTIONS.COPY then
        return self.mailbox:copy(mail, action_value)
    elseif action_type == ACTIONS.FLAG then
        return self.mailbox:set_flag(mail, action_value)
    elseif action_type == ACTIONS.LABEL then
        return self.mailbox:add_label(mail, action_value)
    elseif action_type == ACTIONS.MARK_READ then
        return self.mailbox:set_flag(mail, "\\SEEN")
    elseif action_type == ACTIONS.DELETE then
        return self.mailbox:delete(mail)
    else
        return false, "未知操作类型"
    end
end

--- 按优先级排序
function M:_sort_by_priority()
    local sorted = {}
    for _, filter in pairs(self.filters) do
        table.insert(sorted, filter)
    end
    table.sort(sorted, function(a, b)
        return a.priority > b.priority
    end)
    self.filters = {}
    for _, filter in ipairs(sorted) do
        self.filters[filter.id] = filter
    end
end

--- 生成 ID
function M:_generate_id()
    return string.format("filter_%d_%04x", os.time(), math.random(1, 0xFFFF))
end

--- 创建预设筛选器
function M:create_preset_filters()
    -- 垃圾邮件筛选
    self:create({
        name = "垃圾邮件过滤",
        description = "自动移动垃圾邮件到垃圾箱",
        priority = 100,
        conditions = {
            { field = "from", op = "matches", value = "noreply|spam|advertisement" }
        },
        condition_logic = "any",
        actions = {
            { type = ACTIONS.MOVE, value = "[Gmail]/Spam" },
            { type = ACTIONS.MARK_READ, value = true }
        }
    })

    --  newsletters
    self:create({
        name = "新闻邮件",
        description = "自动归档新闻订阅邮件",
        priority = 50,
        conditions = {
            { field = "is_list", op = "contains", value = "" }
        },
        condition_logic = "any",
        actions = {
            { type = ACTIONS.MOVE, value = "Newsletters" }
        }
    })

    -- 商务邮件
    self:create({
        name = "重要商务邮件",
        description = "来自工作邮箱的重要邮件",
        priority = 80,
        conditions = {
            { field = "from", op = "contains", value = "@company.com" },
            { field = "subject", op = "contains", value = "urgent|important|asap" }
        },
        condition_logic = "all",
        actions = {
            { type = ACTIONS.FLAG, value = "\\FLAGGED" }
        }
    })
end

--- 获取筛选器统计
function M:get_stats()
    local stats = {
        total = 0,
        enabled = 0,
        by_action = {},
        by_condition_field = {}
    }

    for _, filter in pairs(self.filters) do
        stats.total = stats.total + 1
        if filter.enabled then
            stats.enabled = stats.enabled + 1
        end

        -- 统计操作类型
        for _, action in ipairs(filter.actions) do
            stats.by_action[action.type] = (stats.by_action[action.type] or 0) + 1
        end

        -- 统计条件字段
        for _, cond in ipairs(filter.conditions) do
            stats.by_condition_field[cond.field] = (stats.by_condition_field[cond.field] or 0) + 1
        end
    end

    return stats
end

return M

-- 导出操作常量
M.ACTIONS = ACTIONS
