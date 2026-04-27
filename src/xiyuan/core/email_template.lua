--[[
    Email Template Module - Template Management & Variable Substitution
    邮件模板模块 - 模板管理与变量替换
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides email template management including preset templates,
    custom template creation, variable substitution, template
    categorization, search, and import/export functionality.
    提供邮件模板管理，包括预设模板、自定义模板创建、
    变量替换、模板分类搜索和导入导出功能。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local ok, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok or not error_codes then
    -- Fallback when error_codes module not available
    -- 当error_codes模块不可用时的回退
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
end
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ then
    -- Fallback when logger module not available
    -- 当logger模块不可用时的回退
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
-- Template categories / 模板分类
local TemplateCategory = {
    GENERAL = "general",           -- General purpose / 通用
    BUSINESS = "business",          -- Business communication / 商务沟通
    PERSONAL = "personal",         -- Personal communication / 个人沟通
    SUPPORT = "support",           -- Customer support / 客户支持
    MARKETING = "marketing",       -- Marketing emails / 营销邮件
    NOTIFICATION = "notification"  -- System notifications / 系统通知
}
-- Template types / 模板类型
local TemplateType = {
    PLAIN = "plain",               -- Plain text / 纯文本
    HTML = "html",                 -- HTML format / HTML格式
    MULTIPART = "multipart"        -- Multi-part format / 多部分格式
}
-- Variable patterns for substitution / 替换变量模式
local VAR_PATTERN = "{{([^}]+)}}"
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    TemplateCategory = TemplateCategory,
    TemplateType = TemplateType
}
-- Default configuration / 默认配置
local default_config = {
    -- Storage path for templates / 模板存储路径
    storage_path = "./data/templates",
    -- Maximum template size in bytes / 最大模板大小（字节）
    max_template_size = 102400,
    -- Maximum number of templates / 最大模板数量
    max_templates = 500,
    -- Enable template version control / 启用模板版本控制
    enable_version_control = true,
    -- Maximum versions per template / 每个模板最大版本数
    max_versions = 10,
    -- Enable template analytics / 启用模板使用统计
    enable_analytics = true,
    -- Default variable prefix / 默认变量前缀
    variable_prefix = "{{",
    -- Default variable suffix / 默认变量后缀
    variable_suffix = "}}"
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
-- Template storage / 模板存储
local template_storage = {}
-- Template usage statistics / 模板使用统计
local usage_stats = {}
-- Built-in preset templates / 内置预设模板
local preset_templates = {
    -- General templates / 通用模板
    {
        id = "preset_greeting",
        name = "Standard Greeting",
        name_zh = "标准问候",
        category = TemplateCategory.GENERAL,
        type = TemplateType.PLAIN,
        subject = "Hello {{recipient_name}}",
        body = "Dear {{recipient_name}},\n\n{{content}}\n\nBest regards,\n{{sender_name}}",
        variables = {"recipient_name", "content", "sender_name"},
        description = "Standard greeting template",
        description_zh = "标准问候模板",
        is_preset = true
    },
    {
        id = "preset_thank_you",
        name = "Thank You",
        name_zh = "感谢信",
        category = TemplateCategory.GENERAL,
        type = TemplateType.PLAIN,
        subject = "Thank You for {{reason}}",
        body = "Dear {{recipient_name}},\n\n"
            .. "I wanted to express my sincere gratitude for {{reason}}. "
            .. "Your {{action}} has been greatly appreciated.\n\n"
            .. "{{additional_message}}\n\n"
            .. "With thanks,\n{{sender_name}}",
        variables = {"recipient_name", "reason", "action", "additional_message", "sender_name"},
        description = "Thank you template",
        description_zh = "感谢信模板",
        is_preset = true
    },
    -- Business templates / 商务模板
    {
        id = "preset_meeting_request",
        name = "Meeting Request",
        name_zh = "会议邀请",
        category = TemplateCategory.BUSINESS,
        type = TemplateType.PLAIN,
        subject = "Meeting Request: {{meeting_topic}}",
        body = "Dear {{recipient_name}},\n\n"
            .. "I would like to schedule a meeting to discuss {{meeting_topic}}.\n\n"
            .. "Proposed Details:\n"
            .. "- Date: {{meeting_date}}\n"
            .. "- Time: {{meeting_time}}\n"
            .. "- Duration: {{meeting_duration}}\n"
            .. "- Location/Link: {{meeting_location}}\n\n"
            .. "Please let me know if this works for you.\n\n"
            .. "Best regards,\n{{sender_name}}",
        variables = {
            "recipient_name", "meeting_topic", "meeting_date",
            "meeting_time", "meeting_duration", "meeting_location",
            "sender_name"
        },
        description = "Meeting request template",
        description_zh = "会议邀请模板",
        is_preset = true
    },
    {
        id = "preset_project_update",
        name = "Project Update",
        name_zh = "项目进度更新",
        category = TemplateCategory.BUSINESS,
        type = TemplateType.PLAIN,
        subject = "Project Update: {{project_name}}",
        body = "Team,\n\n"
            .. "Here is the weekly update for {{project_name}}:\n\n"
            .. "Progress: {{progress}}\n"
            .. "Completed Tasks: {{completed_tasks}}\n"
            .. "Pending Tasks: {{pending_tasks}}\n"
            .. "Blockers: {{blockers}}\n\n"
            .. "Next Steps: {{next_steps}}\n\n"
            .. "Regards,\n{{sender_name}}",
        variables = {
            "project_name", "progress", "completed_tasks",
            "pending_tasks", "blockers", "next_steps", "sender_name"
        },
        description = "Project update template",
        description_zh = "项目进度更新模板",
        is_preset = true
    },
    -- Support templates / 支持模板
    {
        id = "preset_ticket_received",
        name = "Support Ticket Received",
        name_zh = "工单已收到",
        category = TemplateCategory.SUPPORT,
        type = TemplateType.PLAIN,
        subject = "Support Ticket #{{ticket_id}} Received",
        body = "Dear {{customer_name}},\n\n"
            .. "Thank you for contacting our support team. "
            .. "Your ticket has been received and assigned number {{ticket_id}}.\n\n"
            .. "We will respond to your inquiry within {{response_time}}.\n\n"
            .. "Issue Summary: {{issue_summary}}\n\n"
            .. "Thank you for your patience.\n\n"
            .. "Best regards,\n"
            .. "{{agent_name}}\n"
            .. "{{company_name}} Support Team",
        variables = {"customer_name", "ticket_id", "response_time", "issue_summary", "agent_name", "company_name"},
        description = "Support ticket acknowledgment",
        description_zh = "支持工单确认",
        is_preset = true
    },
    {
        id = "preset_ticket_resolved",
        name = "Support Ticket Resolved",
        name_zh = "工单已解决",
        category = TemplateCategory.SUPPORT,
        type = TemplateType.PLAIN,
        subject = "Support Ticket #{{ticket_id}} Resolved",
        body = "Dear {{customer_name}},\n\n"
            .. "Great news! Your support ticket #{{ticket_id}} has been resolved.\n\n"
            .. "Resolution: {{resolution}}\n\n"
            .. "If you have any further questions, please don't hesitate to contact us.\n\n"
            .. "Thank you for your patience.\n\n"
            .. "Best regards,\n"
            .. "{{agent_name}}\n"
            .. "{{company_name}} Support Team",
        variables = {"customer_name", "ticket_id", "resolution", "agent_name", "company_name"},
        description = "Support ticket resolution",
        description_zh = "支持工单解决",
        is_preset = true
    },
    -- Notification templates / 通知模板
    {
        id = "preset_password_reset",
        name = "Password Reset",
        name_zh = "密码重置",
        category = TemplateCategory.NOTIFICATION,
        type = TemplateType.PLAIN,
        subject = "Password Reset Request",
        body = "Dear {{user_name}},\n\n"
            .. "We received a request to reset your password.\n\n"
            .. "Click the link below to reset your password:\n"
            .. "{{reset_link}}\n\n"
            .. "This link will expire in {{expiry_time}}.\n\n"
            .. "If you didn't request this, please ignore this email.\n\n"
            .. "Best regards,\n{{company_name}}",
        variables = {"user_name", "reset_link", "expiry_time", "company_name"},
        description = "Password reset notification",
        description_zh = "密码重置通知",
        is_preset = true
    },
    {
        id = "preset_welcome",
        name = "Welcome Email",
        name_zh = "欢迎邮件",
        category = TemplateCategory.NOTIFICATION,
        type = TemplateType.HTML,
        subject = "Welcome to {{company_name}}!",
        -- Use Lua multi-line string for better readability
        -- 使用Lua多行字符串提升可读性
        body = [[<html>
<head>
    <meta charset="UTF-8">
    <title>Welcome</title>
</head>
<body>
    <h1>Welcome, {{user_name}}!</h1>
    <p>Thank you for joining {{company_name}}.</p>
    <p>Here are some helpful resources to get you started:</p>
    <ul>{{resources}}</ul>
    <p>Best regards,<br/>{{company_name}} Team</p>
</body>
</html>]],
        variables = {"user_name", "company_name", "resources"},
        description = "Welcome email template",
        description_zh = "欢迎邮件模板",
        is_preset = true
    }
}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Generate unique template ID
    生成唯一模板ID
    @return string unique ID
]]
local function generate_id()
    local timestamp = os.time()
    local random = math.random(1000, 9999)
    return string.format("tpl_%d_%d", timestamp, random)
end
--[[
    Deep copy a table
    深拷贝表
    @param orig table original table
    @return table copied table
]]
local function deep_copy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[deep_copy(orig_key)] = deep_copy(orig_value)
        end
        setmetatable(copy, deep_copy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end
--[[
    Sanitize template ID
    清理模板ID
    @param id string template ID
    @return string sanitized ID
]]
local function sanitize_id(id)
    if type(id) ~= "string" then
        return nil
    end
    return id:gsub("[^%w%-_]", ""):sub(1, 64)
end
--[[
    Validate template structure
    验证模板结构
    @param template table template to validate
    @return boolean, string is valid, error message
]]
local function validate_template(template)
    if type(template) ~= "table" then
        return false, "Template must be a table"
    end

    if not template.name or type(template.name) ~= "string" then
        return false, "Template name is required"
    end

    if not template.body or type(template.body) ~= "string" then
        return false, "Template body is required"
    end

    if #template.body > config.max_template_size then
        return false, string.format("Template body exceeds maximum size of %d bytes", config.max_template_size)
    end

    return true, nil
end
-- ============================================================================
-- Variable Substitution Functions / 变量替换函数
-- ============================================================================
--[[
    Extract variables from template body
    从模板正文中提取变量
    @param template_body string template body text
    @return table list of variable names
]]
function _M.extract_variables(template_body)
    if type(template_body) ~= "string" then
        return {}
    end

    local variables = {}
    local var_map = {}

    for var_name in template_body:gmatch(VAR_PATTERN) do
        local trimmed = var_name:gsub("^%s+", ""):gsub("%s+$", "")
        if not var_map[trimmed] then
            var_map[trimmed] = true
            table.insert(variables, trimmed)
        end
    end

    return variables
end
--[[
    Substitute variables in template
    替换模板中的变量
    @param template table template with body
    @param variables table key-value pairs of variable values
    @return string, string rendered text, error message
]]
function _M.substitute(template, variables)
    if type(template) ~= "table" then
        return nil, "Invalid template"
    end

    local body = template.body or ""
    local subject = template.subject or ""
    local text = template.text or ""

    -- Substitute body
    -- 替换正文
    local function do_substitute(str)
        return str:gsub(VAR_PATTERN, function(match)
            local var_name = match:sub(3, -3):gsub("^%s+", ""):gsub("%s+$", "")
            local value = variables[var_name]
            if value ~= nil then
                return tostring(value)
            end
            return match  -- Keep original if not found / 找不到时保留原样
        end)
    end

    body = do_substitute(body)
    subject = do_substitute(subject)
    text = do_substitute(text)

    return {
        body = body,
        subject = subject,
        text = text
    }, nil
end
--[[
    Validate that all required variables are provided
    验证所有必需变量都已提供
    @param template table template
    @param variables table provided variables
    @return boolean, table is valid, missing variables
]]
function _M.validate_variables(template, variables)
    local required = _M.extract_variables(template.body .. (template.subject or "") .. (template.text or ""))
    local missing = {}

    for _, var_name in ipairs(required) do
        if variables[var_name] == nil then
            table.insert(missing, var_name)
        end
    end

    return #missing == 0, missing
end
-- ============================================================================
-- Template CRUD Operations / 模板增删改查操作
-- ============================================================================
--[[
    Initialize the template module
    初始化模板模块
    @param user_config table user configuration
    @return boolean success
]]
function _M.init(user_config)
    deep_copy(default_config)
    if user_config and type(user_config) == "table" then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end

    -- Initialize storage / 初始化存储
    template_storage = {}
    usage_stats = {}

    -- Load preset templates / 加载预设模板
    for _, preset in ipairs(preset_templates) do
        template_storage[preset.id] = deep_copy(preset)
    end

    logger.info("Email template module initialized")
    return true
end
--[[
    Create a new template
    创建新模板
    @param template_data table template data
    @return string, table template ID, error
]]
function _M.create(template_data)
    local template = deep_copy(template_data)

    -- Validate / 验证
    local is_valid, err = validate_template(template)
    if not is_valid then
        return nil, error_codes.new("VAL_001", err, {template_name = template.name})
    end

    -- Check max templates limit / 检查最大模板数限制
    local count = 0
    for _ in pairs(template_storage) do
        count = count + 1
    end
    if count >= config.max_templates then
        return nil, error_codes.new("VAL_002", "Maximum template limit reached", {limit = config.max_templates})
    end

    -- Generate ID if not provided / 如果未提供则生成ID
    if not template.id then
        template.id = generate_id()
    else
        template.id = sanitize_id(template.id)
    end

    -- Ensure unique ID / 确保ID唯一
    while template_storage[template.id] do
        template.id = generate_id()
    end

    -- Extract and set variables / 提取并设置变量
    template.variables = _M.extract_variables(template.body .. (template.subject or "") .. (template.text or ""))

    -- Set metadata / 设置元数据
    template.created_at = os.time()
    template.updated_at = os.time()
    template.is_preset = false
    template.use_count = 0
    template.version = 1

    -- Store template / 存储模板
    template_storage[template.id] = template

    logger.info(string.format("Template created: %s", template.id))
    return template.id, nil
end
--[[
    Get template by ID
    通过ID获取模板
    @param template_id string template ID
    @return table, nil template data or nil if not found
]]
function _M.get(template_id)
    local template = template_storage[template_id]
    if template then
        -- Increment usage count / 增加使用计数
        template.use_count = (template.use_count or 0) + 1
        usage_stats[template_id] = usage_stats[template_id] or {count = 0, last_used = 0}
        usage_stats[template_id].count = usage_stats[template_id].count + 1
        usage_stats[template_id].last_used = os.time()
    end
    return template
end
--[[
    Update template
    更新模板
    @param template_id string template ID
    @param updates table fields to update
    @return boolean, table success, error
]]
function _M.update(template_id, updates)
    local template = template_storage[template_id]
    if not template then
        return false, error_codes.new("VAL_003", "Template not found", {template_id = template_id})
    end

    if template.is_preset and not updates.allow_preset_edit then
        return false, error_codes.new("VAL_004", "Cannot edit preset templates", {template_id = template_id})
    end

    -- Apply updates / 应用更新
    for key, value in pairs(updates) do
        if key ~= "id" and key ~= "created_at" and key ~= "is_preset" then
            template[key] = value
        end
    end

    -- Re-extract variables if body changed / 如果正文改变则重新提取变量
    if updates.body or updates.subject or updates.text then
        template.variables = _M.extract_variables(
            template.body .. (template.subject or "") .. (template.text or "")
        )
    end

    -- Update version / 更新版本
    if config.enable_version_control then
        template.version = (template.version or 1) + 1

        -- Store version history / 存储版本历史
        if not template.version_history then
            template.version_history = {}
        end
        table.insert(template.version_history, {
            version = template.version - 1,
            data = deep_copy(template),
            updated_at = os.time()
        })

        -- Trim version history / 修剪版本历史
        while #template.version_history > config.max_versions do
            table.remove(template.version_history, 1)
        end
    end

    template.updated_at = os.time()

    logger.info(string.format("Template updated: %s", template_id))
    return true, nil
end
--[[
    Delete template
    删除模板
    @param template_id string template ID
    @return boolean, table success, error
]]
function _M.delete(template_id)
    local template = template_storage[template_id]
    if not template then
        return false, error_codes.new("VAL_003", "Template not found", {template_id = template_id})
    end

    if template.is_preset then
        return false, error_codes.new("VAL_005", "Cannot delete preset templates", {template_id = template_id})
    end

    template_storage[template_id] = nil
    usage_stats[template_id] = nil

    logger.info(string.format("Template deleted: %s", template_id))
    return true, nil
end
-- ============================================================================
-- Template Listing & Search / 模板列表与搜索
-- ============================================================================
--[[
    Check if template has any of the specified tags
    检查模板是否包含任何指定标签
    @param template table Template to check / 要检查的模板
    @param filter_tags table Tags to filter by / 要过滤的标签
    @return boolean Has matching tag / 是否有匹配的标签
]]
local function template_has_any_tag(template, filter_tags)
    if not template.tags or not filter_tags or #filter_tags == 0 then
        return false
    end

    for _, filter_tag in ipairs(filter_tags) do
        for _, template_tag in ipairs(template.tags) do
            if filter_tag == template_tag then
                return true
            end
        end
    end
    return false
end
--[[
    Check if template matches all filter criteria
    检查模板是否匹配所有过滤条件
    @param template table Template to check / 要检查的模板
    @param filters table Filter criteria / 过滤条件
    @return boolean Matches all filters / 是否匹配所有过滤器
]]
local function template_matches_filters(template, filters)
    -- Filter by category / 按分类过滤
    if filters.category and template.category ~= filters.category then
        return false
    end

    -- Filter by type / 按类型过滤
    if filters.type and template.type ~= filters.type then
        return false
    end

    -- Filter by preset / 按预设过滤
    if filters.is_preset ~= nil and template.is_preset ~= filters.is_preset then
        return false
    end

    -- Search in name/description / 在名称/描述中搜索
    if filters.search then
        local search_lower = filters.search:lower()
        local name_match = template.name and template.name:lower():find(search_lower, 1, true)
        local desc_match = template.description and template.description:lower():find(search_lower, 1, true)
        local name_zh_match = template.name_zh and template.name_zh:find(search_lower, 1, true)
        if not (name_match or desc_match or name_zh_match) then
            return false
        end
    end

    -- Filter by tags / 按标签过滤
    if filters.tags and #filters.tags > 0 then
        if not template_has_any_tag(template, filters.tags) then
            return false
        end
    end

    return true
end
--[[
    List templates with optional filters
    列出模板，可选过滤条件
    @param filters table optional filters (category, type, search, tags)
    @param pagination table pagination (offset, limit)
    @return table list of templates, total count
]]
function _M.list(filters, pagination)
    filters = filters or {}
    pagination = pagination or {}

    local offset = pagination.offset or 0
    local limit = pagination.limit or 50

    local results = {}

    for _, template in pairs(template_storage) do
        if template_matches_filters(template, filters) then
            table.insert(results, template)
        end
    end

    -- Sort by updated_at / 按更新时间排序
    table.sort(results, function(a, b)
        return (a.updated_at or 0) > (b.updated_at or 0)
    end)

    local total = #results

    -- Apply pagination / 应用分页
    local page = {}
    for i = offset + 1, math.min(offset + limit, total) do
        table.insert(page, results[i])
    end

    return page, total
end
--[[
    Search templates by content
    按内容搜索模板
    @param query string search query
    @return table matching templates
]]
function _M.search(query)
    if type(query) ~= "string" or #query == 0 then
        return {}
    end

    local query_lower = query:lower()
    local results = {}

    for _, template in pairs(template_storage) do
        local match = false

        -- Search in body / 在正文中搜索
        if template.body and template.body:lower():find(query_lower, 1, true) then
            match = true
        -- Search in subject / 在主题中搜索
        elseif template.subject and template.subject:lower():find(query_lower, 1, true) then
            match = true
        -- Search in name / 在名称中搜索
        elseif template.name and template.name:lower():find(query_lower, 1, true) then
            match = true
        -- Search in description / 在描述中搜索
        elseif template.description and template.description:lower():find(query_lower, 1, true) then
            match = true
        end

        if match then
            table.insert(results, template)
        end
    end

    return results
end
--[[
    Get templates by category
    按分类获取模板
    @param category string category name
    @return table list of templates
]]
function _M.get_by_category(category)
    local results = {}

    for _, template in pairs(template_storage) do
        if template.category == category then
            table.insert(results, template)
        end
    end

    return results
end
-- ============================================================================
-- Import/Export Functions / 导入导出功能
-- ============================================================================
--[[
    Export templates to JSON-compatible table
    导出模板为JSON兼容表
    @param template_ids table list of template IDs to export (nil for all non-preset)
    @return table exported data
]]
function _M.export_templates(template_ids)
    local export_data = {
        version = _M._VERSION,
        exported_at = os.time(),
        templates = {}
    }

    local ids_to_export = template_ids

    if not ids_to_export then
        -- Export all non-preset templates / 导出所有非预设模板
        ids_to_export = {}
        for id, template in pairs(template_storage) do
            if not template.is_preset then
                table.insert(ids_to_export, id)
            end
        end
    end

    for _, id in ipairs(ids_to_export) do
        local template = template_storage[id]
        if template then
            table.insert(export_data.templates, deep_copy(template))
        end
    end

    return export_data
end
--[[
    Import templates from exported data
    从导出数据导入模板
    @param import_data table exported data
    @param options table import options (overwrite, keep_ids)
    @return table import results (success_count, error_count, errors)
]]
function _M.import_templates(import_data, options)
    options = options or {}
    local results = {
        success_count = 0,
        error_count = 0,
        errors = {},
        imported_ids = {}
    }

    if type(import_data) ~= "table" or type(import_data.templates) ~= "table" then
        results.error_count = 1
        results.errors[#results.errors + 1] = "Invalid import data format"
        return results
    end

    for _, template in ipairs(import_data.templates) do
        -- Validate template / 验证模板
        local is_valid, err = validate_template(template)
        if not is_valid then
            results.error_count = results.error_count + 1
            results.errors[#results.errors + 1] = {
                name = template.name,
                error = err
            }
        else
            -- Handle ID conflict / 处理ID冲突
            local original_id = template.id
            if template_storage[template.id] and not options.overwrite then
                if options.keep_ids then
                    -- Generate new ID / 生成新ID
                    while template_storage[template.id] do
                        template.id = generate_id()
                    end
                else
                    template.id = nil
                end
            end

            -- Create template / 创建模板
            local new_id, create_err = _M.create(template)
            if new_id then
                results.success_count = results.success_count + 1
                table.insert(results.imported_ids, new_id)
            else
                results.error_count = results.error_count + 1
                results.errors[#results.errors + 1] = {
                    name = template.name,
                    original_id = original_id,
                    error = create_err and create_err.message or "Unknown error"
                }
            end
        end
    end

    logger.info(string.format("Imported %d templates, %d errors", results.success_count, results.error_count))
    return results
end
-- ============================================================================
-- Template Statistics / 模板统计
-- ============================================================================
--[[
    Get template usage statistics
    获取模板使用统计
    @return table usage statistics
]]
function _M.get_statistics()
    local stats = {
        total_templates = 0,
        preset_templates = 0,
        custom_templates = 0,
        by_category = {},
        most_used = {},
        recently_used = {}
    }

    for _, template in pairs(template_storage) do
        stats.total_templates = stats.total_templates + 1

        if template.is_preset then
            stats.preset_templates = stats.preset_templates + 1
        else
            stats.custom_templates = stats.custom_templates + 1
        end

        -- Count by category / 按分类统计
        local category = template.category or "uncategorized"
        stats.by_category[category] = (stats.by_category[category] or 0) + 1
    end

    -- Get most used / 获取最常用
    local sorted_by_use = {}
    for id, stat in pairs(usage_stats) do
        table.insert(sorted_by_use, {
            id = id,
            name = template_storage[id] and template_storage[id].name or id,
            use_count = stat.count,
            last_used = stat.last_used
        })
    end
    table.sort(sorted_by_use, function(a, b) return a.use_count > b.use_count end)

    for i = 1, math.min(10, #sorted_by_use) do
        table.insert(stats.most_used, sorted_by_use[i])
    end

    -- Get recently used / 获取最近使用
    table.sort(sorted_by_use, function(a, b) return a.last_used > b.last_used end)

    for i = 1, math.min(10, #sorted_by_use) do
        table.insert(stats.recently_used, sorted_by_use[i])
    end

    return stats
end
-- ============================================================================
-- Template Preview / 模板预览
-- ============================================================================
--[[
    Generate template preview with sample data
    使用示例数据生成模板预览
    @param template_id string template ID
    @param sample_data table sample variable values
    @return table preview result
]]
function _M.preview(template_id, sample_data)
    local template = template_storage[template_id]
    if not template then
        return nil, error_codes.new("VAL_003", "Template not found", {template_id = template_id})
    end

    -- Generate sample data if not provided / 如果未提供则生成示例数据
    sample_data = sample_data or {}
    for _, var_name in ipairs(template.variables or {}) do
        if not sample_data[var_name] then
            sample_data[var_name] = "[" .. var_name .. "]"
        end
    end

    -- Substitute variables / 替换变量
    local preview, err = _M.substitute(template, sample_data)
    if not preview then
        return nil, error_codes.new("VAL_006", "Preview generation failed", {error = err})
    end

    return {
        template_id = template_id,
        template_name = template.name,
        subject = preview.subject,
        body = preview.body,
        text = preview.text,
        variables = template.variables,
        provided_data = sample_data
    }
end
-- ============================================================================
-- Reset to Presets / 重置为预设
-- ============================================================================
--[[
    Reset all custom templates and reload presets
    重置所有自定义模板并重新加载预设
    @return boolean success
]]
function _M.reset_to_presets()
    -- Clear all templates / 清除所有模板
    template_storage = {}
    usage_stats = {}

    -- Reload preset templates / 重新加载预设模板
    for _, preset in ipairs(preset_templates) do
        template_storage[preset.id] = deep_copy(preset)
    end

    logger.info("Templates reset to presets")
    return true
end
-- ============================================================================
-- Module Registration / 模块注册
-- ============================================================================
--[[
    Get module info
    获取模块信息
    @return table module information
]]
function _M.get_info()
    return {
        name = "Email Template Module",
        name_zh = "邮件模板模块",
        version = _M._VERSION,
        author = _M._AUTHOR,
        preset_count = #preset_templates,
        total_templates = 0
    }
end
return _M
