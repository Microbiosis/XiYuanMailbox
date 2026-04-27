--[[
    Server Settings Section
    服务器设置页面

    @version 1.1.0
]]
local _M = {}
-- 延迟加载
local Helpers
local function getHelpers()
    if not Helpers then
        Helpers = require("xiyuan.ui.screens.settings.helpers")
    end
    return Helpers
end
--[[
    创建服务器设置面板
    @param parentPanel table 父面板
    @param settings table 设置数据
    @return Panel, table 返回面板和控件引用
]]
function _M.create(parentPanel, settings)
    -- 获取辅助函数
    getHelpers()

    local section = Helpers.createSectionPanel(parentPanel,
        parentPanel.width - 2, parentPanel.height - 2)

    local y = 1
    local controls = {}

    -- IMAP 设置标题
    Helpers.createSectionTitle("IMAP 服务器", 20, section, y)
    y = y + 2

    -- IMAP 主机
    controls.imap_host = Helpers.createSettingRow("主机:", settings.imap_host or "imap.example.com", 50, section, y)
    y = y + 3

    -- IMAP 端口
    controls.imap_port = Helpers.createSettingRow("端口:", tostring(settings.imap_port or 993), 50, section, y)
    y = y + 3

    -- IMAP SSL
    controls.imap_ssl = Helpers.createCheckbox("🔒 使用 SSL", settings.imap_ssl ~= false, 1, y, section)
    y = y + 3

    -- SMTP 设置标题
    Helpers.createSectionTitle("SMTP 服务器", 20, section, y)
    y = y + 2

    -- SMTP 主机
    controls.smtp_host = Helpers.createSettingRow("主机:", settings.smtp_host or "smtp.example.com", 50, section, y)
    y = y + 3

    -- SMTP 端口
    controls.smtp_port = Helpers.createSettingRow("端口:", tostring(settings.smtp_port or 465), 50, section, y)
    y = y + 3

    -- SMTP SSL
    controls.smtp_ssl = Helpers.createCheckbox("🔒 使用 SSL", settings.smtp_ssl ~= false, 1, y, section)
    y = y + 3

    -- 测试连接按钮
    controls.test_btn = Helpers.createButton("🔗 测试连接", 12, 2, 12, y, section)

    section:set_pos(2, 1)

    return section, controls
end
return _M
