--[[
    Compose Screen
    写邮件屏幕
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Email compose interface component
    邮件编辑界面组件
]]
local _M = {}
-- Import widgets / 引入控件
local Panel = require("xiyuan.ui.widgets.panel")
local Button = require("xiyuan.ui.widgets.button")
local Input = require("xiyuan.ui.widgets.input")
local Label = require("xiyuan.ui.widgets.label")
local Style = require("xiyuan.ui.core.style")
-- ComposeScreen class definition
-- 撰写邮件屏幕类定义 / Compose Screen Class Definition
local ComposeScreen = setmetatable({}, { __index = Panel })
--[[
    Create Compose Screen
    创建写邮件屏幕 / Create Compose Screen
    @param options table Configuration options / 配置选项
    @return ComposeScreen
]]
function _M.new(options)
    options = options or {}

    local screen = Panel.new({
        width = options.width or 100,
        height = options.height or 30,
        show_border = false,
    })
    setmetatable(screen, { __index = ComposeScreen })

    -- Screen properties / 屏幕属性
    screen.type = "ComposeScreen"
    screen.theme = options.theme

    -- Sender account / 发件人账户
    screen.from_account = options.from_account or {
        email = "user@example.com",
        name = "用户",
    }

    -- Email draft / 邮件草稿
    screen.draft = {
        to = "",
        cc = "",
        bcc = "",
        subject = "",
        body = "",
        attachments = {},
    }

    -- Create child widgets / 创建子组件
    screen:_create_widgets()

    return screen
end
--[[
    Create Child Widgets
    创建子组件 / Create Child Widgets
]]
function ComposeScreen:_create_widgets()
    -- 工具栏
    self.toolbar = Panel.new({
        width = self.width,
        height = 3,
        show_border = false,
    })

    self.send_btn = Button.new({
        text = "📤 发送",
        width = 10,
        height = 2,
    })

    self.attach_btn = Button.new({
        text = "📎 附件",
        width = 10,
        height = 2,
    })

    self.discard_btn = Button.new({
        text = "🗑️ 丢弃",
        width = 10,
        height = 2,
    })

    self.save_draft_btn = Button.new({
        text = "💾 保存草稿",
        width = 12,
        height = 2,
    })

    self.toolbar:add_child(self.send_btn)
    self.toolbar:add_child(self.attach_btn)
    self.toolbar:add_child(self.discard_btn)
    self.toolbar:add_child(self.save_draft_btn)

    -- 发件人
    self.from_panel = self:_create_field_panel("发件人:", self.from_account.email)
    self.from_label = self.from_panel.children[2]
    self.from_label:set_text(self.from_account.name .. " <" .. self.from_account.email .. ">")

    -- 收件人
    self.to_panel = self:_create_field_panel("收件人:", "")
    self.to_input = self.to_panel.children[2]
    self.to_input.placeholder = "输入收件人邮箱..."

    -- 抄送
    self.cc_panel = self:_create_field_panel("抄送:", "")
    self.cc_input = self.cc_panel.children[2]
    self.cc_input.placeholder = "输入抄送邮箱..."

    -- 密送
    self.bcc_panel = self:_create_field_panel("密送:", "")
    self.bcc_input = self.bcc_panel.children[2]
    self.bcc_input.placeholder = "输入密送邮箱..."

    -- 主题
    self.subject_panel = self:_create_field_panel("主题:", "")
    self.subject_input = self.subject_panel.children[2]
    self.subject_input.placeholder = "输入邮件主题..."

    -- 分隔线
    self.divider = Panel.new({
        width = self.width,
        height = 1,
        show_border = false,
    })

    -- 正文区域
    self.body_panel = Panel.new({
        width = self.width - 2,
        height = self.height - 18,
        show_border = true,
    })

    self.body_input = Input.new({
        placeholder = "在此输入邮件内容...",
        width = self.width - 6,
        height = self.body_panel.height - 2,
    })
    self.body_input.multiline = true
    self.body_input.readonly = false

    self.body_panel:add_child(self.body_input)

    -- 附件区域
    self.attachment_panel = Panel.new({
        width = self.width,
        height = 3,
        show_border = true,
    })

    self.attachment_label = Label.new({
        text = "📎 附件: (无)",
        width = self.width - 4,
        height = 1,
        fg_color = Style.color(150, 150, 150),
    })

    self.attachment_panel:add_child(self.attachment_label)

    -- 组装界面
    self:add_child(self.toolbar)
    self:add_child(self.from_panel)
    self:add_child(self.to_panel)
    self:add_child(self.cc_panel)
    self:add_child(self.bcc_panel)
    self:add_child(self.subject_panel)
    self:add_child(self.divider)
    self:add_child(self.body_panel)
    self:add_child(self.attachment_panel)

    -- 绑定按钮事件
    self:_bind_events()
end
--[[
    创建字段面板
    @param label_text string 标签文本
    @param value string 值
    @return Panel
]]
function ComposeScreen:_create_field_panel(label_text, value)
    local panel = Panel.new({
        width = self.width,
        height = 2,
        show_border = false,
    })

    local label = Label.new({
        text = label_text,
        width = 8,
        height = 1,
    })

    local input = Input.new({
        value = value,
        width = self.width - 10,
        height = 1,
    })

    panel:add_child(label)
    panel:add_child(input)

    return panel
end
--[[
    绑定事件
]]
function ComposeScreen:_bind_events()
    -- 发送按钮
    self.send_btn.on_click = function()
        if self:validate() then
            local mail = self:get_mail_data()
            if self.on_send then
                self:on_send(mail)
            end
        end
    end

    -- 保存草稿
    self.save_draft_btn.on_click = function()
        local draft = self:get_mail_data()
        if self.on_save_draft then
            self:on_save_draft(draft)
        end
    end

    -- 丢弃
    self.discard_btn.on_click = function()
        if self.on_discard then
            self:on_discard()
        end
    end

    -- 添加附件
    self.attach_btn.on_click = function()
        if self.on_attach then
            self:on_attach()
        end
    end
end
--[[
    获取邮件数据
    @return table 邮件数据
]]
function ComposeScreen:get_mail_data()
    return {
        from = self.from_account.email,
        from_name = self.from_account.name,
        to = self.to_input:get_value(),
        cc = self.cc_input:get_value(),
        bcc = self.bcc_input:get_value(),
        subject = self.subject_input:get_value(),
        body = self.body_input:get_value(),
        attachments = self.draft.attachments,
    }
end
--[[
    验证邮件
    @return boolean, string 验证是否通过，错误消息
]]
function ComposeScreen:validate()
    local to = self.to_input:get_value()
    if not to or to == "" then
        return false, "请输入收件人地址"
    end

    -- 简单验证邮箱格式
    if not to:match("[@%.]") then
        return false, "收件人地址格式不正确"
    end

    return true, nil
end
--[[
    添加附件
    @param filename string 文件名
    @param path string 文件路径
]]
function ComposeScreen:add_attachment(filename, path)
    table.insert(self.draft.attachments, {
        filename = filename,
        path = path,
    })
    self:_update_attachment_label()
end
--[[
    移除附件
    @param index number 索引
]]
function ComposeScreen:remove_attachment(index)
    if index >= 1 and index <= #self.draft.attachments then
        table.remove(self.draft.attachments, index)
        self:_update_attachment_label()
    end
end
--[[
    更新附件标签
]]
function ComposeScreen:_update_attachment_label()
    local count = #self.draft.attachments
    if count == 0 then
        self.attachment_label:set_text("📎 附件: (无)")
    else
        local names = {}
        for _, att in ipairs(self.draft.attachments) do
            table.insert(names, att.filename)
        end
        self.attachment_label:set_text("📎 附件: " .. table.concat(names, ", "))
    end
end
--[[
    设置草稿数据
    @param draft table 草稿数据
]]
function ComposeScreen:set_draft(draft)
    self.draft = draft or {}
    self.to_input:set_value(draft.to or "")
    self.cc_input:set_value(draft.cc or "")
    self.bcc_input:set_value(draft.bcc or "")
    self.subject_input:set_value(draft.subject or "")
    self.body_input:set_value(draft.body or "")
    self:_update_attachment_label()
end
--[[
    清空表单
]]
function ComposeScreen:clear()
    self.draft = {
        to = "",
        cc = "",
        bcc = "",
        subject = "",
        body = "",
        attachments = {},
    }
    self.to_input:clear()
    self.cc_input:clear()
    self.bcc_input:clear()
    self.subject_input:clear()
    self.body_input:clear()
    self:_update_attachment_label()
end
--[[
    设置主题
    @param theme table 主题对象
]]
function ComposeScreen:set_theme(theme)
    self.theme = theme
    -- 预留：应用主题到所有子组件
end
return _M
