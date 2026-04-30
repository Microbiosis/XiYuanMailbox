---
--- 汐源邮箱 TUI - 邮件编辑面板
---

local xiyuan_tui_compose_panel = {}
local _M = xiyuan_tui_compose_panel

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_tui_panel = require("tui.xiyuan_tui.panel.panel")
local xiyuan_tui_style = require("tui.xiyuan_tui.style")
local xiyuan_tui_textbox = require("tui.xiyuan_tui.textbox")

-- ============================================
-- 编辑面板
-- ============================================

local ComposePanel = {}
ComposePanel.__index = ComposePanel
setmetatable(ComposePanel, {__index = xiyuan_tui_panel.create()})

function _M.create(options)
    options = options or {}
    options.type = xiyuan_tui_panel.PANEL_TYPES.COMPOSE
    options.title = options.title or "写邮件"

    local self = xiyuan_tui_panel.create(options)

    -- 编辑字段
    self.fields = {
        to = "",
        cc = "",
        bcc = "",
        subject = "",
    }

    -- 正文
    self.body = ""
    self.is_html = false

    -- 附件
    self.attachments = {}

    -- 输入框
    self._active_field = "to"
    self._textbox = xiyuan_tui_textbox.create({
        multiline = true,
        height = 10,
    })

    -- 标签行高度
    self._label_height = 1
    self._header_height = 6  -- To/Cc/Bcc/Subject 4行 + 1分隔

    -- 工具栏
    self.toolbar_height = 1

    -- 快捷操作
    self.actions = {
        send = {key = "ctrl-enter", label = "发送"},
        save = {key = "ctrl-s", label = "存草稿"},
        attach = {key = "ctrl-a", label = "添加附件"},
        cancel = {key = "esc", label = "取消"},
    }

    -- 模式
    self.mode = "compose"  -- compose, reply, forward, draft

    -- 回调
    self.on_send = options.on_send
    self.on_save_draft = options.on_save_draft
    self.on_cancel = options.on_cancel
    self.on_attach = options.on_attach

    return self
end

-- ============================================
-- 内容渲染
-- ============================================

function ComposePanel:_draw_content()
    local y = self.y + 1
    local max_y = self.y + self.height - 2
    local content_width = self.width - 2

    -- 工具栏
    self:_draw_toolbar(y)
    y = y + self.toolbar_height + 1

    -- 头部字段
    y = self:_draw_header(y, content_width)

    -- 分隔线
    if y <= max_y then
        self:_draw_text("─" .. "─":rep(content_width - 1), self.x + 1, y, content_width)
        y = y + 1
    end

    -- 正文输入
    self:_textbox.y = y
    self:_textbox.x = self.x + 1
    self:_textbox.content_width = content_width
    self:_textbox.content_height = max_y - y + 1
    self:_textbox:focused = (self._active_field == "body")
    self:_textbox:on_draw()

    -- 附件列表（底部）
    if #self.attachments > 0 then
        self:_draw_attachments(max_y - 1, content_width)
    end
end

function ComposePanel:_draw_toolbar(y)
    -- 工具栏背景
    self:_draw_box(self.x, y, self.width, self.toolbar_height, xiyuan_tui_style.Attribute.DIM)

    local x = self.x + 1

    -- 模式标签
    local mode_label = "写邮件"
    if self.mode == "reply" then
        mode_label = "回复"
    elseif self.mode == "forward" then
        mode_label = "转发"
    elseif self.mode == "draft" then
        mode_label = "草稿"
    end
    self:_draw_text(mode_label, x, y, #mode_label)
    x = x + #mode_label + 3

    -- 操作按钮
    for _, action in pairs(self.actions) do
        local btn = string.format("[%s]", action.label)
        self:_draw_text(btn, x, y, #btn)
        x = x + #btn + 1

        if x > self.x + self.width - 40 then
            break
        end
    end

    -- 右对齐：附件数
    if #self.attachments > 0 then
        local att_text = string.format("📎 %d 个附件", #self.attachments)
        self:_draw_text(att_text, self.x + self.width - #att_text - 1, y, #att_text)
    end
end

function ComposePanel:_draw_header(y, content_width)
    local field_y = y
    local field_width = content_width

    -- 发件人（只读）
    self:_draw_text("发件人:", self.x + 1, field_y, 6)
    self:_draw_text(self.from or "(未设置账户)", self.x + 8, field_y, field_width - 10)
    field_y = field_y + 1

    -- 收件人
    self:_draw_field_row("收件人:", "to", field_y, field_width)
    field_y = field_y + 1

    -- 抄送
    self:_draw_field_row("抄送:", "cc", field_y, field_width)
    field_y = field_y + 1

    -- 密送
    self:_draw_field_row("密送:", "bcc", field_y, field_width)
    field_y = field_y + 1

    -- 主题
    self:_draw_field_row("主题:", "subject", field_y, field_width)

    return field_y + 1
end

function ComposePanel:_draw_field_row(label, field_name, y, max_width)
    self:_draw_text(label, self.x + 1, y, 6)

    local value = self.fields[field_name] or ""
    local is_active = (self._active_field == field_name)

    if is_active and self._focused then
        -- 活动字段高亮
        self:_draw_box(self.x + 8, y, max_width - 10, 1, xiyuan_tui_style.Attribute.UNDERLINE)
    end

    if value == "" then
        local placeholder = field_name == "to" and "输入收件人邮箱..." or ""
        if placeholder ~= "" then
            self:_draw_text(placeholder, self.x + 8, y, #placeholder, xiyuan_tui_style.Attribute.DIM)
        end
    else
        if #value > max_width - 10 then
            value = value:sub(1, max_width - 13) .. "..."
        end
        self:_draw_text(value, self.x + 8, y, max_width - 10)
    end
end

function ComposePanel:_draw_attachments(y, width)
    local att_text = string.format("附件: %s", self.attachments[1].name)
    if #self.attachments > 1 then
        att_text = att_text .. string.format(" (+%d)", #self.attachments - 1)
    end
    self:_draw_text(att_text, self.x + 1, y, width)
end

-- ============================================
-- 输入处理
-- ============================================

function ComposePanel:_on_input(ch, key)
    -- 全局快捷键
    if key == "ctrl-enter" and self.on_send then
        self:_do_send()
        return true
    elseif key == "ctrl-s" and self.on_save_draft then
        self:_do_save_draft()
        return true
    elseif key == "ctrl-a" and self.on_attach then
        if self.on_attach() then return true end
    elseif key == "esc" then
        self:_do_cancel()
        return true
    end

    -- Tab 切换字段
    if key == "tab" then
        self:_next_field()
        return true
    elseif key == "shift-tab" then
        self:_prev_field()
        return true
    end

    -- 字段导航
    if key == "up" or key == "down" then
        if self._active_field == "body" then
            -- 从正文切回主题
            self._active_field = "subject"
        else
            self:_next_field()
        end
        return true
    end

    -- 活动字段输入
    if self._active_field == "body" then
        return self._textbox:on_input(ch, key)
    else
        return self:_handle_field_input(ch, key)
    end

    return false
end

function ComposePanel:_handle_field_input(ch, key)
    local field = self._active_field
    if not field then return false end

    if key == "backspace" then
        if #self.fields[field] > 0 then
            self.fields[field] = self.fields[field]:sub(1, -2)
        end
        return true
    elseif key == "delete" then
        self.fields[field] = ""
        return true
    elseif ch then
        local char = string.char(ch)
        if #char == 1 then
            self.fields[field] = self.fields[field] .. char
            return true
        end
    end

    return false
end

function ComposePanel:_next_field()
    local order = {"to", "cc", "bcc", "subject", "body"}
    for i, f in ipairs(order) do
        if f == self._active_field then
            self._active_field = order[math.min(i + 1, #order)]
            return
        end
    end
end

function ComposePanel:_prev_field()
    local order = {"to", "cc", "bcc", "subject", "body"}
    for i, f in ipairs(order) do
        if f == self._active_field then
            self._active_field = order[math.max(i - 1, 1)]
            return
        end
    end
end

function ComposePanel:_do_send()
    if not self:_validate() then
        return
    end

    local email = self:_build_email()
    if self.on_send then
        self.on_send(email)
    end
end

function ComposePanel:_do_save_draft()
    local email = self:_build_email()
    if self.on_save_draft then
        self.on_save_draft(email)
    end
end

function ComposePanel:_do_cancel()
    if self.on_cancel then
        self.on_cancel()
    end
end

function ComposePanel:_validate()
    -- 验证收件人
    if not self.fields.to or self.fields.to == "" then
        self._active_field = "to"
        return false
    end

    return true
end

function ComposePanel:_build_email()
    return {
        to = self.fields.to,
        cc = self.fields.cc,
        bcc = self.fields.bcc,
        subject = self.fields.subject,
        body = self._textbox:get_value(),
        is_html = self.is_html,
        attachments = self.attachments,
    }
end

-- ============================================
-- 方法
-- ============================================

function ComposePanel:set_from(email)
    self.from = email
end

function ComposePanel:set_to(email)
    self.fields.to = email
end

function ComposePanel:set_subject(subject)
    self.fields.subject = subject
end

function ComposePanel:set_body(body)
    self._textbox:set_value(body)
end

function ComposePanel:set_mode(mode)
    self.mode = mode
end

function ComposePanel:add_attachment(file)
    table.insert(self.attachments, file)
end

function ComposePanel:remove_attachment(index)
    if index >= 1 and index <= #self.attachments then
        table.remove(self.attachments, index)
    end
end

function ComposePanel:clear()
    self.fields = {to = "", cc = "", bcc = "", subject = ""}
    self._textbox:set_value("")
    self.attachments = {}
    self._active_field = "to"
end

function ComposePanel:get_email()
    return self:_build_email()
end

return _M
