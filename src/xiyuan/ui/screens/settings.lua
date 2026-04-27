--[[
    Settings Screen
    设置屏幕主入口

    设置界面组件，整合所有设置子模块

    @version 1.1.0
]]
local _M = {}
-- 引入版本信息
local version_info = require("xiyuan.version")
-- 引入控件
local Panel = require("xiyuan.ui.widgets.panel")
local Button = require("xiyuan.ui.widgets.button")
-- 引入样式和布局
-- 引入设置子模块
local AccountSection = require("xiyuan.ui.screens.settings.sections.account")
local ServerSection = require("xiyuan.ui.screens.settings.sections.server")
local AppearanceSection = require("xiyuan.ui.screens.settings.sections.appearance")
local NotificationsSection = require("xiyuan.ui.screens.settings.sections.notifications")
local AboutSection = require("xiyuan.ui.screens.settings.sections.about")
-- section映射表（用于表驱动）
local section_map = {
    account = "account_section",
    server = "server_section",
    appearance = "appearance_section",
    notifications = "notifications_section",
    about = "about_section",
}
-- section隐藏映射（用于统一隐藏操作）
local section_hide_list = {
    "account_section",
    "server_section",
    "appearance_section",
    "notifications_section",
    "about_section",
}
--================================
-- 主模块定义区域
--================================
--[[
    创建设置屏幕
    @param options table 配置选项
    @return SettingsScreen
]]
function _M.new(options)
    options = options or {}

    local screen = Panel.new({
        width = options.width or 80,
        height = options.height or 30,
        show_border = false,
    })
    setmetatable(screen, { __index = _M.SettingsScreen })

    -- 屏幕属性
    screen.type = "SettingsScreen"
    screen.theme = options.theme
    screen.current_section = "account"

    -- 设置数据
    screen.settings = options.settings or {
        -- 账户设置
        account = {
            email = "user@example.com",
            display_name = "用户",
            signature = "",
        },
        -- 服务器设置
        server = {
            imap_host = "imap.example.com",
            imap_port = 993,
            imap_ssl = true,
            smtp_host = "smtp.example.com",
            smtp_port = 465,
            smtp_ssl = true,
        },
        -- 外观设置
        appearance = {
            theme = "dark",
            font_size = 14,
        },
        -- 通知设置
        notifications = {
            enabled = true,
            sound = true,
        },
    }

    -- 创建子组件
    screen:_create_widgets()

    return screen
end
--================================
-- SettingsScreen 类方法
--================================
--[[
    创建子组件
]]
function _M.SettingsScreen:_create_widgets()
    self:_create_navigation_panel()
    self:_create_content_panel()
    self:_create_all_sections()
    self:_show_section("account")
end
--[[
    创建导航面板
]]
function _M.SettingsScreen:_create_navigation_panel()
    self.nav_panel = Panel.new({
        width = 18,
        height = self.height,
        show_border = true,
    })

    local sections = {
        { id = "account", icon = "👤", name = "账户" },
        { id = "server", icon = "🖥️", name = "服务器" },
        { id = "appearance", icon = "🎨", name = "外观" },
        { id = "notifications", icon = "🔔", name = "通知" },
        { id = "about", icon = "ℹ️", name = "关于" },
    }

    for _, section in ipairs(sections) do
        local btn = Button.new({
            text = section.icon .. " " .. section.name,
            width = 16,
            height = 3,
        })
        btn.section_id = section.id

        if section.id == self.current_section then
            btn.flags.checked = true
        end

        -- 绑定点击事件
        btn.onClick = function()
            self:_show_section(section.id)
        end

        self.nav_panel:add_child(btn)
    end

    self:add_child(self.nav_panel)
end
--[[
    创建内容面板
]]
function _M.SettingsScreen:_create_content_panel()
    self.content_panel = Panel.new({
        width = self.width - 20,
        height = self.height,
        show_border = false,
    })

    self:add_child(self.content_panel)
end
--[[
    创建所有设置页面
]]
function _M.SettingsScreen:_create_all_sections()
    -- 账户设置
    self.account_section, self.account_controls = AccountSection.create(
        self.content_panel, self.settings.account
    )

    -- 服务器设置
    self.server_section, self.server_controls = ServerSection.create(
        self.content_panel, self.settings.server
    )

    -- 外观设置
    self.appearance_section, self.appearance_controls = AppearanceSection.create(
        self.content_panel, self.settings.appearance
    )

    -- 通知设置
    self.notifications_section, self.notifications_controls = NotificationsSection.create(
        self.content_panel, self.settings.notifications
    )

    -- 关于页面
    self.about_section, self.about_controls = AboutSection.create(
        self.content_panel, version_info
    )
end
--================================
-- 核心功能方法
--================================
--[[
    显示指定页面（使用表驱动重构）
    @param section_id string 页面ID
]]
function _M.SettingsScreen:_show_section(section_id)
    self.current_section = section_id

    -- 隐藏所有页面
    for _, section_name in ipairs(section_hide_list) do
        local section = self[section_name]
        if section then
            section:hide()
        end
    end

    -- 更新导航按钮状态
    for _, child in ipairs(self.nav_panel.children or {}) do
        if child.section_id then
            if child.section_id == section_id then
                child.flags.checked = true
            else
                child.flags.checked = false
            end
        end
    end

    -- 显示指定页面
    local section_key = section_map[section_id]
    if section_key then
        local section_panel = self[section_key]
        if section_panel then
            section_panel:show()
        end
    end
end
--[[
    获取设置数据
    @return table 设置数据
]]
function _M.SettingsScreen:get_settings()
    -- 从UI更新设置
    if self.account_controls.email then
        self.settings.account.email = self.account_controls.email:get_value()
    end
    if self.account_controls.display_name then
        self.settings.account.display_name = self.account_controls.display_name:get_value()
    end
    if self.account_controls.signature then
        self.settings.account.signature = self.account_controls.signature:get_value()
    end

    return self.settings
end
--[[
    设置主题
    @param theme table 主题对象
]]
function _M.SettingsScreen:set_theme(theme)
    self.theme = theme
    -- 预留：应用主题到所有子组件
end
_M.SettingsScreen = setmetatable({}, { __index = Panel })
return _M
