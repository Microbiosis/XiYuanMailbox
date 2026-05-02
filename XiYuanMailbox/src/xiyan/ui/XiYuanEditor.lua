--[[
XiYuanEditor - XiYuan Mailbox 邮件编辑器

汐源邮箱 - 潮汐之源，连接无限

提供邮件编辑、富文本编辑、附件管理、模板等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanEditor = {}
XiYuanEditor.__index = XiYuanEditor

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 编辑模式
local EDITOR_MODE = {
    COMPOSE = "compose",
    REPLY = "reply",
    FORWARD = "forward",
    DRAFT = "draft",
    TEMPLATE = "template",
}

--- 格式类型
local FORMAT_TYPE = {
    TEXT = "text",
    HTML = "html",
    MARKDOWN = "markdown",
}

--- 草稿状态
local DRAFT_STATUS = {
    DRAFT = "draft",
    SENDING = "sending",
    SENT = "sent",
    FAILED = "failed",
}

--- 默认配置
local DEFAULTS = {
    mode = EDITOR_MODE.COMPOSE,
    format = FORMAT_TYPE.HTML,
    auto_save_interval = 30,
    max_attachments = 25,
    max_attachment_size = 26214400,  -- 25MB
    default_signature = true,
    default_priority = "normal",
    max_recipients = 100,
    spell_check_enabled = true,
}

------------------------------------------------------------------------------
-- 编辑器状态
------------------------------------------------------------------------------

---@class EditorState
---@field id string 编辑器 ID
---@field mode string 编辑模式
---@field draft_id string 草稿 ID
---@field original_uid number 原邮件 UID
---@field to table 收件人
---@field cc table 抄送
---@field bcc table 密送
---@field subject string 主题
---@field body_html string HTML 正文
---@field body_text string 纯文本正文
---@field format string 格式类型
---@field attachments table 附件列表
---@field inlines table 内联资源
---@field priority string 优先级
---@field headers table 自定义头
---@field draft_status string 草稿状态
---@field is_modified boolean 是否已修改
---@field created_at number 创建时间
---@field modified_at number 修改时间
---@field sent_at number 发送时间

------------------------------------------------------------------------------
-- XiYuanEditor 实现
------------------------------------------------------------------------------

--- 创建编辑器 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanEditor 编辑器 @en Create new instance
function XiYuanEditor.new(options)
    local self = setmetatable({}, XiYuanEditor)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 编辑器实例
    self._editors = {}  -- id -> EditorState

    -- 草稿存储
    self._drafts = {}   -- id -> EditorState

    -- 模板存储
    self._templates = {}  -- id -> Template

    -- 事件回调
    self._callbacks = {}

    -- 统计
    self._stats = {
        total_composed = 0,
        total_sent = 0,
        total_drafts = 0,
    }

    return self
end

------------------------------------------------------------------------------
-- 编辑器创建
------------------------------------------------------------------------------

--- 创建新编辑器 @en Create
-- @function create @en Create
-- @tparam[opt] table options 选项 @en Create
-- @treturn string 编辑器 ID @en Create
function XiYuanEditor:create(options)
    options = options or {}

    local id = "editor_" .. os.time() .. "_" .. math.random(1000, 9999)

    local editor = {
        id = id,
        mode = options.mode or EDITOR_MODE.COMPOSE,
        draft_id = nil,
        original_uid = nil,
        to = {},
        cc = {},
        bcc = {},
        subject = "",
        body_html = "",
        body_text = "",
        format = options.format or self._options.format,
        attachments = {},
        inlines = {},
        priority = options.priority or self._options.default_priority,
        headers = {},
        draft_status = DRAFT_STATUS.DRAFT,
        is_modified = false,
        created_at = os.time(),
        modified_at = os.time(),
        sent_at = nil,
        metadata = {},
    }

    self._editors[id] = editor

    self:_emit("editor_created", editor)

    return id
end

--- 创建回复编辑器
-- @function create_reply
-- @tparam table message 原邮件
-- @tparam[opt] table options 选项
-- @treturn string 编辑器 ID
function XiYuanEditor:create_reply(message, options)
    options = options or {}
    options.mode = EDITOR_MODE.REPLY

    local editor_id = self:create(options)
    local editor = self._editors[editor_id]

    editor.original_uid = message.uid

    -- 设置收件人
    if message.reply_to and message.reply_to ~= "" then
        table.insert(editor.to, { address = message.reply_to, name = message.reply_to_name })
    else
        table.insert(editor.to, { address = message.from, name = message.from_name })
    end

    -- 设置主题
    local subject = message.subject or ""
    if not subject:match("^Re:") then
        subject = "Re: " .. subject
    end
    editor.subject = subject

    -- 引用原文
    local quote = self:_quote_message(message)
    editor.body_html = quote
    editor.body_text = self:_html_to_text(quote)

    self:_emit("editor_reply_created", editor, message)

    return editor_id
end

--- 创建转发编辑器
-- @function create_forward
-- @tparam table message 原邮件
-- @tparam[opt] table options 选项
-- @treturn string 编辑器 ID
function XiYuanEditor:create_forward(message, options)
    options = options or {}
    options.mode = EDITOR_MODE.FORWARD

    local editor_id = self:create(options)
    local editor = self._editors[editor_id]

    editor.original_uid = message.uid

    -- 设置主题
    local subject = message.subject or ""
    if not subject:match("^Fwd:") then
        subject = "Fwd: " .. subject
    end
    editor.subject = subject

    -- 转发原文
    local forwarded = self:_forward_message(message)
    editor.body_html = forwarded
    editor.body_text = self:_html_to_text(forwarded)

    -- 复制附件
    if message.attachments then
        for _, att in ipairs(message.attachments) do
            table.insert(editor.attachments, {
                id = "att_" .. math.random(10000, 99999),
                name = att.filename or att.name,
                type = att.mime_type,
                size = att.size,
                path = att.path,
                content_id = att.content_id,
            })
        end
    end

    self:_emit("editor_forward_created", editor, message)

    return editor_id
end

--- 创建草稿编辑器
-- @function create_from_draft
-- @tparam string draft_id 草稿 ID
-- @treturn string 编辑器 ID
function XiYuanEditor:create_from_draft(draft_id)
    local draft = self._drafts[draft_id]
    if not draft then
        return nil
    end

    local editor_id = self:create({ mode = EDITOR_MODE.DRAFT })
    local editor = self._editors[editor_id]

    -- 复制草稿内容
    for k, v in pairs(draft) do
        if k ~= "id" then
            editor[k] = v
        end
    end

    editor.draft_id = draft_id
    editor.is_modified = false

    return editor_id
end

--- 从模板创建
-- @function create_from_template
-- @tparam string template_id 模板 ID
-- @tparam[opt] table variables 变量
-- @treturn string 编辑器 ID
function XiYuanEditor:create_from_template(template_id, variables)
    local template = self._templates[template_id]
    if not template then
        return nil
    end

    local editor_id = self:create({ mode = EDITOR_MODE.TEMPLATE })
    local editor = self._editors[editor_id]

    editor.subject = self:_interpolate(template.subject, variables)
    editor.body_html = self:_interpolate(template.body_html, variables)
    editor.body_text = self:_interpolate(template.body_text, variables)

    if template.to then
        editor.to = self:_interpolate_recipients(template.to, variables)
    end

    return editor_id
end

------------------------------------------------------------------------------
-- 编辑器操作
------------------------------------------------------------------------------

--- 获取编辑器 @en Get
-- @function get @en Get
-- @tparam string id 编辑器 ID @en Get
-- @treturn table|nil 编辑器 @en Get
function XiYuanEditor:get(id)
    return self._editors[id]
end

--- 关闭编辑器 @en Close
-- @function close @en Close
-- @tparam string id 编辑器 ID @en Close
-- @tparam[opt] boolean save_draft 是否保存草稿 @en Close
-- @treturn boolean 是否成功 @en Close
function XiYuanEditor:close(id, save_draft)
    local editor = self._editors[id]
    if not editor then
        return false
    end

    if save_draft and editor.is_modified then
        self:save_draft(id)
    end

    self:_emit("editor_closed", editor)

    self._editors[id] = nil
    return true
end

--- 设置收件人
-- @function set_to
-- @tparam string id 编辑器 ID
-- @tparam table recipients 收件人列表
function XiYuanEditor:set_to(id, recipients)
    local editor = self._editors[id]
    if not editor then
        return
    end

    editor.to = self:_normalize_recipients(recipients)
    editor.is_modified = true
    editor.modified_at = os.time()
end

--- 添加收件人
-- @function add_to
-- @tparam string id 编辑器 ID
-- @tparam table recipient 收件人
function XiYuanEditor:add_to(id, recipient)
    local editor = self._editors[id]
    if not editor then
        return
    end

    if #editor.to >= self._options.max_recipients then
        self:_emit("editor_warning", id, "maximum_recipients")
        return
    end

    table.insert(editor.to, self:_normalize_recipient(recipient))
    editor.is_modified = true
    editor.modified_at = os.time()
end

--- 设置抄送
-- @function set_cc
-- @tparam string id 编辑器 ID
-- @tparam table recipients 收件人列表
function XiYuanEditor:set_cc(id, recipients)
    local editor = self._editors[id]
    if not editor then
        return
    end

    editor.cc = self:_normalize_recipients(recipients)
    editor.is_modified = true
    editor.modified_at = os.time()
end

--- 设置密送
-- @function set_bcc
-- @tparam string id 编辑器 ID
-- @tparam table recipients 收件人列表
function XiYuanEditor:set_bcc(id, recipients)
    local editor = self._editors[id]
    if not editor then
        return
    end

    editor.bcc = self:_normalize_recipients(recipients)
    editor.is_modified = true
    editor.modified_at = os.time()
end

--- 设置主题
-- @function set_subject
-- @tparam string id 编辑器 ID
-- @tparam string subject 主题
function XiYuanEditor:set_subject(id, subject)
    local editor = self._editors[id]
    if not editor then
        return
    end

    editor.subject = subject or ""
    editor.is_modified = true
    editor.modified_at = os.time()
end

--- 设置正文
-- @function set_body
-- @tparam string id 编辑器 ID
-- @tparam string body 正文
-- @tparam[opt] string format 格式
function XiYuanEditor:set_body(id, body, format)
    local editor = self._editors[id]
    if not editor then
        return
    end

    if format == FORMAT_TYPE.HTML or format == FORMAT_TYPE.MARKDOWN then
        editor.body_html = body or ""
    end

    editor.body_text = self:_html_to_text(body) or ""
    editor.is_modified = true
    editor.modified_at = os.time()
end

--- 获取正文
-- @function get_body
-- @tparam string id 编辑器 ID
-- @tparam[opt] string format 格式
-- @treturn string 正文
function XiYuanEditor:get_body(id, format)
    local editor = self._editors[id]
    if not editor then
        return ""
    end

    if format == FORMAT_TYPE.HTML then
        return editor.body_html
    else
        return editor.body_text
    end
end

--- 获取完整邮件
-- @function get_email
-- @tparam string id 编辑器 ID
-- @treturn table 邮件数据
function XiYuanEditor:get_email(id)
    local editor = self._editors[id]
    if not editor then
        return nil
    end

    return {
        to = editor.to,
        cc = editor.cc,
        bcc = editor.bcc,
        subject = editor.subject,
        body_html = editor.body_html,
        body_text = editor.body_text,
        format = editor.format,
        attachments = editor.attachments,
        inlines = editor.inlines,
        priority = editor.priority,
        headers = editor.headers,
    }
end

------------------------------------------------------------------------------
-- 附件管理
------------------------------------------------------------------------------

--- 添加附件
-- @function add_attachment
-- @tparam string id 编辑器 ID
-- @tparam table attachment 附件信息
-- @treturn string|nil 附件 ID
function XiYuanEditor:add_attachment(id, attachment)
    local editor = self._editors[id]
    if not editor then
        return nil
    end

    if #editor.attachments >= self._options.max_attachments then
        self:_emit("editor_error", id, "maximum_attachments")
        return nil
    end

    if attachment.size and attachment.size > self._options.max_attachment_size then
        self:_emit("editor_error", id, "attachment_too_large")
        return nil
    end

    local att_id = "att_" .. os.time() .. "_" .. math.random(1000, 9999)

    local att = {
        id = att_id,
        name = attachment.name or attachment.filename or "attachment",
        type = attachment.type or attachment.mime_type or "application/octet-stream",
        size = attachment.size or 0,
        path = attachment.path,
        data = attachment.data,
        content_id = attachment.content_id,
        is_inline = attachment.is_inline or false,
        encoding = attachment.encoding or "base64",
    }

    table.insert(editor.attachments, att)
    editor.is_modified = true
    editor.modified_at = os.time()

    self:_emit("attachment_added", id, att)

    return att_id
end

--- 移除附件
-- @function remove_attachment
-- @tparam string id 编辑器 ID
-- @tparam string att_id 附件 ID
-- @treturn boolean 是否成功
function XiYuanEditor:remove_attachment(id, att_id)
    local editor = self._editors[id]
    if not editor then
        return false
    end

    for i, att in ipairs(editor.attachments) do
        if att.id == att_id then
            table.remove(editor.attachments, i)
            editor.is_modified = true
            editor.modified_at = os.time()
            self:_emit("attachment_removed", id, att)
            return true
        end
    end

    return false
end

--- 获取附件
-- @function get_attachment
-- @tparam string id 编辑器 ID
-- @tparam string att_id 附件 ID
-- @treturn table|nil 附件
function XiYuanEditor:get_attachment(id, att_id)
    local editor = self._editors[id]
    if not editor then
        return nil
    end

    for _, att in ipairs(editor.attachments) do
        if att.id == att_id then
            return att
        end
    end

    return nil
end

--- 列出附件
-- @function list_attachments
-- @tparam string id 编辑器 ID
-- @treturn table 附件列表
function XiYuanEditor:list_attachments(id)
    local editor = self._editors[id]
    if not editor then
        return {}
    end

    return editor.attachments
end

--- 获取附件总大小
-- @function get_attachments_size
-- @tparam string id 编辑器 ID
-- @treturn number 总大小 (字节)
function XiYuanEditor:get_attachments_size(id)
    local editor = self._editors[id]
    if not editor then
        return 0
    end

    local total = 0
    for _, att in ipairs(editor.attachments) do
        total = total + (att.size or 0)
    end

    return total
end

------------------------------------------------------------------------------
-- 草稿管理
------------------------------------------------------------------------------

--- 保存草稿
-- @function save_draft
-- @tparam string id 编辑器 ID
-- @treturn string 草稿 ID
function XiYuanEditor:save_draft(id)
    local editor = self._editors[id]
    if not editor then
        return nil
    end

    local draft_id = editor.draft_id or "draft_" .. os.time() .. "_" .. math.random(1000, 9999)

    -- 创建草稿副本
    local draft = {}
    for k, v in pairs(editor) do
        if type(v) ~= "function" then
            draft[k] = v
        end
    end
    draft.id = draft_id

    self._drafts[draft_id] = draft
    editor.draft_id = draft_id
    editor.is_modified = false

    self._stats.total_drafts = self._stats.total_drafts + 1

    self:_emit("draft_saved", draft)

    return draft_id
end

--- 加载草稿
-- @function load_draft
-- @tparam string draft_id 草稿 ID
-- @treturn table|nil 草稿
function XiYuanEditor:load_draft(draft_id)
    return self._drafts[draft_id]
end

--- 删除草稿
-- @function delete_draft
-- @tparam string draft_id 草稿 ID
-- @treturn boolean 是否成功
function XiYuanEditor:delete_draft(draft_id)
    if self._drafts[draft_id] then
        self._drafts[draft_id] = nil
        self._stats.total_drafts = self._stats.total_drafts - 1
        self:_emit("draft_deleted", draft_id)
        return true
    end
    return false
end

--- 列出草稿
-- @function list_drafts
-- @tparam[opt] table options 选项
-- @treturn table 草稿列表
function XiYuanEditor:list_drafts(options)
    options = options or {}
    local drafts = {}

    for _, draft in pairs(self._drafts) do
        table.insert(drafts, draft)
    end

    -- 排序
    table.sort(drafts, function(a, b)
        return (a.modified_at or 0) > (b.modified_at or 0)
    end)

    return drafts
end

------------------------------------------------------------------------------
-- 模板管理
------------------------------------------------------------------------------

--- 创建模板
-- @function create_template
-- @tparam table template 模板数据
-- @treturn string 模板 ID
function XiYuanEditor:create_template(template)
    local id = "template_" .. os.time() .. "_" .. math.random(1000, 9999)

    local new_template = {
        id = id,
        name = template.name or "Untitled Template",
        description = template.description or "",
        subject = template.subject or "",
        body_html = template.body_html or "",
        body_text = template.body_text or "",
        to = template.to or {},
        cc = template.cc or {},
        bcc = template.bcc or {},
        attachments = template.attachments or {},
        variables = template.variables or {},
        created_at = os.time(),
        updated_at = os.time(),
        is_favorite = template.is_favorite or false,
    }

    self._templates[id] = new_template
    self:_emit("template_created", new_template)

    return id
end

--- 获取模板
-- @function get_template
-- @tparam string id 模板 ID
-- @treturn table|nil 模板
function XiYuanEditor:get_template(id)
    return self._templates[id]
end

--- 更新模板
-- @function update_template
-- @tparam string id 模板 ID
-- @tparam table updates 更新
-- @treturn boolean 是否成功
function XiYuanEditor:update_template(id, updates)
    local template = self._templates[id]
    if not template then
        return false
    end

    for k, v in pairs(updates) do
        if k ~= "id" and k ~= "created_at" then
            template[k] = v
        end
    end

    template.updated_at = os.time()
    self:_emit("template_updated", template)

    return true
end

--- 删除模板
-- @function delete_template
-- @tparam string id 模板 ID
-- @treturn boolean 是否成功
function XiYuanEditor:delete_template(id)
    if self._templates[id] then
        self._templates[id] = nil
        self:_emit("template_deleted", id)
        return true
    end
    return false
end

--- 列出模板
-- @function list_templates
-- @tparam[opt] table options 选项
-- @treturn table 模板列表
function XiYuanEditor:list_templates(options)
    options = options or {}
    local templates = {}

    for _, tmpl in pairs(self._templates) do
        if options.favorite_only and not tmpl.is_favorite then
            -- 跳过
        else
            table.insert(templates, tmpl)
        end
    end

    table.sort(templates, function(a, b)
        if a.is_favorite ~= b.is_favorite then
            return a.is_favorite
        end
        return a.name < b.name
    end)

    return templates
end

------------------------------------------------------------------------------
-- 事件系统
------------------------------------------------------------------------------

--- 注册事件 @en Register listener
-- @function on @en Register listener
-- @tparam string event 事件名 @en Register listener
-- @tparam function callback 回调 @en Register listener
function XiYuanEditor:on(event, callback)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], callback)
end

--- 触发事件
-- @function _emit
-- @local
-- @tparam string event 事件名
-- @param ... 参数
function XiYuanEditor:_emit(event, ...)
    local callbacks = self._callbacks[event]
    if callbacks then
        for _, callback in ipairs(callbacks) do
            pcall(callback, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计
-- @function get_stats
-- @treturn table 统计
function XiYuanEditor:get_stats()
    return {
        total_composed = self._stats.total_composed,
        total_sent = self._stats.total_sent,
        total_drafts = self._stats.total_drafts,
        active_editors = self:_count_active(),
    }
end

function XiYuanEditor:_count_active()
    local count = 0
    for _ in pairs(self._editors) do
        count = count + 1
    end
    return count
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 规范化收件人
function XiYuanEditor:_normalize_recipients(recipients)
    local result = {}
    if type(recipients) == "string" then
        -- 逗号分隔的字符串
        for addr in recipients:gmatch("[^,%s]+") do
            table.insert(result, { address = addr })
        end
    elseif type(recipients) == "table" then
        for _, r in ipairs(recipients) do
            table.insert(result, self:_normalize_recipient(r))
        end
    end
    return result
end

function XiYuanEditor:_normalize_recipient(recipient)
    if type(recipient) == "string" then
        return { address = recipient }
    elseif type(recipient) == "table" then
        return {
            address = recipient.address or recipient.email or "",
            name = recipient.name or recipient.display_name or "",
        }
    end
    return { address = "", name = "" }
end

function XiYuanEditor:_interpolate_recipients(recipients, vars)
    local result = {}
    for _, r in ipairs(recipients) do
        table.insert(result, {
            address = self:_interpolate(r.address, vars),
            name = self:_interpolate(r.name, vars),
        })
    end
    return result
end

function XiYuanEditor:_interpolate(text, vars)
    if not text or not vars then
        return text or ""
    end

    local result = text
    for k, v in pairs(vars) do
        result = result:gsub("%$%{" .. k .. "%}", v)
        result = result:gsub("%$" .. k, v)
    end

    return result
end

function XiYuanEditor:_html_to_text(html)
    if not html then
        return ""
    end

    -- 移除 HTML 标签
    local text = html:gsub("<br%s*/?>", "\n")
    text = text:gsub("</p>", "\n\n")
    text = text:gsub("</div>", "\n")
    text = text:gsub("<p[^>]*>", "")
    text = text:gsub("<div[^>]*>", "")
    text = text:gsub("<[^>]+>", "")
    text = text:gsub("&nbsp;", " ")
    text = text:gsub("&lt;", "<")
    text = text:gsub("&gt;", ">")
    text = text:gsub("&amp;", "&")
    text = text:gsub("&quot;", '"')

    -- 清理多余空白
    text = text:gsub("%s+", " ")
    text = text:gsub("^%s+", "")
    text = text:gsub("%s+$", "")

    return text
end

function XiYuanEditor:_quote_message(message)
    local date = os.date("!%Y-%m-%d %H:%M", message.date or os.time())
    local from = message.from_name or message.from or "unknown"
    local to = message.to_name or message.to or ""
    local subject = message.subject or "(无主题)"

    local body = self:_html_to_text(message.body_html or message.body or "")
    local quoted = {}
    table.insert(quoted, "<blockquote>")
    table.insert(quoted, "<p><strong>From:</strong> " .. from .. "</p>")
    table.insert(quoted, "<p><strong>Date:</strong> " .. date .. "</p>")
    table.insert(quoted, "<p><strong>Subject:</strong> " .. subject .. "</p>")
    table.insert(quoted, "<p><strong>To:</strong> " .. to .. "</p>")
    table.insert(quoted, "<hr/>")
    table.insert(quoted, "<p>" .. body .. "</p>")
    table.insert(quoted, "</blockquote>")

    return table.concat(quoted, "\n")
end

function XiYuanEditor:_forward_message(message)
    local date = os.date("!%Y-%m-%d %H:%M", message.date or os.time())
    local from = message.from_name or message.from or "unknown"
    local to = message.to_name or message.to or ""
    local subject = message.subject or "(无主题)"

    local body = self:_html_to_text(message.body_html or message.body or "")
    local forwarded = {}
    table.insert(forwarded, "<p>---------- Forwarded message ----------</p>")
    table.insert(forwarded, "<p><strong>From:</strong> " .. from .. "</p>")
    table.insert(forwarded, "<p><strong>Date:</strong> " .. date .. "</p>")
    table.insert(forwarded, "<p><strong>Subject:</strong> " .. subject .. "</p>")
    table.insert(forwarded, "<p><strong>To:</strong> " .. to .. "</p>")
    table.insert(forwarded, "<hr/>")
    table.insert(forwarded, "<p>" .. body .. "</p>")

    return table.concat(forwarded, "\n")
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanEditor.new,

    -- 常量
    MODE = EDITOR_MODE,
    FORMAT = FORMAT_TYPE,
    DRAFT_STATUS = DRAFT_STATUS,
}
