--[[
XiYuanSmartFolder.lua - 智能文件夹模块

汐源邮箱 - 潮汐之源，连接无限

智能文件夹：根据预定义条件自动收集和管理邮件。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table
local string = string
local os = os

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanSmartFolder - 智能文件夹
-- @type XiYuanSmartFolder
local XiYuanSmartFolder = {}
XiYuanSmartFolder.__index = XiYuanSmartFolder
XiYuanSmartFolder.__name = "XiYuanSmartFolder"

------------------------------------------------------------------------------
-- 内置智能文件夹类型
------------------------------------------------------------------------------

XiYuanSmartFolder.TYPE = {
    ALL_MAIL = "all_mail",
    UNREAD = "unread",
    STARRED = "starred",
    FLAGGED = "flagged",
    ATTACHMENTS = "attachments",
    LARGE_MESSAGES = "large_messages",
    LAST_7_DAYS = "last_7_days",
    LAST_30_DAYS = "last_30_days",
    CUSTOM = "custom",
}

XiYuanSmartFolder.BUILT_IN_FOLDERS = {
    [XiYuanSmartFolder.TYPE.ALL_MAIL] = {
        id = "all",
        name = "所有邮件",
        name_en = "All Mail",
        icon = "inbox",
        color = "#2196F3",
    },
    [XiYuanSmartFolder.TYPE.UNREAD] = {
        id = "unread",
        name = "未读邮件",
        name_en = "Unread",
        icon = "mark_email_unread",
        color = "#F44336",
    },
    [XiYuanSmartFolder.TYPE.STARRED] = {
        id = "starred",
        name = "星标邮件",
        name_en = "Starred",
        icon = "star",
        color = "#FFC107",
    },
    [XiYuanSmartFolder.TYPE.FLAGGED] = {
        id = "flagged",
        name = "已标记",
        name_en = "Flagged",
        icon = "flag",
        color = "#FF9800",
    },
    [XiYuanSmartFolder.TYPE.ATTACHMENTS] = {
        id = "attachments",
        name = "有附件",
        name_en = "With Attachments",
        icon = "attach_file",
        color = "#9C27B0",
    },
    [XiYuanSmartFolder.TYPE.LARGE_MESSAGES] = {
        id = "large",
        name = "大邮件",
        name_en = "Large Messages",
        icon = "file_present",
        color = "#607D8B",
    },
    [XiYuanSmartFolder.TYPE.LAST_7_DAYS] = {
        id = "week",
        name = "最近一周",
        name_en = "Last 7 Days",
        icon = "date_range",
        color = "#4CAF50",
    },
    [XiYuanSmartFolder.TYPE.LAST_30_DAYS] = {
        id = "month",
        name = "最近一月",
        name_en = "Last 30 Days",
        icon = "calendar_month",
        color = "#3F51B5",
    },
}

------------------------------------------------------------------------------
-- 条件操作符
------------------------------------------------------------------------------

XiYuanSmartFolder.OPERATOR = {
    -- 字符串操作符
    CONTAINS = "contains",
    NOT_CONTAINS = "not_contains",
    EQUALS = "equals",
    NOT_EQUALS = "not_equals",
    STARTS_WITH = "starts_with",
    ENDS_WITH = "ends_with",
    MATCHES_REGEX = "matches_regex",

    -- 数字操作符
    GREATER_THAN = "greater_than",
    LESS_THAN = "less_than",
    GREATER_EQUAL = "greater_equal",
    LESS_EQUAL = "less_equal",
    BETWEEN = "between",

    -- 日期操作符
    WITHIN_DAYS = "within_days",
    BEFORE_DATE = "before_date",
    AFTER_DATE = "after_date",

    -- 集合操作符
    IN_LIST = "in_list",
    NOT_IN_LIST = "not_in_list",
    HAS_ATTACHMENT = "has_attachment",
    NO_ATTACHMENT = "no_attachment",

    -- 标志操作符
    IS_READ = "is_read",
    IS_UNREAD = "is_unread",
    IS_STARRED = "is_starred",
    IS_FLAGGED = "is_flagged",
}

------------------------------------------------------------------------------
-- 条件字段
------------------------------------------------------------------------------

XiYuanSmartFolder.FIELD = {
    FROM = "from",
    TO = "to",
    CC = "cc",
    BCC = "bcc",
    SUBJECT = "subject",
    BODY = "body",
    DATE = "date",
    SIZE = "size",
    HAS_ATTACHMENT = "has_attachment",
    IS_READ = "is_read",
    IS_STARRED = "is_starred",
    IS_FLAGGED = "is_flagged",
    FOLDER = "folder",
    LABEL = "label",
    RECIPIENT = "recipient",
}

------------------------------------------------------------------------------
-- 逻辑操作符
------------------------------------------------------------------------------

XiYuanSmartFolder.LOGIC = {
    AND = "and",
    OR = "or",
    NOT = "not",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建智能文件夹实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanSmartFolder 智能文件夹实例 @en Create new instance
--- function XiYuanSmartFolder.new @en Function XiYuanSmartFolder.new
function XiYuanSmartFolder.new(options)
    local self = setmetatable({}, XiYuanSmartFolder)

    options = options or {}

    -- 配置
    self._options = {
        id = options.id or self:_generate_id(),
        name = options.name or "新建智能文件夹",
        name_en = options.name_en or "New Smart Folder",
        icon = options.icon or "folder",
        color = options.color or "#9E9E9E",
        folder_type = options.folder_type or XiYuanSmartFolder.TYPE.CUSTOM,
        conditions = options.conditions or {},
        condition_logic = options.condition_logic or XiYuanSmartFolder.LOGIC.AND,
        is_system = options.is_system or false,
        is_visible = options.is_visible ~= false,
        sort_by = options.sort_by or "date",
        sort_order = options.sort_order or "desc",
        max_results = options.max_results or 0, -- 0 表示不限制
    }

    -- 内置文件夹配置
    if options.folder_type and XiYuanSmartFolder.BUILT_IN_FOLDERS[options.folder_type] then
        local built_in = XiYuanSmartFolder.BUILT_IN_FOLDERS[options.folder_type]
        self._options.id = built_in.id
        self._options.name = built_in.name
        self._options.name_en = built_in.name_en
        self._options.icon = built_in.icon
        self._options.color = built_in.color
        self._options.is_system = true
        self._options.conditions = self:_get_built_in_conditions(options.folder_type)
    end

    -- 状态
    self._mail_count = 0
    self._unread_count = 0
    self._last_update = nil

    return self
end

--- 从内置类型创建
function XiYuanSmartFolder.from_type(folder_type)
    return XiYuanSmartFolder.new({
        folder_type = folder_type,
    })
end

------------------------------------------------------------------------------
-- 条件管理
------------------------------------------------------------------------------

--- 获取内置文件夹的条件
function XiYuanSmartFolder:_get_built_in_conditions(folder_type)
    local now = os.time()

    if folder_type == XiYuanSmartFolder.TYPE.ALL_MAIL then
        return {} -- 无条件，返回所有邮件
    elseif folder_type == XiYuanSmartFolder.TYPE.UNREAD then
        return {
            { field = XiYuanSmartFolder.FIELD.IS_READ, operator = XiYuanSmartFolder.OPERATOR.IS_UNREAD }
        }
    elseif folder_type == XiYuanSmartFolder.TYPE.STARRED then
        return {
            { field = XiYuanSmartFolder.FIELD.IS_STARRED, operator = XiYuanSmartFolder.OPERATOR.IS_STARRED }
        }
    elseif folder_type == XiYuanSmartFolder.TYPE.FLAGGED then
        return {
            { field = XiYuanSmartFolder.FIELD.IS_FLAGGED, operator = XiYuanSmartFolder.OPERATOR.IS_FLAGGED }
        }
    elseif folder_type == XiYuanSmartFolder.TYPE.ATTACHMENTS then
        return {
            { field = XiYuanSmartFolder.FIELD.HAS_ATTACHMENT, operator = XiYuanSmartFolder.OPERATOR.HAS_ATTACHMENT }
        }
    elseif folder_type == XiYuanSmartFolder.TYPE.LARGE_MESSAGES then
        return {
            { field = XiYuanSmartFolder.FIELD.SIZE, operator = XiYuanSmartFolder.OPERATOR.GREATER_THAN, value = 5 * 1024 * 1024 } -- 5MB
        }
    elseif folder_type == XiYuanSmartFolder.TYPE.LAST_7_DAYS then
        local seven_days_ago = now - (7 * 24 * 60 * 60)
        return {
            { field = XiYuanSmartFolder.FIELD.DATE, operator = XiYuanSmartFolder.OPERATOR.AFTER_DATE, value = seven_days_ago }
        }
    elseif folder_type == XiYuanSmartFolder.TYPE.LAST_30_DAYS then
        local thirty_days_ago = now - (30 * 24 * 60 * 60)
        return {
            { field = XiYuanSmartFolder.FIELD.DATE, operator = XiYuanSmartFolder.OPERATOR.AFTER_DATE, value = thirty_days_ago }
        }
    end

    return {}
end

--- 添加条件
-- @tparam table condition 条件
function XiYuanSmartFolder:add_condition(condition)
    table.insert(self._options.conditions, condition)
end

--- 移除条件
-- @tparam number index 条件索引
function XiYuanSmartFolder:remove_condition(index)
    if index >= 1 and index <= #self._options.conditions then
        table.remove(self._options.conditions, index)
    end
end

--- 清空条件
function XiYuanSmartFolder:clear_conditions()
    self._options.conditions = {}
end

--- 设置条件逻辑
-- @tparam string logic 逻辑操作符 (and/or)
function XiYuanSmartFolder:set_condition_logic(logic)
    if logic == XiYuanSmartFolder.LOGIC.AND or logic == XiYuanSmartFolder.LOGIC.OR then
        self._options.condition_logic = logic
    end
end

--- 获取条件
-- @treturn table 条件列表
function XiYuanSmartFolder:get_conditions()
    return self._options.conditions
end

------------------------------------------------------------------------------
-- 条件匹配
------------------------------------------------------------------------------

--- 评估单个条件
-- @tparam table condition 条件
-- @tparam table mail 邮件对象
-- @treturn boolean 是否匹配
function XiYuanSmartFolder:evaluate_condition(condition, mail)
    local field = condition.field
    local operator = condition.operator
    local value = condition.value
    local values = condition.values -- 用于 IN_LIST 等操作符

    -- 获取字段值
    local field_value = self:_get_field_value(mail, field)

    -- 根据操作符评估
    if operator == XiYuanSmartFolder.OPERATOR.CONTAINS then
        return type(field_value) == "string" and field_value:lower():find(value:lower(), 1, true) ~= nil
    elseif operator == XiYuanSmartFolder.OPERATOR.NOT_CONTAINS then
        return type(field_value) == "string" and field_value:lower():find(value:lower(), 1, true) == nil
    elseif operator == XiYuanSmartFolder.OPERATOR.EQUALS then
        return self:_compare_equal(field_value, value)
    elseif operator == XiYuanSmartFolder.OPERATOR.NOT_EQUALS then
        return not self:_compare_equal(field_value, value)
    elseif operator == XiYuanSmartFolder.OPERATOR.STARTS_WITH then
        return type(field_value) == "string" and field_value:lower():sub(1, #value) == value:lower()
    elseif operator == XiYuanSmartFolder.OPERATOR.ENDS_WITH then
        return type(field_value) == "string" and field_value:lower():sub(-#value) == value:lower()
    elseif operator == XiYuanSmartFolder.OPERATOR.MATCHES_REGEX then
        local ok, result = pcall(string.match, field_value, value)
        return ok and result ~= nil
    elseif operator == XiYuanSmartFolder.OPERATOR.GREATER_THAN then
        return tonumber(field_value) ~= nil and tonumber(field_value) > tonumber(value)
    elseif operator == XiYuanSmartFolder.OPERATOR.LESS_THAN then
        return tonumber(field_value) ~= nil and tonumber(field_value) < tonumber(value)
    elseif operator == XiYuanSmartFolder.OPERATOR.GREATER_EQUAL then
        return tonumber(field_value) ~= nil and tonumber(field_value) >= tonumber(value)
    elseif operator == XiYuanSmartFolder.OPERATOR.LESS_EQUAL then
        return tonumber(field_value) ~= nil and tonumber(field_value) <= tonumber(value)
    elseif operator == XiYuanSmartFolder.OPERATOR.BETWEEN then
        if tonumber(field_value) and values and #values >= 2 then
            return tonumber(field_value) >= tonumber(values[1]) and tonumber(field_value) <= tonumber(values[2])
        end
        return false
    elseif operator == XiYuanSmartFolder.OPERATOR.WITHIN_DAYS then
        if field == XiYuanSmartFolder.FIELD.DATE and tonumber(field_value) then
            local days_ago = (os.time() - tonumber(field_value)) / (24 * 60 * 60)
            return days_ago <= tonumber(value)
        end
        return false
    elseif operator == XiYuanSmartFolder.OPERATOR.BEFORE_DATE then
        return tonumber(field_value) ~= nil and tonumber(field_value) < tonumber(value)
    elseif operator == XiYuanSmartFolder.OPERATOR.AFTER_DATE then
        return tonumber(field_value) ~= nil and tonumber(field_value) > tonumber(value)
    elseif operator == XiYuanSmartFolder.OPERATOR.IN_LIST then
        return self:_in_list(field_value, values)
    elseif operator == XiYuanSmartFolder.OPERATOR.NOT_IN_LIST then
        return not self:_in_list(field_value, values)
    elseif operator == XiYuanSmartFolder.OPERATOR.HAS_ATTACHMENT then
        return field_value == true or (mail.attachments and #mail.attachments > 0)
    elseif operator == XiYuanSmartFolder.OPERATOR.NO_ATTACHMENT then
        return field_value == false or not mail.attachments or #mail.attachments == 0
    elseif operator == XiYuanSmartFolder.OPERATOR.IS_READ then
        return field_value == true or field_value == 1
    elseif operator == XiYuanSmartFolder.OPERATOR.IS_UNREAD then
        return field_value == false or field_value == 0
    elseif operator == XiYuanSmartFolder.OPERATOR.IS_STARRED then
        return field_value == true or field_value == 1
    elseif operator == XiYuanSmartFolder.OPERATOR.IS_FLAGGED then
        return field_value == true or field_value == 1
    end

    return false
end

--- 获取邮件字段值
function XiYuanSmartFolder:_get_field_value(mail, field)
    if field == XiYuanSmartFolder.FIELD.FROM then
        return mail.from or mail.from_address or mail.sender
    elseif field == XiYuanSmartFolder.FIELD.TO then
        return mail.to or mail.to_address
    elseif field == XiYuanSmartFolder.FIELD.CC then
        return mail.cc or mail.cc_address
    elseif field == XiYuanSmartFolder.FIELD.BCC then
        return mail.bcc or mail.bcc_address
    elseif field == XiYuanSmartFolder.FIELD.SUBJECT then
        return mail.subject
    elseif field == XiYuanSmartFolder.FIELD.BODY then
        return mail.body or mail.text or mail.html
    elseif field == XiYuanSmartFolder.FIELD.DATE then
        return mail.date or mail.timestamp or mail.time
    elseif field == XiYuanSmartFolder.FIELD.SIZE then
        return mail.size or mail.length or 0
    elseif field == XiYuanSmartFolder.FIELD.HAS_ATTACHMENT then
        return mail.has_attachment or (mail.attachments and #mail.attachments > 0)
    elseif field == XiYuanSmartFolder.FIELD.IS_READ then
        -- 使用显式检查以正确处理 false 值
        if mail.is_read ~= nil then return mail.is_read end
        if mail.read ~= nil then return mail.read end
        if mail.seen ~= nil then return mail.seen end
        return nil
    elseif field == XiYuanSmartFolder.FIELD.IS_STARRED then
        if mail.is_starred ~= nil then return mail.is_starred end
        if mail.starred ~= nil then return mail.starred end
        if mail.flagged ~= nil then return mail.flagged end
        return nil
    elseif field == XiYuanSmartFolder.FIELD.IS_FLAGGED then
        if mail.is_flagged ~= nil then return mail.is_flagged end
        if mail.flagged ~= nil then return mail.flagged end
        if mail.important ~= nil then return mail.important end
        return nil
    elseif field == XiYuanSmartFolder.FIELD.FOLDER then
        return mail.folder or mail.mailbox
    elseif field == XiYuanSmartFolder.FIELD.LABEL then
        return mail.label or mail.label_name or mail.tags
    elseif field == XiYuanSmartFolder.FIELD.RECIPIENT then
        return mail.to or mail.cc or mail.bcc
    end
    return nil
end

--- 比较是否相等（支持模糊匹配）
function XiYuanSmartFolder:_compare_equal(field_value, value)
    if field_value == nil then
        return false
    end

    -- 邮箱地址模糊匹配
    if type(field_value) == "string" and type(value) == "string" then
        local fv_lower = field_value:lower()
        local v_lower = value:lower()
        -- 完整匹配或域名匹配
        return fv_lower == v_lower or
               fv_lower:match("<" .. v_lower .. ">") or
               fv_lower:match(v_lower .. "@") or
               fv_lower:match("@" .. v_lower)
    end

    return field_value == value
end

--- 检查值是否在列表中
function XiYuanSmartFolder:_in_list(field_value, values)
    if not values or type(values) ~= "table" then
        return false
    end

    if type(field_value) == "string" then
        local fv_lower = field_value:lower()
        for _, v in ipairs(values) do
            local v_lower = (type(v) == "string" and v:lower() or tostring(v):lower())
            if fv_lower == v_lower or fv_lower:match("<" .. v_lower .. ">") then
                return true
            end
        end
    elseif type(field_value) == "table" then
        for _, fv in ipairs(field_value) do
            for _, v in ipairs(values) do
                if tostring(fv):lower() == tostring(v):lower() then
                    return true
                end
            end
        end
    else
        for _, v in ipairs(values) do
            if field_value == v then
                return true
            end
        end
    end

    return false
end

--- 评估所有条件
-- @tparam table mail 邮件对象
-- @treturn boolean 是否匹配
function XiYuanSmartFolder:evaluate(mail)
    local conditions = self._options.conditions

    -- 无条件匹配所有
    if #conditions == 0 then
        return true
    end

    if self._options.condition_logic == XiYuanSmartFolder.LOGIC.AND then
        -- AND: 所有条件都必须匹配
        for _, condition in ipairs(conditions) do
            if not self:evaluate_condition(condition, mail) then
                return false
            end
        end
        return true
    else
        -- OR: 任意条件匹配即可
        for _, condition in ipairs(conditions) do
            if self:evaluate_condition(condition, mail) then
                return true
            end
        end
        return false
    end
end

------------------------------------------------------------------------------
-- 邮件列表管理
------------------------------------------------------------------------------

--- 过滤邮件列表
-- @tparam table mails 邮件列表
-- @treturn table 符合条件的邮件
function XiYuanSmartFolder:filter(mails)
    local result = {}

    for _, mail in ipairs(mails) do
        if self:evaluate(mail) then
            table.insert(result, mail)

            -- 检查最大结果数
            if self._options.max_results > 0 and #result >= self._options.max_results then
                break
            end
        end
    end

    return result
end

--- 更新统计
-- @tparam table mails 邮件列表
function XiYuanSmartFolder:update_stats(mails)
    local filtered = self:filter(mails)
    self._mail_count = #filtered

    local unread = 0
    for _, mail in ipairs(filtered) do
        local is_read = mail.is_read or mail.read or mail.seen
        if not is_read then
            unread = unread + 1
        end
    end
    self._unread_count = unread
    self._last_update = os.time()
end

--- 获取邮件数量
-- @treturn number 邮件数量
function XiYuanSmartFolder:get_mail_count()
    return self._mail_count
end

--- 获取未读数量
-- @treturn number 未读数量
function XiYuanSmartFolder:get_unread_count()
    return self._unread_count
end

------------------------------------------------------------------------------
-- 属性访问
------------------------------------------------------------------------------

--- 获取 ID
function XiYuanSmartFolder:get_id()
    return self._options.id
end

--- 获取名称
function XiYuanSmartFolder:get_name()
    return self._options.name
end

--- 获取英文名称
function XiYuanSmartFolder:get_name_en()
    return self._options.name_en
end

--- 获取文件夹类型
function XiYuanSmartFolder:get_folder_type()
    return self._options.folder_type
end

--- 检查是否是系统文件夹
function XiYuanSmartFolder:is_system()
    return self._options.is_system
end

--- 检查是否可见
function XiYuanSmartFolder:is_visible()
    return self._options.is_visible
end

--- 设置可见性
function XiYuanSmartFolder:set_visible(visible)
    self._options.is_visible = visible
end

--- 获取图标
function XiYuanSmartFolder:get_icon()
    return self._options.icon
end

--- 获取颜色
function XiYuanSmartFolder:get_color()
    return self._options.color
end

--- 获取排序配置
function XiYuanSmartFolder:get_sort_config()
    return {
        sort_by = self._options.sort_by,
        sort_order = self._options.sort_order,
    }
end

--- 设置排序配置
function XiYuanSmartFolder:set_sort_config(config)
    if config.sort_by then
        self._options.sort_by = config.sort_by
    end
    if config.sort_order then
        self._options.sort_order = config.sort_order
    end
end

--- 获取序列化数据 @en Serialize
function XiYuanSmartFolder:serialize()
    return {
        id = self._options.id,
        name = self._options.name,
        name_en = self._options.name_en,
        icon = self._options.icon,
        color = self._options.color,
        folder_type = self._options.folder_type,
        conditions = self._options.conditions,
        condition_logic = self._options.condition_logic,
        is_system = self._options.is_system,
        is_visible = self._options.is_visible,
        sort_by = self._options.sort_by,
        sort_order = self._options.sort_order,
        max_results = self._options.max_results,
        mail_count = self._mail_count,
        unread_count = self._unread_count,
        last_update = self._last_update,
    }
end

--- 从序列化数据创建 @en Deserialize
function XiYuanSmartFolder.deserialize(data)
    return XiYuanSmartFolder.new(data)
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

--- 生成唯一 ID
function XiYuanSmartFolder:_generate_id()
    return "smart_" .. os.time() .. "_" .. math.random(1000, 9999)
end

--- 获取所有内置文件夹
function XiYuanSmartFolder.get_built_in_folders()
    local folders = {}
    for folder_type, config in pairs(XiYuanSmartFolder.BUILT_IN_FOLDERS) do
        local folder = XiYuanSmartFolder.new({
            folder_type = folder_type,
        })
        table.insert(folders, folder)
    end
    return folders
end

--- 获取所有可用的条件字段
function XiYuanSmartFolder.get_available_fields()
    return {
        { value = XiYuanSmartFolder.FIELD.FROM, name = "发件人" },
        { value = XiYuanSmartFolder.FIELD.TO, name = "收件人" },
        { value = XiYuanSmartFolder.FIELD.CC, name = "抄送" },
        { value = XiYuanSmartFolder.FIELD.SUBJECT, name = "主题" },
        { value = XiYuanSmartFolder.FIELD.BODY, name = "正文" },
        { value = XiYuanSmartFolder.FIELD.DATE, name = "日期" },
        { value = XiYuanSmartFolder.FIELD.SIZE, name = "大小" },
        { value = XiYuanSmartFolder.FIELD.HAS_ATTACHMENT, name = "附件" },
        { value = XiYuanSmartFolder.FIELD.IS_READ, name = "已读" },
        { value = XiYuanSmartFolder.FIELD.IS_STARRED, name = "星标" },
        { value = XiYuanSmartFolder.FIELD.IS_FLAGGED, name = "标记" },
        { value = XiYuanSmartFolder.FIELD.FOLDER, name = "文件夹" },
        { value = XiYuanSmartFolder.FIELD.LABEL, name = "标签" },
    }
end

--- 获取所有可用的操作符
function XiYuanSmartFolder.get_operators_for_field(field)
    local string_ops = {
        XiYuanSmartFolder.OPERATOR.CONTAINS,
        XiYuanSmartFolder.OPERATOR.NOT_CONTAINS,
        XiYuanSmartFolder.OPERATOR.EQUALS,
        XiYuanSmartFolder.OPERATOR.NOT_EQUALS,
        XiYuanSmartFolder.OPERATOR.STARTS_WITH,
        XiYuanSmartFolder.OPERATOR.ENDS_WITH,
        XiYuanSmartFolder.OPERATOR.MATCHES_REGEX,
    }

    local number_ops = {
        XiYuanSmartFolder.OPERATOR.GREATER_THAN,
        XiYuanSmartFolder.OPERATOR.LESS_THAN,
        XiYuanSmartFolder.OPERATOR.GREATER_EQUAL,
        XiYuanSmartFolder.OPERATOR.LESS_EQUAL,
        XiYuanSmartFolder.OPERATOR.BETWEEN,
    }

    local date_ops = {
        XiYuanSmartFolder.OPERATOR.WITHIN_DAYS,
        XiYuanSmartFolder.OPERATOR.BEFORE_DATE,
        XiYuanSmartFolder.OPERATOR.AFTER_DATE,
    }

    local boolean_ops = {
        XiYuanSmartFolder.OPERATOR.HAS_ATTACHMENT,
        XiYuanSmartFolder.OPERATOR.NO_ATTACHMENT,
        XiYuanSmartFolder.OPERATOR.IS_READ,
        XiYuanSmartFolder.OPERATOR.IS_UNREAD,
        XiYuanSmartFolder.OPERATOR.IS_STARRED,
        XiYuanSmartFolder.OPERATOR.IS_FLAGGED,
    }

    if field == XiYuanSmartFolder.FIELD.FROM or
       field == XiYuanSmartFolder.FIELD.TO or
       field == XiYuanSmartFolder.FIELD.CC or
       field == XiYuanSmartFolder.FIELD.BCC or
       field == XiYuanSmartFolder.FIELD.SUBJECT or
       field == XiYuanSmartFolder.FIELD.BODY or
       field == XiYuanSmartFolder.FIELD.FOLDER or
       field == XiYuanSmartFolder.FIELD.LABEL then
        return string_ops
    elseif field == XiYuanSmartFolder.FIELD.SIZE then
        return number_ops
    elseif field == XiYuanSmartFolder.FIELD.DATE then
        return date_ops
    elseif field == XiYuanSmartFolder.FIELD.HAS_ATTACHMENT or
           field == XiYuanSmartFolder.FIELD.IS_READ or
           field == XiYuanSmartFolder.FIELD.IS_STARRED or
           field == XiYuanSmartFolder.FIELD.IS_FLAGGED then
        return boolean_ops
    end

    return string_ops
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanSmartFolder
