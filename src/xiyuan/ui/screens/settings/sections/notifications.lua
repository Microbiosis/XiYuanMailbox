--[[
    Notification Settings Section
    通知设置页面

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
    创建通知设置面板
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

    -- 标题
    Helpers.createSectionTitle("通知设置", 15, section, y)
    y = y + 2

    -- 启用通知
    controls.enable_notifications = Helpers.createCheckbox(
        "🔔 启用通知",
        settings.enabled ~= false,
        1, y, section
    )
    y = y + 3

    -- 声音提示
    controls.enable_sound = Helpers.createCheckbox(
        "🔊 声音提示",
        settings.sound ~= false,
        1, y, section
    )
    y = y + 3

    -- 桌面通知
    controls.desktop_notification = Helpers.createCheckbox(
        "🖥️ 桌面通知",
        settings.desktop_notification ~= false,
        1, y, section
    )

    section:set_pos(2, 1)

    return section, controls
end
return _M
