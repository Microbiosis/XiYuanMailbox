--[[
    Inbox Screen
    收件箱屏幕
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Inbox interface component
    收件箱界面组件
]]
local _M = {}
-- Import widgets / 引入控件
local Panel = require("xiyuan.ui.widgets.panel")
local Button = require("xiyuan.ui.widgets.button")
local Label = require("xiyuan.ui.widgets.label")
local Mailbox = require("xiyuan.ui.widgets.mailbox")
local Style = require("xiyuan.ui.core.style")
-- InboxScreen class definition
-- 收件箱屏幕类定义 / Inbox Screen Class Definition
local InboxScreen = setmetatable({}, { __index = Panel })
--[[
    Create Inbox Screen
    创建收件箱屏幕 / Create Inbox Screen
    @param options table Configuration options / 配置选项
    @return InboxScreen
]]
function _M.new(options)
    options = options or {}

    local screen = Panel.new({
        width = options.width or 100,
        height = options.height or 30,
        show_border = false,
    })
    setmetatable(screen, { __index = InboxScreen })

    -- Screen properties / 屏幕属性
    screen.type = "InboxScreen"
    screen.theme = options.theme

    -- Account info / 账户信息
    screen.account = options.account or {
        email = "user@example.com",
        name = "用户",
    }

    -- Create child widgets / 创建子组件
    screen:_create_widgets()

    return screen
end
--[[
    Create Child Widgets
    创建子组件 / Create Child Widgets
]]
function InboxScreen:_create_widgets()
    -- 左侧边栏
    self.sidebar = Panel.new({
        width = 20,
        height = self.height,
        show_border = true,
    })
    self.sidebar:set_flex_direction(Style.FlexDirection.COLUMN)

    -- 用户信息
    self.user_panel = Panel.new({
        width = 18,
        height = 4,
        show_border = false,
    })

    self.user_avatar = Label.new({
        text = "👤",
        width = 3,
        height = 2,
    })

    self.user_name = Label.new({
        text = self.account.name,
        width = 15,
        height = 1,
    })

    self.user_email = Label.new({
        text = self.account.email,
        width = 15,
        height = 1,
        fg_color = Style.color(150, 150, 150),
    })

    self.user_panel:add_child(self.user_avatar)
    self.user_panel:add_child(self.user_name)
    self.user_panel:add_child(self.user_email)

    -- 文件夹列表
    self.folder_panel = Panel.new({
        width = 18,
        height = 12,
        show_border = false,
    })

    local folders = {
        { icon = "📥", name = "收件箱", count = 12, selected = true },
        { icon = "📤", name = "已发送", count = 5 },
        { icon = "📝", name = "草稿箱", count = 2 },
        { icon = "⭐", name = "星标邮件", count = 3 },
        { icon = "🗑️", name = "垃圾箱", count = 0 },
    }

    for _, folder in ipairs(folders) do
        local item = self:_create_folder_item(folder)
        self.folder_panel:add_child(item)
    end

    -- 新建邮件按钮
    self.compose_btn = Button.new({
        text = "✏️ 写邮件",
        width = 18,
        height = 3,
    })

    -- 搜索栏
    self.search_panel = Panel.new({
        width = self.width - 22,
        height = 3,
        show_border = true,
    })

    self.search_label = Label.new({
        text = "🔍 搜索邮件...",
        width = 10,
        height = 1,
        fg_color = Style.color(150, 150, 150),
    })

    self.search_panel:add_child(self.search_label)

    -- 邮件列表
    self.mail_list = Mailbox.new_mail_list({
        width = self.width - 22,
        height = self.height - 6,
    })

    -- 连接邮件列表点击事件
    self.mail_list.on_item_click = function(index, mail,_)
        if self.on_mail_selected then
            self:on_mail_selected(index, mail)
        end
    end

    -- 组装界面
    self.sidebar:add_child(self.user_panel)
    self.sidebar:add_child(self.folder_panel)
    self.sidebar:add_child(self.compose_btn)

    self:add_child(self.sidebar)
    self:add_child(self.search_panel)
    self:add_child(self.mail_list)
end
--[[
    创建文件夹项
    @param folder table 文件夹信息
    @return Panel
]]
function InboxScreen._create_folder_item(folder)
    local item = Panel.new({
        width = 18,
        height = 1,
        show_border = false,
    })

    item.folder_data = folder
    item.is_selected = folder.selected or false

    local icon_label = Label.new({
        text = folder.icon,
        width = 2,
        height = 1,
    })

    local name_label = Label.new({
        text = folder.name,
        width = 10,
        height = 1,
    })

    local count_label = Label.new({
        text = tostring(folder.count),
        width = 4,
        align = "right",
        height = 1,
        fg_color = Style.color(150, 150, 150),
    })

    item:add_child(icon_label)
    item:add_child(name_label)
    item:add_child(count_label)

    -- 选中时的背景色
    if item.is_selected then
        item.colors.bg = Style.color(0, 80, 150)
    end

    return item
end
--[[
    加载邮件列表
    @param mails table 邮件列表
]]
function InboxScreen:load_mails(mails)
    self.mail_list:set_mails(mails)
end
--[[
    添加邮件
    @param mail table 邮件数据
]]
function InboxScreen:add_mail(mail)
    self.mail_list:add_mail(mail)
end
--[[
    删除邮件
    @param index number 邮件索引
]]
function InboxScreen:delete_mail(index)
    self.mail_list:delete_mail(index)
end
--[[
    刷新列表
]]
function InboxScreen:refresh()
    self.mail_list:mark_dirty()
end
--[[
    设置新邮件按钮回调
    @param callback function 回调函数
]]
function InboxScreen:on_compose(callback)
    self.compose_btn.on_click = callback
end
--[[
    获取选中的邮件
    @return table|nil 选中的邮件
]]
function InboxScreen:get_selected_mail()
    return self.mail_list:get_selected_item()
end
--[[
    设置主题
    @param theme table 主题对象
]]
function InboxScreen:set_theme(theme)
    self.theme = theme
    -- 预留：应用主题到所有子组件
end
return _M
