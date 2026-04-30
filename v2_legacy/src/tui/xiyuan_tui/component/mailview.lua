---
--- 汐源邮箱 TUI - 邮件阅读器组件
---
--- 将 GUI mailview 组件适配到终端渲染

local xiyuan_tui_mailview = {}
local _M = xiyuan_tui_mailview

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan TUI MailView"

-- ============================================
-- ANSI 属性常量
-- ============================================

local ATTR = {
    NORMAL = 0,
    BOLD = 1,
    DIM = 2,
    UNDERLINE = 4,
    REVERSE = 7,
}

-- ============================================
-- 邮件阅读器组件
-- ============================================

local MailView = {}
MailView.__index = MailView

--- 创建 MailView 实例
function _M.create(options)
    options = options or {}

    local self = setmetatable({}, MailView)

    -- 当前邮件
    self.mail = nil

    -- 显示选项
    self.show_headers = options.show_headers or false
    self.show_attachments = options.show_attachments ~= false
    self.wrap_text = options.wrap_text ~= false
    self.text_width = options.text_width or 78
    self.header_lines = options.header_lines or 8

    -- TUI 样式
    self.style = {
        normal = ATTR.NORMAL,
        header = ATTR.BOLD,
        subject = ATTR.BOLD,
        from = ATTR.BOLD,
        to = ATTR.NORMAL,
        date = ATTR.DIM,
        body = ATTR.NORMAL,
        quote = ATTR.DIM,
        link = ATTR.UNDERLINE,
        code = ATTR.REVERSE,
        attachment = ATTR.BOLD,
        divider = ATTR.DIM,
        muted = ATTR.DIM,
    }

    -- 滚动状态
    self.scroll_y = 0
    self.max_scroll_y = 0

    -- 内容尺寸
    self.content_width = 80
    self.content_height = 24

    -- 回调
    self.on_reply = options.on_reply
    self.on_forward = options.on_forward
    self.on_delete = options.on_delete
    self.on_archive = options.on_archive
    self.on_mark_unread = options.on_mark_unread

    return self
end

--- 截断文本
function MailView:_truncate(text, max_len)
    if not text then return "" end
    text = tostring(text)
    if max_len and #text > max_len then
        return text:sub(1, max_len - 1) .. "…"
    end
    return text
end

--- 格式化日期
function MailView:_format_date(timestamp)
    if not timestamp then return "" end

    local dt = os.date("*t", timestamp)
    local now = os.date("*t")
    local same_year = dt.year == now.year

    if same_year then
        local weekdays = {"周日", "周一", "周二", "周三", "周四", "周五", "周六"}
        local months = {"1月", "2月", "3月", "4月", "5月", "6月", "7月", "8月", "9月", "10月", "11月", "12月"}
        return string.format("%s %s %d日 %02d:%02d",
            weekdays[dt.wday], months[dt.month], dt.day, dt.hour, dt.min)
    else
        return string.format("%d年%d月%d日 %02d:%02d",
            dt.year, dt.month, dt.day, dt.hour, dt.min)
    end
end

--- 包装文本
function MailView:_wrap_text(text, width)
    if not self.wrap_text or not text then
        return {text}
    end

    local lines = {}
    local pos = 1
    local text_len = #text

    while pos <= text_len do
        if text:sub(pos, pos) == "\n" then
            table.insert(lines, "")
            pos = pos + 1
        else
            local remaining = text:sub(pos)
            local end_pos = pos + width - 1

            if end_pos >= text_len then
                table.insert(lines, remaining)
                break
            else
                -- 寻找最后一个空格
                local segment = remaining:sub(1, width)
                local last_space = segment:match(".*%s()")
                if last_space then
                    table.insert(lines, remaining:sub(1, last_space - 1))
                    pos = pos + last_space
                else
                    table.insert(lines, segment)
                    pos = pos + width
                end
            end
        end
    end

    return lines
end

--- 转义 ANSI 控制字符
function MailView:_escape(text)
    if not text then return "" end
    return text:gsub("\027", ""):gsub("\t", "        ")
end

--- 绘制分隔线
function MailView:_draw_divider()
    return string.rep("─", self.content_width or 80)
end

--- 渲染头部（返回字符串数组）
function MailView:_render_header(mail)
    local lines = {}
    local width = self.content_width or 80

    -- 发件人
    local from_value = mail.from_name or mail.from or "未知发件人"
    if mail.from_email then
        from_value = from_value .. " <" .. mail.from_email .. ">"
    end
    table.insert(lines, "发件人: " .. self:_truncate(from_value, width - 6))

    -- 收件人
    if mail.to then
        table.insert(lines, "收件人: " .. mail.to)
    end

    -- 日期
    local date_value = self:_format_date(mail.date or mail.timestamp)
    table.insert(lines, "时间: " .. date_value)

    -- 主题
    if mail.subject then
        table.insert(lines, "主题: " .. self:_escape(mail.subject))
    end

    -- 附件
    if self.show_attachments and mail.attachments and #mail.attachments > 0 then
        local attachments_text = ""
        for i, att in ipairs(mail.attachments) do
            if i > 1 then attachments_text = attachments_text .. ", " end
            attachments_text = attachments_text .. att.filename
        end
        table.insert(lines, "附件: " .. attachments_text)
    end

    -- 分隔线
    table.insert(lines, self:_draw_divider())

    return lines
end

--- 渲染正文（返回字符串数组）
function MailView:_render_body(text)
    if not text then return {} end

    local lines = {}
    local wrapped = self:_wrap_text(self:_escape(text), self.text_width)

    for _, line in ipairs(wrapped) do
        table.insert(lines, line)
    end

    return lines
end

--- 渲染邮件（返回完整字符串）
function MailView:render()
    if not self.mail then
        return "选择一封邮件查看内容"
    end

    local lines = {}

    -- 渲染头部
    for _, line in ipairs(self:_render_header(self.mail)) do
        table.insert(lines, line)
    end

    -- 渲染正文
    local body = self.mail.body or self.mail.text or self.mail.raw_body or ""
    for _, line in ipairs(self:_render_body(body)) do
        table.insert(lines, line)
    end

    return table.concat(lines, "\n")
end

--- 设置邮件
function MailView:set_mail(mail)
    self.mail = mail
    self.scroll_y = 0
end

--- 滚动内容
function MailView:scroll(delta)
    local old_scroll = self.scroll_y
    self.scroll_y = math.max(0, math.min(self.max_scroll_y, self.scroll_y + delta))
    return self.scroll_y ~= old_scroll
end

--- 滚动到顶部
function MailView:scroll_top()
    return self:scroll(-self.scroll_y)
end

--- 滚动到底部
function MailView:scroll_bottom()
    return self:scroll(self.max_scroll_y - self.scroll_y)
end

--- 获取附件列表
function MailView:get_attachments()
    if not self.mail then return {} end
    return self.mail.attachments or {}
end

--- 获取邮件信息
function MailView:get_info()
    if not self.mail then return nil end

    return {
        from = self.mail.from,
        from_name = self.mail.from_name,
        to = self.mail.to,
        cc = self.mail.cc,
        subject = self.mail.subject,
        date = self.mail.date,
        has_attachments = self.mail.has_attachments,
        attachments_count = self.mail.attachments and #self.mail.attachments or 0,
    }
end

return _M
