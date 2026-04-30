---
--- 汐源邮箱 TUI - 邮件内容面板
---

local xiyuan_tui_message_panel = {}
local _M = xiyuan_tui_message_panel

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_tui_panel = require("tui.xiyuan_tui.panel.panel")
local xiyuan_tui_style = require("tui.xiyuan_tui.style")

-- ============================================
-- 邮件内容面板
-- ============================================

local MessagePanel = {}
MessagePanel.__index = MessagePanel
setmetatable(MessagePanel, {__index = xiyuan_tui_panel.create()})

function _M.create(options)
    options = options or {}
    options.type = xiyuan_tui_panel.PANEL_TYPES.MESSAGE
    options.title = options.title or "邮件内容"

    local self = xiyuan_tui_panel.create(options)

    -- 邮件数据
    self.message = options.message or nil

    -- 显示模式
    self.show_html = options.show_html or false
    self.show_headers = options.show_headers ~= false

    -- 附件
    self._show_attachments = true

    -- 工具栏
    self.toolbar_height = 1
    self._show_toolbar = options.show_toolbar ~= false

    -- 快捷操作
    self.actions = {
        reply = {key = "r", label = "回复"},
        forward = {key = "f", label = "转发"},
        delete = {key = "d", label = "删除"},
        archive = {key = "a", label = "存档"},
        flag = {key = "s", label = "旗标"},
        print = {key = "p", label = "打印"},
    }

    -- 回调
    self.on_reply = options.on_reply
    self.on_forward = options.on_forward
    self.on_delete = options.on_delete
    self.on_archive = options.on_archive
    self.on_flag = options.on_flag

    return self
end

-- ============================================
-- 内容渲染
-- ============================================

function MessagePanel:_draw_content()
    if not self.message then
        self:_draw_empty_state()
        return
    end

    local start_y = self.y + 1
    local max_y = self.y + self.height - 2
    local y = start_y

    -- 工具栏
    if self._show_toolbar then
        self:_draw_toolbar(y)
        y = y + self.toolbar_height
    end

    -- 头部信息
    if self.show_headers then
        y = self:_draw_headers(y, max_y)
    end

    -- 分隔线
    y = self:_draw_separator(y, max_y)

    -- 邮件正文
    y = self:_draw_body(y, max_y)

    -- 附件
    if self._show_attachments and self.message.attachments and #self.message.attachments > 0 then
        y = self:_draw_attachments(y, max_y)
    end
end

function MessagePanel:_draw_empty_state()
    local center_y = self.y + math.floor(self.height / 2)
    local center_x = self.x + math.floor(self.width / 2)
    local text = "选择一封邮件查看内容"

    self:_draw_text(text, center_x - math.floor(#text / 2), center_y, #text)
end

function MessagePanel:_draw_toolbar(y)
    -- 工具栏背景
    self:_draw_box(self.x, y, self.width, self.toolbar_height, xiyuan_tui_style.Attribute.DIM)

    -- 操作按钮
    local x = self.x + 2
    for _, action in pairs(self.actions) do
        local btn = string.format("[%s]%s", action.key, action.label)
        self:_draw_text(btn, x, y, #btn)
        x = x + #btn + 2
    end

    -- 右对齐：显示模式切换
    if self.show_html then
        self:_draw_text("[H]HTML", self.x + self.width - 9, y, 9)
    else
        self:_draw_text("[H]纯文本", self.x + self.width - 11, y, 11)
    end
end

function MessagePanel:_draw_headers(y, max_y)
    if not self.message then return y end

    local header_height = 8
    local content_width = self.width - 2

    -- 发件人
    local from = self.message.from_name or self.message.from or "未知"
    local from_email = self.message.from or ""
    self:_draw_text("发件人:", self.x + 1, y, 6)
    self:_draw_text(from, self.x + 8, y, 20)
    y = y + 1

    -- 邮箱地址
    if from_email ~= from then
        self:_draw_text(from_email, self.x + 8, y, content_width - 10)
        y = y + 1
    end

    -- 收件人
    local to = self.message.to or "未知"
    self:_draw_text("收件人:", self.x + 1, y, 6)
    self:_draw_text(to, self.x + 8, y, content_width - 10)
    y = y + 1

    -- 抄送
    if self.message.cc and self.message.cc ~= "" then
        self:_draw_text("抄送:", self.x + 1, y, 6)
        self:_draw_text(self.message.cc, self.x + 8, y, content_width - 10)
        y = y + 1
    end

    -- 主题
    local subject = self.message.subject or "(无主题)"
    self:_draw_text("主题:", self.x + 1, y, 6)
    self:_draw_text(subject, self.x + 8, y, content_width - 10)
    y = y + 1

    -- 时间
    local date = self.message.date_str or self:_format_date(self.message.date)
    self:_draw_text("时间:", self.x + 1, y, 6)
    self:_draw_text(date, self.x + 8, y, content_width - 10)
    y = y + 1

    -- 附件数
    if self.message.attachments and #self.message.attachments > 0 then
        self:_draw_text(string.format("附件: %d 个", #self.message.attachments), self.x + 1, y, 20)
        y = y + 1
    end

    return y + 1
end

function MessagePanel:_draw_separator(y, max_y)
    if y > max_y then return y end

    local sep = "─"
    self:_draw_text(sep:rep(self.width - 2), self.x + 1, y, self.width - 2)
    return y + 1
end

function MessagePanel:_draw_body(y, max_y)
    if not self.message then return y end

    local body = self.show_html and self.message.body_html or self.message.body_plain
    if not body or body == "" then
        body = "(无正文)"
    end

    -- 纯文本换行处理
    local lines = self:_wrap_text(body, self.width - 4)

    for i, line in ipairs(lines) do
        if y > max_y then break end
        self:_draw_text(line, self.x + 2, y, self.width - 4)
        y = y + 1
    end

    return y + 1
end

function MessagePanel:_draw_attachments(y, max_y)
    if y > max_y then return y end

    -- 分隔线
    self:_draw_text("─ 附件 ─", self.x + math.floor((self.width - 10) / 2), y, 10)
    y = y + 1

    for _, att in ipairs(self.message.attachments) do
        if y > max_y then break end

        local icon = self:_get_attachment_icon(att.mime_type)
        local text = string.format("%s %s (%.1f KB)", icon, att.name, (att.size or 0) / 1024)
        if #text > self.width - 4 then
            text = text:sub(1, self.width - 8) .. "...)"
        end

        self:_draw_text("[ ] " .. text, self.x + 2, y, self.width - 4)
        y = y + 1
    end

    return y
end

function MessagePanel:_wrap_text(text, max_width)
    local lines = {}
    local current_line = ""

    for word in text:gmatch("[^\n]+") do
        if #current_line + #word + 1 <= max_width then
            current_line = current_line .. (current_line ~= "" and " " or "") .. word
        else
            if current_line ~= "" then
                table.insert(lines, current_line)
            end
            current_line = word
        end
    end

    if current_line ~= "" then
        table.insert(lines, current_line)
    end

    return lines
end

function MessagePanel:_get_attachment_icon(mime_type)
    if not mime_type then return "📎" end

    if mime_type:match("^image/") then
        return "🖼️"
    elseif mime_type:match("^video/") then
        return "🎬"
    elseif mime_type:match("^audio/") then
        return "🎵"
    elseif mime_type:match("pdf") then
        return "📄"
    elseif mime_type:match("zip") or mime_type:match("rar") then
        return "📦"
    elseif mime_type:match("doc") or mime_type:match("docx") then
        return "📝"
    elseif mime_type:match("xls") or mime_type:match("xlsx") then
        return "📊"
    else
        return "📎"
    end
end

function MessagePanel:_format_date(timestamp)
    if not timestamp then return "" end
    return os.date("%Y-%m-%d %H:%M", timestamp)
end

-- ============================================
-- 输入处理
-- ============================================

function MessagePanel:_on_input(ch, key)
    if key == "h" then
        self.show_html = not self.show_html
        return true
    elseif key == "r" and self.on_reply then
        self:on_reply(self.message)
        return true
    elseif key == "f" and self.on_forward then
        self:on_forward(self.message)
        return true
    elseif key == "d" and self.on_delete then
        self:on_delete(self.message)
        return true
    elseif key == "a" and self.on_archive then
        self:on_archive(self.message)
        return true
    elseif key == "s" and self.on_flag then
        self:on_flag(self.message)
        return true
    elseif key == "p" then
        -- 打印
        return true
    end

    return false
end

-- ============================================
-- 方法
-- ============================================

function MessagePanel:set_message(message)
    self.message = message
    self.show_html = false
end

function MessagePanel:get_message()
    return self.message
end

function MessagePanel:clear()
    self.message = nil
end

function MessagePanel:toggle_html()
    self.show_html = not self.show_html
end

function MessagePanel:toggle_attachments()
    self._show_attachments = not self._show_attachments
end

return _M
