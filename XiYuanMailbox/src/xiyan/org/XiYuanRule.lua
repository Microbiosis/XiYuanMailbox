--[[
XiYuanRule - 邮件规则定义

汐源邮箱 - 潮汐之源，连接无限

定义规则的结构、条件和动作。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local setmetatable = setmetatable
local XiYuanRule = {}
XiYuanRule.__index = XiYuanRule
XiYuanRule.__name = "XiYuanRule"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 条件字段
XiYuanRule.FIELD = {
    FROM = "from",
    TO = "to",
    CC = "cc",
    BCC = "bcc",
    SUBJECT = "subject",
    BODY = "body",
    BODY_PLAIN = "body_plain",
    BODY_HTML = "body_html",
    DATE = "date",
    DATE_RECEIVED = "date_received",
    SIZE = "size",
    HAS_ATTACHMENT = "has_attachment",
    ATTACHMENT_COUNT = "attachment_count",
    ATTACHMENT_NAMES = "attachment_names",
    FLAGS = "flags",
    PRIORITY = "priority",
    LABEL = "label",
    FOLDER = "folder",
    HEADER = "header",
}

--- 条件操作符
XiYuanRule.OPERATOR = {
    -- 字符串操作符
    CONTAINS = "contains",
    NOT_CONTAINS = "not_contains",
    EQUALS = "equals",
    NOT_EQUALS = "not_equals",
    STARTS_WITH = "starts_with",
    ENDS_WITH = "ends_with",
    MATCHES_REGEX = "matches_regex",
    NOT_MATCHES_REGEX = "not_matches_regex",

    -- 数值操作符
    GREATER_THAN = "gt",
    LESS_THAN = "lt",
    GREATER_EQUAL = "gte",
    LESS_EQUAL = "lte",
    BETWEEN = "between",

    -- 列表操作符
    IN_LIST = "in_list",
    NOT_IN_LIST = "not_in_list",
    IS_IN_LIST = "is_in_list",

    -- 布尔操作符
    IS_TRUE = "is_true",
    IS_FALSE = "is_false",

    -- 特殊操作符
    EXISTS = "exists",
    NOT_EXISTS = "not_exists",
}

--- 动作类型
XiYuanRule.ACTION = {
    -- 移动/复制
    MOVE_TO_FOLDER = "move_to_folder",
    COPY_TO_FOLDER = "copy_to_folder",

    -- 标记
    MARK_READ = "mark_read",
    MARK_UNREAD = "mark_unread",
    MARK_FLAGGED = "mark_flagged",
    MARK_UNFLAGGED = "mark_unflagged",
    MARK_PRIORITY = "mark_priority",
    MARK_NORMAL_PRIORITY = "mark_normal_priority",

    -- 标签
    ADD_LABEL = "add_label",
    REMOVE_LABEL = "remove_label",

    -- 存储
    ARCHIVE = "archive",
    MOVE_TO_TRASH = "move_to_trash",
    DELETE_PERMANENTLY = "delete_permanently",

    -- 转发/回复
    FORWARD = "forward",
    FORWARD_AS_ATTACHMENT = "forward_as_attachment",
    AUTO_REPLY = "auto_reply",
    TEMPLATE_REPLY = "template_reply",

    -- 其他
    PLAY_SOUND = "play_sound",
    SHOW_NOTIFICATION = "show_notification",
    STOP_PROCESSING = "stop_processing",
    EXECUTE_SCRIPT = "execute_script",
    SET_VAR = "set_var",
}

--- 逻辑操作符
XiYuanRule.LOGIC = {
    ALL = "all",
    ANY = "any",
    NONE = "none",
    NOT_ALL = "not_all",
}

--- 规则状态
XiYuanRule.STATUS = {
    ENABLED = "enabled",
    DISABLED = "disabled",
    ARCHIVED = "archived",
}

--- 规则类型
XiYuanRule.TYPE = {
    INBOX = "inbox",
    SENT = "sent",
    DRAFT = "draft",
    SPAM = "spam",
    FOLDER = "folder",
    SCHEDULED = "scheduled",
}

--- 优先级
XiYuanRule.PRIORITY = {
    LOWEST = 1,
    LOW = 2,
    NORMAL = 5,
    HIGH = 8,
    HIGHEST = 10,
}

--- 默认配置
XiYuanRule.DEFAULTS = {
    status = XiYuanRule.STATUS.ENABLED,
    priority = XiYuanRule.PRIORITY.NORMAL,
    logic = XiYuanRule.LOGIC.ALL,
    stop_on_match = true,
    track_stats = true,
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class RuleCondition
---@field field string 字段名
---@field operator string 操作符
---@field value any 比较值
---@field header? string 头部名称（仅 HEADER 字段）

---@class RuleAction
---@field type string 动作类型
---@field params? table 动作参数
---@field delay? number 延迟执行秒数
---@field condition? RuleCondition 条件执行

---@class XiYuanRule
---@field _id string 规则 ID
---@field _name string 规则名称
---@field _name_en string 英文名称
---@field _description string 规则描述
---@field _type string 规则类型
---@field _status string 规则状态
---@field _priority number 优先级
---@field _logic string 逻辑操作符
---@field _conditions RuleCondition[] 条件列表
---@field _actions RuleAction[] 动作列表
---@field _folders string[] 适用的文件夹
---@field _tags string[] 关联的标签
---@field _stop_on_match boolean 匹配后停止
---@field _track_stats boolean 统计跟踪
---@field _created_at number 创建时间
---@field _updated_at number 更新时间
---@field _last_run_at number 最后运行时间
---@field _run_count number 运行次数
---@field _match_count number 匹配次数

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建规则实例 @en Create new instance
-- @tparam[opt] table options 配置 @en Create new instance
-- @treturn XiYuanRule 规则实例 @en Create new instance
--- 初始化规则 @en Initialize rule
function XiYuanRule.new(options)
    local self = setmetatable({}, XiYuanRule)

    options = options or {}

    self._id = options.id or XiYuanRule:_generate_id()
    self._name = options.name or XiYuanRule.DEFAULTS.name or "新建规则"
    self._name_en = options.name_en or ""
    self._description = options.description or ""
    self._type = options.type or XiYuanRule.TYPE.INBOX
    self._status = options.status or XiYuanRule.DEFAULTS.status
    self._priority = options.priority or XiYuanRule.DEFAULTS.priority
    self._logic = options.logic or XiYuanRule.DEFAULTS.logic
    self._conditions = options.conditions or {}
    self._actions = options.actions or {}
    self._folders = options.folders or {}
    self._tags = options.tags or {}
    self._stop_on_match = options.stop_on_match ~= false
    self._track_stats = options.track_stats ~= false
    self._created_at = options.created_at or os.time()
    self._updated_at = options.updated_at or os.time()
    self._last_run_at = options.last_run_at or 0
    self._run_count = options.run_count or 0
    self._match_count = options.match_count or 0

    return self
end

--- 从内置模板创建规则
-- @tparam string template 模板名称
-- @tparam[opt] table params 参数
-- @treturn XiYuanRule 规则实例
--- function XiYuanRule.from template @en Function XiYuanRule.from template
function XiYuanRule.from_template(template, params)
    local templates = XiYuanRule.TEMPLATES
    local t = templates[template]

    if not t then
        return nil, "Unknown template: " .. template
    end

    params = params or {}

    return XiYuanRule.new({
        name = params.name or t.name,
        name_en = params.name_en or t.name_en,
        description = params.description or t.description,
        type = params.type or t.type,
        conditions = t.conditions,
        actions = t.actions,
    })
end

--- 从另一个规则复制
-- @tparam XiYuanRule other 源规则
-- @tparam[opt] table overrides 覆盖属性
-- @treturn XiYuanRule 新规则实例
function XiYuanRule.from_copy(other, overrides)
    if getmetatable(other) ~= XiYuanRule then
        return nil, "Source must be XiYuanRule"
    end

    local options = {
        name = (overrides and overrides.name) or (other:get_name() .. " (副本)"),
        name_en = other:get_name_en(),
        description = other:get_description(),
        type = other:get_type(),
        status = XiYuanRule.STATUS.DISABLED,
        priority = other:get_priority(),
        logic = other:get_logic(),
        conditions = other:get_conditions(),
        actions = other:get_actions(),
        folders = other:get_folders(),
        tags = other:get_tags(),
        stop_on_match = other:is_stop_on_match(),
        track_stats = other:is_track_stats(),
    }

    if overrides then
        for k, v in pairs(overrides) do
            if k ~= "id" then
                options[k] = v
            end
        end
    end

    return XiYuanRule.new(options)
end

------------------------------------------------------------------------------
-- ID 生成
------------------------------------------------------------------------------

local _id_counter = 0

function XiYuanRule:_generate_id()
    _id_counter = _id_counter + 1
    return string.format("rule_%d_%d", os.time(), _id_counter)
end

------------------------------------------------------------------------------
-- 属性访问
------------------------------------------------------------------------------

--- get name @en Get name
function XiYuanRule:get_id() return self._id end
--- get description @en Get description
function XiYuanRule:get_name() return self._name end
--- get status @en Get status
function XiYuanRule:get_name_en() return self._name_en end
--- get logic @en Get logic
function XiYuanRule:get_description() return self._description end
--- get actions @en Get actions
function XiYuanRule:get_type() return self._type end
--- get tags @en Get tags
function XiYuanRule:get_status() return self._status end
--- get updated at @en Get updated at
function XiYuanRule:get_priority() return self._priority end
--- get run count @en Get run count
function XiYuanRule:get_logic() return self._logic end
function XiYuanRule:get_conditions() return self._conditions end
--- is enabled @en Is enabled
function XiYuanRule:get_actions() return self._actions end
--- is stop on match @en Is stop on match
function XiYuanRule:get_folders() return self._folders end
function XiYuanRule:get_tags() return self._tags end
--- get match rate @en Get match rate
function XiYuanRule:get_created_at() return self._created_at end
function XiYuanRule:get_updated_at() return self._updated_at end
function XiYuanRule:get_last_run_at() return self._last_run_at end
function XiYuanRule:get_run_count() return self._run_count end
function XiYuanRule:get_match_count() return self._match_count end

function XiYuanRule:is_enabled() return self._status == XiYuanRule.STATUS.ENABLED end
function XiYuanRule:is_disabled() return self._status == XiYuanRule.STATUS.DISABLED end
function XiYuanRule:is_stop_on_match() return self._stop_on_match end
function XiYuanRule:is_track_stats() return self._track_stats end

function XiYuanRule:get_match_rate()
    if self._run_count == 0 then
        return 0
    end
    return self._match_count / self._run_count
end

------------------------------------------------------------------------------
-- 属性设置
------------------------------------------------------------------------------

function XiYuanRule:set_name(name)
    if not name or name == "" then
        return false, "Name cannot be empty"
    end
    self._name = name
    self._updated_at = os.time()
    return true
end

--- set type @en Set type
function XiYuanRule:set_name_en(name_en)
    self._name_en = name_en or ""
    self._updated_at = os.time()
    return true
end

function XiYuanRule:set_description(description)
    self._description = description or ""
    self._updated_at = os.time()
    return true
end

function XiYuanRule:set_type(rule_type)
    if not XiYuanRule.TYPE[rule_type:upper()] then
        return false, "Invalid rule type"
    end
    self._type = rule_type
    self._updated_at = os.time()
    return true
end

--- disable @en Disable
function XiYuanRule:set_status(status)
    if not XiYuanRule.STATUS[status:upper()] then
        return false, "Invalid status"
    end
    self._status = status
    self._updated_at = os.time()
    return true
end

function XiYuanRule:enable()
    return self:set_status(XiYuanRule.STATUS.ENABLED)
end

function XiYuanRule:disable()
    return self:set_status(XiYuanRule.STATUS.DISABLED)
end

function XiYuanRule:toggle()
    if self:is_enabled() then
        return self:disable()
    else
        return self:enable()
    end
end

function XiYuanRule:set_priority(priority)
    if priority < XiYuanRule.PRIORITY.LOWEST or priority > XiYuanRule.PRIORITY.HIGHEST then
        return false, "Invalid priority"
    end
    self._priority = priority
    self._updated_at = os.time()
    return true
end

function XiYuanRule:set_logic(logic)
    if not XiYuanRule.LOGIC[logic:upper()] then
        return false, "Invalid logic"
    end
    self._logic = logic
    self._updated_at = os.time()
    return true
end

function XiYuanRule:set_stop_on_match(stop)
    self._stop_on_match = stop
    self._updated_at = os.time()
    return true
end

function XiYuanRule:set_track_stats(track)
    self._track_stats = track
    return true
end

------------------------------------------------------------------------------
-- 条件管理
------------------------------------------------------------------------------

--- 添加条件
-- @tparam RuleCondition condition 条件
-- @treturn boolean 是否成功
--- 添加条件 @en Add condition
function XiYuanRule:add_condition(condition)
    if not XiYuanRule:validate_condition(condition) then
        return false, "Invalid condition"
    end
    table.insert(self._conditions, condition)
    self._updated_at = os.time()
    return true
end

--- 移除条件
-- @tparam number index 索引
-- @treturn boolean 是否成功
function XiYuanRule:remove_condition(index)
    if index < 1 or index > #self._conditions then
        return false, "Invalid index"
    end
    table.remove(self._conditions, index)
    self._updated_at = os.time()
    return true
end

--- 清空条件
function XiYuanRule:clear_conditions()
    self._conditions = {}
    self._updated_at = os.time()
end

--- 设置条件
-- @tparam RuleCondition[] conditions 条件列表
function XiYuanRule:set_conditions(conditions)
    for _, condition in ipairs(conditions) do
        if not XiYuanRule:validate_condition(condition) then
            return false, "Invalid condition at index " .. _
                (type(condition) == "table" and tostring(condition.field) or tostring(condition))
        end
    end
    self._conditions = conditions
    self._updated_at = os.time()
    return true
end

--- 验证条件
-- @tparam RuleCondition condition 条件
-- @treturn boolean 是否有效
function XiYuanRule:validate_condition(condition)
    if type(condition) ~= "table" then
        return false
    end

    if not condition.field or not condition.operator then
        return false
    end

    -- 检查字段
    if not XiYuanRule.FIELD[condition.field:upper()] and condition.field ~= "header" then
        return false
    end

    -- 检查操作符
    if not XiYuanRule.OPERATOR[condition.operator:upper()] then
        return false
    end

    -- 检查值
    if condition.operator ~= XiYuanRule.OPERATOR.EXISTS and
       condition.operator ~= XiYuanRule.OPERATOR.NOT_EXISTS and
       condition.operator ~= XiYuanRule.OPERATOR.IS_TRUE and
       condition.operator ~= XiYuanRule.OPERATOR.IS_FALSE then
        if condition.value == nil then
            return false
        end
    end

    return true
end

------------------------------------------------------------------------------
-- 动作管理
------------------------------------------------------------------------------

--- 添加动作
-- @tparam RuleAction action 动作
-- @treturn boolean 是否成功
--- 添加动作 @en Add action
function XiYuanRule:add_action(action)
    if not XiYuanRule:validate_action(action) then
        return false, "Invalid action"
    end
    table.insert(self._actions, action)
    self._updated_at = os.time()
    return true
end

--- 移除动作
-- @tparam number index 索引
-- @treturn boolean 是否成功
function XiYuanRule:remove_action(index)
    if index < 1 or index > #self._actions then
        return false, "Invalid index"
    end
    table.remove(self._actions, index)
    self._updated_at = os.time()
    return true
end

--- 清空动作
function XiYuanRule:clear_actions()
    self._actions = {}
    self._updated_at = os.time()
end

--- 设置动作
-- @tparam RuleAction[] actions 动作列表
--- validate action @en Validate action
function XiYuanRule:set_actions(actions)
    for i, action in ipairs(actions) do
        if not XiYuanRule:validate_action(action) then
            return false, "Invalid action at index " .. i
        end
    end
    self._actions = actions
    self._updated_at = os.time()
    return true
end

--- 验证动作
-- @tparam RuleAction action 动作
-- @treturn boolean 是否有效
function XiYuanRule:validate_action(action)
    if type(action) ~= "table" then
        return false
    end

    if not action.type or not XiYuanRule.ACTION[action.type:upper()] then
        return false
    end

    return true
end

------------------------------------------------------------------------------
-- 文件夹和标签管理
------------------------------------------------------------------------------

function XiYuanRule:add_folder(folder)
    for _, f in ipairs(self._folders) do
        if f == folder then
            return false
        end
    end
    table.insert(self._folders, folder)
    self._updated_at = os.time()
    return true
end

function XiYuanRule:remove_folder(folder)
    for i, f in ipairs(self._folders) do
        if f == folder then
            table.remove(self._folders, i)
            self._updated_at = os.time()
            return true
        end
    end
    return false
end

function XiYuanRule:set_folders(folders)
    self._folders = folders or {}
    self._updated_at = os.time()
    return true
end

function XiYuanRule:add_tag(tag_id)
    for _, t in ipairs(self._tags) do
        if t == tag_id then
            return false
        end
    end
    table.insert(self._tags, tag_id)
    self._updated_at = os.time()
    return true
end

function XiYuanRule:remove_tag(tag_id)
    for i, t in ipairs(self._tags) do
        if t == tag_id then
            table.remove(self._tags, i)
            self._updated_at = os.time()
            return true
        end
    end
    return false
end

--- record match @en Record match
function XiYuanRule:set_tags(tags)
    self._tags = tags or {}
    self._updated_at = os.time()
    return true
end

------------------------------------------------------------------------------
-- 统计更新
------------------------------------------------------------------------------

function XiYuanRule:record_run()
    self._run_count = self._run_count + 1
    self._last_run_at = os.time()
end

function XiYuanRule:record_match()
    self._match_count = self._match_count + 1
end

function XiYuanRule:reset_stats()
    self._run_count = 0
    self._match_count = 0
    self._last_run_at = 0
end

------------------------------------------------------------------------------ @en Serialize
-- 序列化 @en Serialize
------------------------------------------------------------------------------ @en Serialize

function XiYuanRule:serialize()
    return {
        id = self._id,
        name = self._name,
        name_en = self._name_en,
        description = self._description,
        type = self._type,
        status = self._status,
        priority = self._priority,
        logic = self._logic,
        conditions = self._conditions,
        actions = self._actions,
        folders = self._folders,
        tags = self._tags,
        stop_on_match = self._stop_on_match,
        track_stats = self._track_stats,
        created_at = self._created_at,
        updated_at = self._updated_at,
        last_run_at = self._last_run_at,
        run_count = self._run_count,
        match_count = self._match_count,
    }
end

function XiYuanRule.deserialize(data)
    if type(data) ~= "table" then
        return nil, "Invalid data"
    end
    return XiYuanRule.new(data)
end

------------------------------------------------------------------------------ @en Check equality
-- 比较 @en Check equality
------------------------------------------------------------------------------ @en Check equality

function XiYuanRule:equals(other)
    if getmetatable(other) ~= XiYuanRule then
        return false
    end
    return self._id == other._id
end

------------------------------------------------------------------------------
-- 模板定义
------------------------------------------------------------------------------

XiYuanRule.TEMPLATES = {
    -- 来自重要联系人的邮件
    important = {
        name = "来自重要联系人的邮件",
        name_en = "From Important Contacts",
        description = "自动标记来自重要联系人的邮件",
        type = XiYuanRule.TYPE.INBOX,
        conditions = {
            { field = "from", operator = XiYuanRule.OPERATOR.IN_LIST, value = "important_contacts" }
        },
        actions = {
            { type = XiYuanRule.ACTION.MARK_FLAGGED },
            { type = XiYuanRule.ACTION.SHOW_NOTIFICATION }
        }
    },

    -- 自动归档订阅邮件
    newsletter = {
        name = "归档订阅邮件",
        name_en = "Archive Newsletters",
        description = "自动归档 newsletter 类邮件",
        type = XiYuanRule.TYPE.INBOX,
        conditions = {
            { field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "newsletter" }
        },
        actions = {
            { type = XiYuanRule.ACTION.MARK_READ },
            { type = XiYuanRule.ACTION.MOVE_TO_FOLDER, params = { folder = "Newsletter" } }
        }
    },

    -- 标记大邮件
    large_attachment = {
        name = "标记大邮件",
        name_en = "Mark Large Attachments",
        description = "标记超过 10MB 的邮件",
        type = XiYuanRule.TYPE.INBOX,
        conditions = {
            { field = "size", operator = XiYuanRule.OPERATOR.GREATER_THAN, value = 10 * 1024 * 1024 }
        },
        actions = {
            { type = XiYuanRule.ACTION.ADD_LABEL, params = { label = "large_attachment" } }
        }
    },

    -- 紧急邮件提醒
    urgent = {
        name = "紧急邮件提醒",
        name_en = "Urgent Email Alert",
        description = "包含紧急标记的邮件发送通知",
        type = XiYuanRule.TYPE.INBOX,
        conditions = {
            { field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "[URGENT]" }
        },
        actions = {
            { type = XiYuanRule.ACTION.SHOW_NOTIFICATION },
            { type = XiYuanRule.ACTION.PLAY_SOUND }
        }
    },

    -- 自动回复
    auto_reply = {
        name = "度假自动回复",
        name_en = "Vacation Auto Reply",
        description = "度假期间自动回复",
        type = XiYuanRule.TYPE.INBOX,
        conditions = {
            { field = "from", operator = XiYuanRule.OPERATOR.NOT_EQUALS, value = "" }
        },
        actions = {
            { type = XiYuanRule.ACTION.TEMPLATE_REPLY, params = {
                template = "vacation_reply",
                subject = "Re: {{subject}}"
            }}
        }
    },
}

------------------------------------------------------------------------------
-- 帮助函数
------------------------------------------------------------------------------

--- 获取所有可用的字段
function XiYuanRule.get_fields()
    local fields = {}
    for k in pairs(XiYuanRule.FIELD) do
        table.insert(fields, k:lower())
    end
    return fields
end

--- 获取字段可用的操作符
function XiYuanRule.get_operators_for_field(field)
    local field_upper = field:upper()

    -- 数值字段
    if field_upper == "SIZE" or field_upper == "ATTACHMENT_COUNT" then
        return {"gt", "lt", "gte", "lte", "between", "equals", "not_equals"}

    -- 日期字段
    elseif field_upper == "DATE" or field_upper == "DATE_RECEIVED" then
        return {"gt", "lt", "gte", "lte", "between", "equals", "not_equals"}

    -- 布尔字段
    elseif field_upper == "HAS_ATTACHMENT" or field_upper == "FLAGS" then
        return{"is_true", "is_false", "contains", "not_contains"}

    -- 列表字段
    elseif field_upper == "FROM" or field_upper == "TO" or field_upper == "CC" or field_upper == "LABEL" then
        return {"contains", "not_contains", "equals", "not_equals", "in_list", "not_in_list", "matches_regex", "not_matches_regex"}

    -- 文本字段
    else
        return {"contains", "not_contains", "equals", "not_equals", "starts_with", "ends_with", "matches_regex", "not_matches_regex"}
    end
end

--- 获取所有可用的动作类型
function XiYuanRule.get_action_types()
    local actions = {}
    for k in pairs(XiYuanRule.ACTION) do
        table.insert(actions, k:lower())
    end
    return actions
end

--- 创建简单条件
function XiYuanRule.create_condition(field, operator, value)
    return {
        field = field,
        operator = operator,
        value = value
    }
end

--- 创建简单动作
function XiYuanRule.create_action(action_type, params)
    return {
        type = action_type,
        params = params
    }
end

return XiYuanRule
