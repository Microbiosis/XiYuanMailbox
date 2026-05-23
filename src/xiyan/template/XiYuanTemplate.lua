--[[
XiYuanTemplate.lua - XiYuan Mailbox 邮件模板

汐源邮箱 - 潮汐之源，连接无限

邮件模板数据模型和基础操作。
]]

local XiYuanPaths = require("xiyan.core.XiYuanPaths")
local XiYuanStrings = require("xiyan.core.XiYuanStrings")

local function in_array(arr, value, case_insensitive)
    if not arr then return false end
    for _, v in ipairs(arr) do
        if case_insensitive and type(v) == "string" and type(value) == "string" then
            if v:lower() == value:lower() then return true end
        elseif v == value then
            return true
        end
    end
    return false
end

local XiYuanTemplate = {}
XiYuanTemplate.__index = XiYuanTemplate

-- 模板类型
XiYuanTemplate.TYPE = {
    REPLY = "reply",           -- 回复模板
    FORWARD = "forward",      -- 转发模板
    NEW = "new",              -- 新邮件模板
    AUTO_REPLY = "auto_reply", -- 自动回复
    NOTIFICATION = "notification", -- 通知模板
    CUSTOM = "custom",         -- 自定义模板
}

-- 模板状态
XiYuanTemplate.STATUS = {
    DRAFT = "draft",
    ACTIVE = "active",
    ARCHIVED = "archived",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建模板实例 @en Create new instance
-- @tparam table data 模板数据 @en Create new instance
-- @treturn XiYuanTemplate 模板实例 @en Create new instance
--- 创建模板实例 @en Create template instance
function XiYuanTemplate.new(data)
    local self = setmetatable({}, XiYuanTemplate)

    data = data or {}

    -- 基本信息
    self._id = data.id or XiYuanStrings.uuid()
    self._name = data.name or ""
    self._description = data.description or ""
    self._type = data.type or XiYuanTemplate.TYPE.CUSTOM
    self._category = data.category or "general"

    -- 内容
    self._subject = data.subject or ""
    self._body = data.body or ""
    self._html_body = data.html_body

    -- 变量定义
    self._variables = data.variables or {}

    -- 设置
    self._status = data.status or XiYuanTemplate.STATUS.DRAFT
    self._is_default = data.is_default or false
    self._tags = data.tags or {}

    -- 元数据
    self._created_at = data.created_at or os.time()
    self._updated_at = data.updated_at or os.time()
    self._created_by = data.created_by
    self._usage_count = data.usage_count or 0

    return self
end

------------------------------------------------------------------------------
-- 属性访问
------------------------------------------------------------------------------

--- 获取模板 ID
-- @treturn string 模板 ID
--- 获取模板 ID @en Get template ID
function XiYuanTemplate:get_id()
    return self._id
end

--- 获取模板名称
-- @treturn string 模板名称
--- 获取模板名称 @en Get template name
function XiYuanTemplate:get_name()
    return self._name
end

--- 设置模板名称
-- @tparam string name 名称
--- 设置模板名称 @en Set template name
function XiYuanTemplate:set_name(name)
    self._name = name
    self._updated_at = os.time()
end

--- 获取模板类型 @en Get error type
-- @treturn string 模板类型 @en Get error type
--- 获取模板类型 @en Get template type
function XiYuanTemplate:get_type()
    return self._type
end

--- 获取分类
-- @treturn string 分类
--- 获取分类 @en Get category
function XiYuanTemplate:get_category()
    return self._category
end

--- 设置分类
-- @tparam string category 分类
--- 设置分类 @en Set category
function XiYuanTemplate:set_category(category)
    self._category = category
    self._updated_at = os.time()
end

--- 获取描述 @en Get description
-- @treturn string 描述 @en Get description
--- 获取描述 @en Get description
function XiYuanTemplate:get_description()
    return self._description
end

--- 设置描述
-- @tparam string description 描述
--- 设置描述 @en Set description
function XiYuanTemplate:set_description(description)
    self._description = description
    self._updated_at = os.time()
end

--- 获取主题模板
-- @treturn string 主题模板
--- 获取主题 @en Get subject
function XiYuanTemplate:get_subject()
    return self._subject
end

--- 设置主题模板
-- @tparam string subject 主题模板
--- 设置主题 @en Set subject
function XiYuanTemplate:set_subject(subject)
    self._subject = subject
    self._updated_at = os.time()
end

--- 获取正文模板
-- @treturn string 正文模板
--- 获取正文 @en Get body
function XiYuanTemplate:get_body()
    return self._body
end

--- 设置正文模板
-- @tparam string body 正文模板
--- 设置正文 @en Set body
function XiYuanTemplate:set_body(body)
    self._body = body
    self._updated_at = os.time()
end

--- 获取 HTML 正文模板
-- @treturn string|nil HTML 正文模板
--- 获取 HTML 正文 @en Get HTML body
function XiYuanTemplate:get_html_body()
    return self._html_body
end

--- 设置 HTML 正文模板
-- @tparam string html_body HTML 正文模板
--- 设置 HTML 正文 @en Set HTML body
function XiYuanTemplate:set_html_body(html_body)
    self._html_body = html_body
    self._updated_at = os.time()
end

--- 获取变量列表
-- @treturn table 变量列表
--- 获取变量列表 @en Get variables
function XiYuanTemplate:get_variables()
    return self._variables
end

--- 添加变量
-- @tparam string name 变量名
-- @tparam string default_value 默认值
-- @tparam string description 描述
--- 添加变量 @en Add variable
function XiYuanTemplate:add_variable(name, default_value, description)
    table.insert(self._variables, {
        name = name,
        default = default_value,
        description = description,
    })
    self._updated_at = os.time()
end

--- 移除变量
-- @tparam string name 变量名
--- 移除变量 @en Remove variable
function XiYuanTemplate:remove_variable(name)
    for i, v in ipairs(self._variables) do
        if v.name == name then
            table.remove(self._variables, i)
            break
        end
    end
    self._updated_at = os.time()
end

--- 获取状态
-- @treturn string 状态
--- 获取状态 @en Get status
function XiYuanTemplate:get_status()
    return self._status
end

--- 设置状态
-- @tparam string status 状态
--- 设置状态 @en Set status
function XiYuanTemplate:set_status(status)
    self._status = status
    self._updated_at = os.time()
end

--- 是否默认模板
-- @treturn boolean 是否默认
--- is default @en Is default
function XiYuanTemplate:is_default()
    return self._is_default
end

--- 设置为默认模板
-- @tparam boolean is_default 是否默认
function XiYuanTemplate:set_default(is_default)
    self._is_default = is_default
    self._updated_at = os.time()
end

--- 获取标签
-- @treturn table 标签列表
function XiYuanTemplate:get_tags()
    return self._tags
end

--- 添加标签
-- @tparam string tag 标签
function XiYuanTemplate:add_tag(tag)
    if not in_array(tag, self._tags) then
        table.insert(self._tags, tag)
        self._updated_at = os.time()
    end
end

--- 移除标签
-- @tparam string tag 标签
function XiYuanTemplate:remove_tag(tag)
    for i, t in ipairs(self._tags) do
        if t == tag then
            table.remove(self._tags, i)
            break
        end
    end
    self._updated_at = os.time()
end

--- 获取创建时间
-- @treturn number 创建时间戳
function XiYuanTemplate:get_created_at()
    return self._created_at
end

--- 获取更新时间
-- @treturn number 更新时间戳
function XiYuanTemplate:get_updated_at()
    return self._updated_at
end

--- 获取使用次数
-- @treturn number 使用次数
function XiYuanTemplate:get_usage_count()
    return self._usage_count
end

--- 增加使用次数
function XiYuanTemplate:increment_usage()
    self._usage_count = self._usage_count + 1
end

------------------------------------------------------------------------------
-- 序列化
------------------------------------------------------------------------------

--- 转换为表
-- @treturn table 数据表
function XiYuanTemplate:to_table()
    return {
        id = self._id,
        name = self._name,
        description = self._description,
        type = self._type,
        category = self._category,
        subject = self._subject,
        body = self._body,
        html_body = self._html_body,
        variables = self._variables,
        status = self._status,
        is_default = self._is_default,
        tags = self._tags,
        created_at = self._created_at,
        updated_at = self._updated_at,
        created_by = self._created_by,
        usage_count = self._usage_count,
    }
end

--- 从表创建
-- @tparam table data 数据表
-- @treturn XiYuanTemplate 模板实例
function XiYuanTemplate.from_table(data)
    return XiYuanTemplate.new(data)
end

--- 获取元数据
-- @treturn table 元数据
function XiYuanTemplate:get_metadata()
    return {
        id = self._id,
        name = self._name,
        type = self._type,
        category = self._category,
        status = self._status,
        is_default = self._is_default,
        tags = self._tags,
        created_at = self._created_at,
        updated_at = self._updated_at,
        created_by = self._created_by,
        usage_count = self._usage_count,
    }
end

--- 标记为收藏
function XiYuanTemplate:mark_favorite()
    self._is_favorite = true
    self._updated_at = os.time()
end

--- 取消收藏
function XiYuanTemplate:unmark_favorite()
    self._is_favorite = false
    self._updated_at = os.time()
end

--- 检查是否收藏
-- @treturn boolean 是否收藏
function XiYuanTemplate:is_favorite()
    return self._is_favorite == true
end

--- 设置变量
-- @tparam table variables 变量表
function XiYuanTemplate:set_variables(variables)
    self._variables = variables or {}
    self._updated_at = os.time()
end

--- 检查是否有标签
-- @tparam string tag 标签
-- @treturn boolean 是否包含标签
function XiYuanTemplate:has_tag(tag)
    return in_array(self._tags, tag)
end

--- 转换为 TOML 格式
-- @treturn string TOML 字符串
function XiYuanTemplate:to_toml()
    local lines = {}

    -- 元数据
    lines[#lines + 1] = "[template]"
    lines[#lines + 1] = 'id = "' .. self._id .. '"'
    lines[#lines + 1] = 'name = "' .. self._name .. '"'
    if self._description ~= "" then
        lines[#lines + 1] = 'description = "' .. self._description .. '"'
    end
    lines[#lines + 1] = 'type = "' .. self._type .. '"'
    lines[#lines + 1] = 'category = "' .. self._category .. '"'
    lines[#lines + 1] = 'status = "' .. self._status .. '"'
    lines[#lines + 1] = 'is_default = ' .. tostring(self._is_default)
    lines[#lines + 1] = ""

    -- 变量
    if #self._variables > 0 then
        lines[#lines + 1] = "[template.variables]"
        for _, v in ipairs(self._variables) do
            lines[#lines + 1] = '[[template.variables]]'
            lines[#lines + 1] = 'name = "' .. v.name .. '"'
            if v.default then
                lines[#lines + 1] = 'default = "' .. v.default .. '"'
            end
            if v.description then
                lines[#lines + 1] = 'description = "' .. v.description .. '"'
            end
        end
        lines[#lines + 1] = ""
    end

    -- 标签
    if #self._tags > 0 then
        lines[#lines + 1] = "[template.tags]"
        lines[#lines + 1] = 'names = ["' .. table.concat(self._tags, '", "') .. '"]'
        lines[#lines + 1] = ""
    end

    -- 内容
    lines[#lines + 1] = "[template.content]"
    lines[#lines + 1] = 'subject = """' .. self._subject .. '"""'
    lines[#lines + 1] = 'body = """' .. self._body .. '"""'
    if self._html_body then
        lines[#lines + 1] = 'html_body = """' .. self._html_body .. '"""'
    end

    return table.concat(lines, "\n")
end

--- 从 TOML 格式解析 (简化实现)
-- @tparam string toml TOML 字符串
-- @treturn XiYuanTemplate|nil, string 模板实例和错误信息
function XiYuanTemplate.from_toml(toml)
    local data = {}

    -- 简单解析 (实际应使用 TOML 解析器)
    data.id = toml:match('id%s*=%s*"(.-)"') or XiYuanStrings.uuid()
    data.name = toml:match('name%s*=%s*"(.-)"') or "Untitled"
    data.description = toml:match('description%s*=%s*"(.-)"') or ""
    data.type = toml:match('type%s*=%s*"(.-)"') or "custom"
    data.category = toml:match('category%s*=%s*"(.-)"') or "general"
    data.status = toml:match('status%s*=%s*"(.-)"') or "draft"
    data.is_default = toml:match('is_default%s*=%s*(%a+)') == "true"

    -- 解析内容
    local content_start = toml:find("%[template%.content%]")
    if content_start then
        local content_section = toml:sub(content_start + #"[template.content]" + 1)
        data.subject = content_section:match('subject%s*=%s*"""(.-)"""') or
                       content_section:match('subject%s*=%s*"(.-)"') or ""
        data.body = content_section:match('body%s*=%s*"""(.-)"""') or
                    content_section:match('body%s*=%s*"(.-)"') or ""
        data.html_body = content_section:match('html_body%s*=%s*"""(.-)"""') or
                         content_section:match('html_body%s*=%s*"(.-)"')
    end

    return XiYuanTemplate.new(data)
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 复制模板
-- @tparam string new_id 新ID（可选）
-- @treturn XiYuanTemplate 复制的模板
function XiYuanTemplate:clone(new_id)
    local data = self:to_table()
    if new_id then
        data.id = new_id
    else
        data.id = XiYuanStrings.uuid()
    end
    -- 保持原始名称
    data.created_at = os.time()
    data.updated_at = os.time()
    data.usage_count = 0
    data.is_default = false

    return XiYuanTemplate.new(data)
end

--- 获取模板大小
-- @treturn number 大小 (字符数)
function XiYuanTemplate:get_size()
    return #self._subject + #self._body + (#self._html_body or 0)
end

--- 预览模板 (不替换变量) @en Preview
-- @treturn table 预览内容
function XiYuanTemplate:preview()
    return {
        subject = self._subject,
        body = self._body,
        html_body = self._html_body,
        variables = self._variables,
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTemplate
