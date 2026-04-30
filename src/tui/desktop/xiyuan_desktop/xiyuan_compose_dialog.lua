--[[
  xiyuan_desktop/xiyuan_compose_dialog.lua - 写邮件对话框

  提供完整的邮件编辑界面
]]

local EventBus = require("tui.desktop.xiyuan_desktop.event_bus")

local ComposeDialog = {}
ComposeDialog.__index = ComposeDialog

-- 编辑模式
ComposeDialog.MODE = {
    COMPOSE = "compose",       -- 新邮件
    REPLY = "reply",           -- 回复
    REPLY_ALL = "reply_all",   -- 全部回复
    FORWARD = "forward",       -- 转发
    DRAFT = "draft",           -- 草稿编辑
}

-- 创建写邮件对话框
function ComposeDialog.new(config)
    local self = setmetatable({}, ComposeDialog)

    -- 配置
    self.title = config.title or "新邮件"
    self.width = config.width or 700
    self.height = config.height or 600
    self.modal = true
    self.resizable = true
    self.min_width = 500
    self.min_height = 400

    -- 编辑模式
    self.mode = config.mode or ComposeDialog.MODE.COMPOSE
    self.original_message = config.original_message

    -- 邮件内容
    self.to = config.to or ""
    self.cc = config.cc or ""
    self.bcc = config.bcc or ""
    self.subject = config.subject or ""
    self.body = config.body or ""
    self.attachments = {}

    -- 编辑器组件（模拟）
    self.to_input = {text = self.to}
    self.cc_input = {text = self.cc}
    self.bcc_input = {text = self.bcc}
    self.subject_input = {text = self.subject}
    self.body_editor = {text = self.body}

    -- 回调
    self.on_send = config.on_send
    self.on_save_draft = config.on_save_draft
    self.on_attach = config.on_attach
    self.on_discard = config.on_discard
    self.on_close = config.on_close

    -- 事件总线
    self.event_bus = EventBus.new()

    -- 初始化
    self:_initialize()

    return self
end

-- 初始化
function ComposeDialog:_initialize()
    -- 子菜单使用简单数组表示
    self.menus = {
        {label = "文件", items = {
            {label = "保存", action = "save"},
            {label = "另存为", action = "save_as"},
            {type = "separator"},
            {label = "关闭", action = "close"},
        }},
        {label = "编辑", items = {
            {label = "撤销", action = "undo"},
            {label = "重做", action = "redo"},
            {type = "separator"},
            {label = "剪切", action = "cut"},
            {label = "复制", action = "copy"},
            {label = "粘贴", action = "paste"},
        }},
        {label = "插入", items = {
            {label = "附件", action = "attach"},
            {label = "签名", action = "signature"},
        }},
    }

    -- 根据模式设置初始值
    self:_apply_mode()
end

-- 应用模式
function ComposeDialog:_apply_mode()
    if self.mode == ComposeDialog.MODE.REPLY then
        if self.original_message then
            self.to = self.original_message.from_email or ""
            self.subject = self:_get_reply_subject(self.original_message.subject)
            self.body = self:_get_reply_header(self.original_message) .. "\n\n"
        end
    elseif self.mode == ComposeDialog.MODE.REPLY_ALL then
        if self.original_message then
            self.to = self.original_message.from_email or ""
            if self.original_message.cc then
                self.cc = self.original_message.cc
            end
            self.subject = self:_get_reply_subject(self.original_message.subject)
            self.body = self:_get_reply_header(self.original_message) .. "\n\n"
        end
    elseif self.mode == ComposeDialog.MODE.FORWARD then
        if self.original_message then
            self.subject = self:_get_forward_subject(self.original_message.subject)
            self.body = self:_get_forward_header(self.original_message) .. "\n\n"
            if self.original_message.attachments then
                for _, att in ipairs(self.original_message.attachments) do
                    self:add_attachment(att)
                end
            end
        end
    end

    -- 更新输入框
    self:_update_inputs()
end

-- 更新输入框
function ComposeDialog:_update_inputs()
    if self.to_input then self.to_input.text = self.to end
    if self.cc_input then self.cc_input.text = self.cc end
    if self.bcc_input then self.bcc_input.text = self.bcc end
    if self.subject_input then self.subject_input.text = self.subject end
    if self.body_editor then self.body_editor.text = self.body end
end

-- 获取回复主题
function ComposeDialog:_get_reply_subject(subject)
    if not subject then return "" end
    if subject:match("^Re:") then
        return subject
    end
    return "Re: " .. subject
end

-- 获取转发主题
function ComposeDialog:_get_forward_subject(subject)
    if not subject then return "" end
    if subject:match("^Fwd:") then
        return subject
    end
    return "Fwd: " .. subject
end

-- 获取回复头部
function ComposeDialog:_get_reply_header(message)
    local date = os.date("%Y-%m-%d %H:%M", message.date or os.time())
    local body = message.body_plain or ""
    return string.format(
        "%s 写道:\n> %s",
        message.from or "某人",
        body:gsub("\n", "\n> ")
    )
end

-- 获取转发头部
function ComposeDialog:_get_forward_header(message)
    local date = os.date("%Y-%m-%d %H:%M", message.date or os.time())
    return string.format(
        "---------- Forwarded message ----------\n" ..
        "From: %s <%s>\n" ..
        "Date: %s\n" ..
        "Subject: %s\n" ..
        "To: %s\n\n",
        message.from or "",
        message.from_email or "",
        date,
        message.subject or "",
        message.to or ""
    )
end

-- ============================================
-- 公共方法
-- ============================================

-- 获取邮件数据
function ComposeDialog:get_mail_data()
    return {
        to = self.to_input and self.to_input.text or self.to,
        cc = self.cc_input and self.cc_input.text or self.cc,
        bcc = self.bcc_input and self.bcc_input.text or self.bcc,
        subject = self.subject_input and self.subject_input.text or self.subject,
        body = self.body_editor and self.body_editor.text or self.body,
        attachments = self.attachments,
        mode = self.mode,
        original_message_id = self.original_message and self.original_message.id,
    }
end

-- 添加附件
function ComposeDialog:add_attachment(file)
    table.insert(self.attachments, file)
    self:_update_attachment_display()
end

-- 移除附件
function ComposeDialog:remove_attachment(index)
    if index >= 1 and index <= #self.attachments then
        table.remove(self.attachments, index)
        self:_update_attachment_display()
    end
end

-- 更新附件显示
function ComposeDialog:_update_attachment_display()
    -- 附件数量更新
end

-- 设置收件人
function ComposeDialog:set_to(address)
    self.to = address
    if self.to_input then self.to_input.text = address end
end

-- 设置抄送
function ComposeDialog:set_cc(addresses)
    self.cc = addresses
    if self.cc_input then self.cc_input.text = addresses end
end

-- 设置主题
function ComposeDialog:set_subject(subject)
    self.subject = subject
    if self.subject_input then self.subject_input.text = subject end
end

-- 设置正文
function ComposeDialog:set_body(body)
    self.body = body
    if self.body_editor then self.body_editor.text = body end
end

-- 发送
function ComposeDialog:send()
    local mail = self:get_mail_data()
    if self.on_send then
        self.on_send(mail)
    end
end

-- 保存草稿
function ComposeDialog:save_draft()
    local mail = self:get_mail_data()
    if self.on_save_draft then
        self.on_save_draft(mail)
    end
end

-- 丢弃
function ComposeDialog:discard()
    if self.on_discard then
        self.on_discard()
    end
end

-- 关闭
function ComposeDialog:close()
    if self.on_close then
        self.on_close()
    end
end

return ComposeDialog
