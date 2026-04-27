--[[
    Mail Object Module
    邮件对象模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides metatable-based mail object encapsulation with advanced API support
    提供基于元表的邮件对象封装，支持高级API
]]
-- Load class factory
local class_loaded, class = pcall(require, "xiyuan.lib.utils.class")
if not class_loaded then
    -- 内联简单的类实现
    class = {}
    function class.new(base)
        local class_type = {}
        if base then
            for k, v in pairs(base) do
                class_type[k] = v
            end
        end
        class_type.__index = class_type
        class_type.__tostring = class_type.__tostring or function(_)
            return "instance of " .. tostring(class_type)
        end
        class_type.new = function(...)
            local instance = setmetatable({}, class_type)
            if instance.construct then
                instance:construct(...)
            end
            return instance
        end
        setmetatable(class_type, {
            __index = base,
            __call = class_type.new
        })
        return class_type
    end
    class.class = class.new
else
    -- 外部模块使用 class() 而不是 new()
    -- 添加别名保持兼容性
    class.new = class.class
end
-- ============================================================================
-- Mail 类定义
-- ============================================================================
local Mail = class.new()
local _M = Mail  -- Module export alias / 模块导出别名
-- 邮件标志常量
Mail.FLAGS = {
    SEEN = "\\Seen",
    RECENT = "\\Recent",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft"
}
-- 优先级常量
Mail.PRIORITY = {
    HIGHEST = 1,
    HIGH = 2,
    NORMAL = 3,
    LOW = 4,
    LOWEST = 5
}
-- ============================================================================
-- 构造函数
-- ============================================================================
function Mail:construct(data)
    data = data or {}

    -- 基本信息
    self.uid = data.uid or ""
    self.message_id = data.message_id or ""
    self.from = data.from or ""
    self.from_name = data.from_name or ""
    self.to = data.to or ""
    self.to_name = data.to_name or ""
    self.cc = data.cc or {}
    self.bcc = data.bcc or {}
    self.reply_to = data.reply_to or ""

    -- 内容
    self.subject = data.subject or ""
    self.date = data.date or ""
    self.date_timestamp = data.date_timestamp or 0
    self.body = data.body or ""
    self.body_plain = data.body_plain or data.body or ""
    self.body_html = data.body_html or ""

    -- 元数据
    self.flags = data.flags or {}
    self.size = data.size or 0
    self.sequence = data.sequence or 0
    self.envelope = data.envelope or {}

    -- 附件
    self.attachments = data.attachments or {}

    -- 自定义头
    self.headers = data.headers or {}

    -- 内部状态
    self._is_read = self:has_flag(Mail.FLAGS.SEEN)
    self._is_modified = false
end
-- ============================================================================
-- 发件人/收件人相关
-- ============================================================================
--- 获取发件人显示名
function Mail:get_from_display()
    if self.from_name and self.from_name ~= "" then
        return self.from_name
    end
    return self.from
end
--- 获取收件人显示名
function Mail:get_to_display()
    if self.to_name and self.to_name ~= "" then
        return self.to_name
    end
    return self.to
end
--- 解析邮箱地址
function Mail.parse_address(address)
    if not address then return nil, nil end

    -- 格式: "Name <email@example.com>" 或 "email@example.com"
    local name, email = address:match('^"([^"]+)"%s*<(.+)>$')
    if not name then
        name, email = address:match("^(.+)%s*<(.+)>$")
    end
    if not name then
        email = address
        name = ""
    end

    -- 清理
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    email = email:gsub("^%s+", ""):gsub("%s+$", "")

    return email, name
end
--- 格式化邮箱地址
function Mail.format_address(email, name)
    if not email then return "" end
    if name and name ~= "" then
        return string.format('"%s" <%s>', name, email)
    end
    return email
end
--- 获取所有收件人
function Mail:get_all_recipients()
    local recipients = {}

    if self.to then
        table.insert(recipients, { address = self.to, name = self.to_name, type = "To" })
    end

    for _, cc in ipairs(self.cc) do
        table.insert(recipients, { address = cc.address or cc, name = cc.name or "", type = "Cc" })
    end

    for _, bcc in ipairs(self.bcc) do
        table.insert(recipients, { address = bcc.address or bcc, name = bcc.name or "", type = "Bcc" })
    end

    return recipients
end
-- ============================================================================
-- 标志管理
-- ============================================================================
--- 检查邮件是否已读
function Mail:is_read()
    return self._is_read or self:has_flag(Mail.FLAGS.SEEN)
end
--- 检查是否包含指定标志
function Mail:has_flag(flag)
    for _, f in ipairs(self.flags) do
        if f == flag or f == flag:lower() then
            return true
        end
    end
    return false
end
--- 添加标志
function Mail:add_flag(flag)
    if not self:has_flag(flag) then
        table.insert(self.flags, flag)
        self._is_modified = true
    end
    if flag == Mail.FLAGS.SEEN then
        self._is_read = true
    end
end
--- 移除标志
function Mail:remove_flag(flag)
    for i, f in ipairs(self.flags) do
        if f == flag or f == flag:lower() then
            table.remove(self.flags, i)
            self._is_modified = true
            break
        end
    end
    if flag == Mail.FLAGS.SEEN then
        self._is_read = false
    end
end
--- 切换标志
function Mail:toggle_flag(flag)
    if self:has_flag(flag) then
        self:remove_flag(flag)
    else
        self:add_flag(flag)
    end
end
--- 标记为已读
function Mail:mark_read()
    self:add_flag(Mail.FLAGS.SEEN)
end
--- 标记为未读
function Mail:mark_unread()
    self:remove_flag(Mail.FLAGS.SEEN)
end
--- 标记为已删除
function Mail:mark_deleted()
    self:add_flag(Mail.FLAGS.DELETED)
end
--- 标记为已回复
function Mail:mark_answered()
    self:add_flag(Mail.FLAGS.ANSWERED)
end
--- 标记为已旗标
function Mail:mark_flagged()
    self:add_flag(Mail.FLAGS.FLAGGED)
end
-- ============================================================================
-- 内容相关
-- ============================================================================
--- 获取邮件预览
function Mail:get_preview(length)
    length = length or 100
    local text = self.body_plain or ""

    -- 移除多余空白
    text = text:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")

    -- 移除 HTML 标签
    text = text:gsub("<[^>]+>", "")

    if #text > length then
        return text:sub(1, length) .. "..."
    end
    return text
end
--- 获取纯文本内容
function Mail:get_body_plain()
    if self.body_plain and self.body_plain ~= "" then
        return self.body_plain
    end

    -- 如果只有 HTML，尝试提取纯文本
    if self.body_html and self.body_html ~= "" then
        local text = self.body_html
        -- 移除 HTML 标签
        text = text:gsub("<br%s*/?>", "\n")
        text = text:gsub("<p%s*/?>", "\n")
        text = text:gsub("</p>", "")
        text = text:gsub("<[^>]+>", "")
        -- 清理空白
        text = text:gsub("&nbsp;", " ")
        text = text:gsub("&lt;", "<")
        text = text:gsub("&gt;", ">")
        text = text:gsub("&amp;", "&")
        text = text:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
        return text
    end

    return self.body or ""
end
--- 获取 HTML 内容
function Mail:get_body_html()
    return self.body_html or self.body or ""
end
--- 检查是否有附件
function Mail:has_attachments()
    return self.attachments and #self.attachments > 0
end
--- 获取附件数量
function Mail:get_attachment_count()
    return #self.attachments
end
--- 获取附件列表
function Mail:get_attachments()
    return self.attachments
end
--- 添加附件
function Mail:add_attachment(attachment)
    if not self.attachments then
        self.attachments = {}
    end

    table.insert(self.attachments, {
        filename = attachment.filename or attachment.name or "unknown",
        content_type = attachment.content_type or "application/octet-stream",
        size = attachment.size or 0,
        data = attachment.data or "",
        cid = attachment.cid or ""  -- Content-ID for inline
    })
    self._is_modified = true
end
-- ============================================================================
-- 头信息
-- ============================================================================
--- 获取头信息
function Mail:get_header(name)
    return self.headers[name:lower()]
end
--- 设置头信息
function Mail:set_header(name, value)
    self.headers[name:lower()] = value
    self._is_modified = true
end
--- 获取所有头
function Mail:get_all_headers()
    return self.headers
end
--- 添加自定义头
function Mail:add_custom_header(name, value)
    self:set_header(name, value)
end
-- ============================================================================
-- 序列化/反序列化
-- ============================================================================
--- 转为纯文本（用于列表显示）
function Mail:to_string()
    local parts = {
        string.format("[%s] %s", self.sequence or self.uid, self.subject or "(无主题)"),
        string.format("发件人: %s", self:get_from_display()),
        string.format("时间: %s", self.date or "未知"),
        ""
    }

    if not self:is_read() then
        parts[1] = "📧 " .. parts[1] .. " [未读]"
    end

    return table.concat(parts, "\n")
end
--- 转为表格（用于JSON）
function Mail:to_table()
    return {
        uid = self.uid,
        message_id = self.message_id,
        from = self.from,
        from_name = self.from_name,
        to = self.to,
        to_name = self.to_name,
        cc = self.cc,
        subject = self.subject,
        date = self.date,
        body_preview = self:get_preview(200),
        body_plain = self.body_plain,
        body_html = self.body_html,
        flags = self.flags,
        size = self.size,
        has_attachments = self:has_attachments(),
        attachment_count = self:get_attachment_count(),
        is_read = self._is_read,
    }
end
--- 从表格创建
function Mail.from_table(data)
    return Mail.new(data)
end
--- 元方法：转为字符串
function Mail:__tostring()
    return string.format("<Mail uid=%s from=%s subject=%s>",
        self.uid, self.from, self.subject or "(无主题)")
end
-- ============================================================================
-- 静态方法
-- ============================================================================
--- 创建新邮件
function Mail.compose(data)
    data = data or {}
    data.flags = {}  -- 新邮件没有标志
    return Mail.new(data)
end
--- 创建回复邮件
function Mail.reply(original)
    local data = original and {
        to = original.from,
        to_name = original.from_name,
        subject = original.subject and
            (original.subject:match("^Re:") and original.subject or "Re: " .. original.subject) or "",
        reply_to = original.reply_to or original.from,
        date = os.date("%Y-%m-%d %H:%M:%S")
    } or {}

    -- 设置主题
    local subject = original.subject or ""
    if not subject:match("^Re:") then
        subject = "Re: " .. subject
    end
    data.subject = data.subject or subject

    -- 设置引用头
    data.reply_to = original.reply_to or original.from

    -- 设置日期
    data.date = os.date("%Y-%m-%d %H:%M:%S")

    return Mail.new(data)
end
--- 创建转发邮件
function Mail.forward(original)
    local data = {}

    -- 清除收件人（用户需要指定）
    data.to = data.to or ""
    data.to_name = data.to_name or ""

    -- 设置主题
    local subject = original.subject or ""
    if not subject:match("^Fw:") then
        subject = "Fw: " .. subject
    end
    data.subject = data.subject or subject

    -- 复制附件
    data.attachments = {}
    for _, att in ipairs(original.attachments or {}) do
        table.insert(data.attachments, {
            filename = att.filename,
            content_type = att.content_type,
            size = att.size,
            data = att.data,
            cid = att.cid
        })
    end

    -- 添加转发头
    data.headers = data.headers or {}
    data.headers["x-original-from"] = original.from
    data.headers["x-original-date"] = original.date
    data.headers["x-original-subject"] = original.subject

    -- 设置日期
    data.date = os.date("%Y-%m-%d %H:%M:%S")

    return Mail.new(data)
end
--- 验证邮件
function Mail.validate(mail)
    local errors = {}

    if not mail.to or mail.to == "" then
        table.insert(errors, "收件人不能为空")
    end

    if not mail.subject or mail.subject == "" then
        table.insert(errors, "主题不能为空")
    end

    if not mail.body_plain and not mail.body_html then
        table.insert(errors, "邮件正文不能为空")
    end

    return #errors == 0, errors
end
-- ============================================================================
-- 邮件工具
-- ============================================================================
local MailUtil = {}
--- 格式化日期
function MailUtil.format_date(timestamp)
    if type(timestamp) == "string" then
        timestamp = tonumber(timestamp)
    end
    if not timestamp or timestamp == 0 then
        return os.date("%Y-%m-%d %H:%M")
    end
    return os.date("%Y-%m-%d %H:%M", timestamp)
end
--- 相对时间（人性化）
function MailUtil.relative_time(timestamp)
    if type(timestamp) == "string" then
        timestamp = tonumber(timestamp)
    end
    if not timestamp or timestamp == 0 then
        return "未知时间"
    end

    local now = os.time()
    local diff = now - timestamp

    if diff < 60 then
        return "刚刚"
    elseif diff < 3600 then
        local mins = (diff // 60)
        return mins .. "分钟前"
    elseif diff < 86400 then
        local hours = (diff // 3600)
        return hours .. "小时前"
    elseif diff < 604800 then
        local days = (diff // 86400)
        return days .. "天前"
    else
        return os.date("%m-%d", timestamp)
    end
end
--- 格式化大小
function MailUtil.format_size(bytes)
    if not bytes or bytes < 0 then
        return "0 B"
    end

    local units = {"B", "KB", "MB", "GB"}
    local i = 1

    while bytes >= 1024 and i < #units do
        bytes = bytes / 1024
        i = i + 1
    end

    if i == 1 then
        return string.format("%d B", bytes)
    else
        return string.format("%.1f %s", bytes, units[i])
    end
end
Mail.Util = MailUtil
return _M
