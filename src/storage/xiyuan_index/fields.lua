---
--- 汐源邮箱索引系统 - 字段定义
--- 邮件索引字段的元数据定义
---

local xiyuan_index_fields = {}
local _M = xiyuan_index_fields

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Index Fields"

-- ============================================
-- 字段类型
-- ============================================

_M.FIELD_TYPES = {
    STRING = "string",       -- 字符串
    NUMBER = "number",       -- 数字
    DATE = "date",           -- 日期时间
    BOOLEAN = "boolean",     -- 布尔值
    TEXT = "text",           -- 长文本（可分词）
    LIST = "list",           -- 列表
    EMAIL = "email",         -- 邮箱地址
    FOLDER = "folder",       -- 文件夹路径
}

-- ============================================
-- 字段定义
-- ============================================

_M.MAIL_FIELDS = {
    uid = {
        name = "UID",
        type = _M.FIELD_TYPES.STRING,
        description = "邮件唯一标识符",
        indexed = true,
        stored = true,
        sortable = true,
        searchable = true,
    },

    message_id = {
        name = "Message-ID",
        type = _M.FIELD_TYPES.STRING,
        description = "RFC 5322 Message-ID",
        indexed = true,
        stored = true,
        searchable = true,
    },

    subject = {
        name = "Subject",
        type = _M.FIELD_TYPES.TEXT,
        description = "邮件主题",
        indexed = true,
        stored = true,
        sortable = true,
        searchable = true,
        boost = 2.0,  -- 搜索权重
    },

    from = {
        name = "From",
        type = _M.FIELD_TYPES.EMAIL,
        description = "发件人",
        indexed = true,
        stored = true,
        sortable = true,
        searchable = true,
        boost = 1.5,
    },

    to = {
        name = "To",
        type = _M.FIELD_TYPES.EMAIL,
        description = "收件人",
        indexed = true,
        stored = true,
        searchable = true,
        multi_value = true,
    },

    cc = {
        name = "Cc",
        type = _M.FIELD_TYPES.EMAIL,
        description = "抄送",
        indexed = true,
        stored = true,
        searchable = true,
        multi_value = true,
    },

    bcc = {
        name = "Bcc",
        type = _M.FIELD_TYPES.EMAIL,
        description = "密送",
        indexed = true,
        stored = true,
        searchable = true,
        multi_value = true,
        private = true,  -- 敏感字段
    },

    date = {
        name = "Date",
        type = _M.FIELD_TYPES.DATE,
        description = "邮件日期",
        indexed = true,
        stored = true,
        sortable = true,
        searchable = true,
    },

    folder = {
        name = "Folder",
        type = _M.FIELD_TYPES.FOLDER,
        description = "邮件所在文件夹",
        indexed = true,
        stored = true,
        sortable = true,
        searchable = true,
    },

    flags = {
        name = "Flags",
        type = _M.FIELD_TYPES.STRING,
        description = "邮件标志 (SEEN/FLAGGED/DRAFT/etc)",
        indexed = true,
        stored = true,
        searchable = true,
        multi_value = true,
    },

    size = {
        name = "Size",
        type = _M.FIELD_TYPES.NUMBER,
        description = "邮件大小（字节）",
        indexed = true,
        stored = true,
        sortable = true,
        searchable = true,
    },

    has_attachment = {
        name = "Has Attachment",
        type = _M.FIELD_TYPES.BOOLEAN,
        description = "是否有附件",
        indexed = true,
        stored = true,
        searchable = true,
    },

    attachment_count = {
        name = "Attachment Count",
        type = _M.FIELD_TYPES.NUMBER,
        description = "附件数量",
        indexed = true,
        stored = true,
        sortable = true,
    },

    content_type = {
        name = "Content-Type",
        type = _M.FIELD_TYPES.STRING,
        description = "MIME Content-Type",
        indexed = true,
        stored = true,
        searchable = true,
    },

    charset = {
        name = "Charset",
        type = _M.FIELD_TYPES.STRING,
        description = "字符编码",
        indexed = true,
        stored = true,
        searchable = true,
    },

    body = {
        name = "Body",
        type = _M.FIELD_TYPES.TEXT,
        description = "邮件正文",
        indexed = true,
        stored = false,  -- 不存储完整正文，节省空间
        searchable = true,
    },

    body_plain = {
        name = "Body Plain",
        type = _M.FIELD_TYPES.TEXT,
        description = "纯文本正文",
        indexed = true,
        stored = false,
        searchable = true,
    },

    body_html = {
        name = "Body HTML",
        type = _M.FIELD_TYPES.TEXT,
        description = "HTML 正文",
        indexed = true,
        stored = false,
        searchable = true,
    },

    references = {
        name = "References",
        type = _M.FIELD_TYPES.STRING,
        description = "In-Reply-To 和 References",
        indexed = true,
        stored = true,
        searchable = true,
        multi_value = true,
    },

    in_reply_to = {
        name = "In-Reply-To",
        type = _M.FIELD_TYPES.STRING,
        description = "回复的 Message-ID",
        indexed = true,
        stored = true,
        searchable = true,
    },

    thread_id = {
        name = "Thread-ID",
        type = _M.FIELD_TYPES.STRING,
        description = "会话线程 ID",
        indexed = true,
        stored = true,
        sortable = true,
        searchable = true,
    },

    priority = {
        name = "Priority",
        type = _M.FIELD_TYPES.STRING,
        description = "邮件优先级 (1-5)",
        indexed = true,
        stored = true,
        sortable = true,
        searchable = true,
    },

    labels = {
        name = "Labels",
        type = _M.FIELD_TYPES.STRING,
        description = "用户标签",
        indexed = true,
        stored = true,
        searchable = true,
        multi_value = true,
    },

    synced_at = {
        name = "Synced At",
        type = _M.FIELD_TYPES.DATE,
        description = "同步时间",
        indexed = true,
        stored = true,
        sortable = true,
    },

    created_at = {
        name = "Created At",
        type = _M.FIELD_TYPES.DATE,
        description = "创建时间",
        indexed = true,
        stored = true,
        sortable = true,
    },

    modified_at = {
        name = "Modified At",
        type = _M.FIELD_TYPES.DATE,
        description = "修改时间",
        indexed = true,
        stored = true,
        sortable = true,
    },
}

-- ============================================
-- 字段操作
-- ============================================

--- 获取字段定义
function _M.get_field(name)
    return _M.MAIL_FIELDS[name]
end

--- 检查字段是否存在
function _M.has_field(name)
    return _M.MAIL_FIELDS[name] ~= nil
end

--- 获取所有字段
function _M.get_all_fields()
    return _M.MAIL_FIELDS
end

--- 获取可排序字段
function _M.get_sortable_fields()
    local sortable = {}
    for name, field in pairs(_M.MAIL_FIELDS) do
        if field.sortable then
            sortable[name] = field
        end
    end
    return sortable
end

--- 获取可搜索字段
function _M.get_searchable_fields()
    local searchable = {}
    for name, field in pairs(_M.MAIL_FIELDS) do
        if field.searchable then
            searchable[name] = field
        end
    end
    return searchable
end

--- 获取多值字段
function _M.get_multi_value_fields()
    local multi = {}
    for name, field in pairs(_M.MAIL_FIELDS) do
        if field.multi_value then
            table.insert(multi, name)
        end
    end
    return multi
end

--- 获取存储字段
function _M.get_stored_fields()
    local stored = {}
    for name, field in pairs(_M.MAIL_FIELDS) do
        if field.stored then
            table.insert(stored, name)
        end
    end
    return stored
end

-- ============================================
-- 字段验证
-- ============================================

--- 验证字段值类型
function _M.validate_field(name, value)
    local field = _M.MAIL_FIELDS[name]
    if not field then
        return false, "Unknown field: " .. name
    end

    local expected_type = field.type
    local actual_type = type(value)

    -- 处理 nil
    if value == nil then
        return true  -- 允许 nil
    end

    -- 处理列表类型
    if expected_type == _M.FIELD_TYPES.LIST or field.multi_value then
        if actual_type ~= "table" then
            return false, string.format(
                "Field %s expects table, got %s",
                name, actual_type
            )
        end
        return true
    end

    -- 处理邮箱类型
    if expected_type == _M.FIELD_TYPES.EMAIL then
        if actual_type ~= "string" then
            return false, string.format(
                "Field %s expects string, got %s",
                name, actual_type
            )
        end
        -- 基本邮箱格式验证
        if not value:match("[^@]+@[^@]+") then
            return false, "Invalid email format: " .. value
        end
        return true
    end

    -- 处理日期类型
    if expected_type == _M.FIELD_TYPES.DATE then
        if actual_type == "number" then
            return true  -- 时间戳
        end
        if actual_type == "string" then
            return true  -- 字符串日期
        end
        return false, string.format(
            "Field %s expects number or string, got %s",
            name, actual_type
        )
    end

    -- 处理布尔类型
    if expected_type == _M.FIELD_TYPES.BOOLEAN then
        if actual_type ~= "boolean" then
            return false, string.format(
                "Field %s expects boolean, got %s",
                name, actual_type
            )
        end
        return true
    end

    -- 处理数字类型
    if expected_type == _M.FIELD_TYPES.NUMBER then
        if actual_type ~= "number" then
            return false, string.format(
                "Field %s expects number, got %s",
                name, actual_type
            )
        end
        return true
    end

    -- 字符串和文本类型
    if expected_type == _M.FIELD_TYPES.STRING or
       expected_type == _M.FIELD_TYPES.TEXT or
       expected_type == _M.FIELD_TYPES.FOLDER then
        if actual_type ~= "string" then
            return false, string.format(
                "Field %s expects string, got %s",
                name, actual_type
            )
        end
        return true
    end

    return true
end

-- ============================================
-- 字段转换
-- ============================================

--- 转换为索引格式
function _M.to_index_value(name, value)
    local field = _M.MAIL_FIELDS[name]
    if not field then
        return value
    end

    -- 日期转换为时间戳
    if field.type == _M.FIELD_TYPES.DATE then
        if type(value) == "string" then
            local xiyuan_time = require("xiyuan.xiyuan_utils").time
            return xiyuan_time.time(value) or value
        end
    end

    -- 邮箱转小写
    if field.type == _M.FIELD_TYPES.EMAIL then
        if type(value) == "string" then
            return value:lower()
        end
    end

    return value
end

--- 从索引格式转换回来
function _M.from_index_value(name, value)
    local field = _M.MAIL_FIELDS[name]
    if not field then
        return value
    end

    -- 日期格式化
    if field.type == _M.FIELD_TYPES.DATE then
        if type(value) == "number" then
            local xiyuan_time = require("xiyuan.xiyuan_utils").time
            return xiyuan_time.format(value)
        end
    end

    return value
end

-- ============================================
-- 搜索语法糖
-- ============================================

--- 常用搜索快捷方式
_M.QUICK_SEARCH = {
    unread = "flags!/S",
    starred = "flags/F",
    has_attachment = "has_attachment/true",
    from_me = "from/me@",
    to_me = "to/me@",
    this_week = "date/[now-7d TO now]",
    this_month = "date/[now-30d TO now]",
    large = "size/>1M",
    today = "date/[today TO now]",
    yesterday = "date/[yesterday TO today]",
}

--- 执行快捷搜索
function _M.quick_search(query)
    return _M.QUICK_SEARCH[query] or query
end

-- ============================================
-- 别名
-- ============================================

_M.FIELD_ALIASES = {
    -- 发件人
    sender = "from",
    ["from address"] = "from",
    ["sender address"] = "from",

    -- 主题
    topic = "subject",
    title = "subject",

    -- 日期
    ["sent date"] = "date",
    ["received date"] = "date",
    time = "date",

    -- 文件夹
    mailbox = "folder",
    directory = "folder",

    -- 正文
    content = "body",
    text = "body",

    -- 大小
    length = "size",
    bytes = "size",

    -- 附件
    attachments = "has_attachment",
    ["attachment count"] = "attachment_count",
}

--- 解析字段别名
function _M.resolve_alias(field_name)
    return _M.FIELD_ALIASES[field_name] or field_name
end

return _M
