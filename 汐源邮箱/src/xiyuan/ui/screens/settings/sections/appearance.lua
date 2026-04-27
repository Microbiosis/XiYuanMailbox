--[[
    Appearance Settings Section
    外观设置页面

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
    创建外观设置面板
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
    Helpers.createSectionTitle("外观设置", 15, section, y)
    y = y + 2

    -- 主题选择
    Helpers.createInfoLine("主题:", 10, false, 1, y, section)
    y = y + 1

    local themes = {
        { id = "default", name = "默认" },
        { id = "dark", name = "暗色" },
    }
    controls.theme_buttons = Helpers.createRadioGroup(themes, settings.theme or "dark", 12, y, section)
    y = y + 3

    -- 字体大小
    controls.font_size = Helpers.createSettingRow("字体大小:", tostring(settings.font_size or 14), 50, section, y)

    section:set_pos(2, 1)

    return section, controls
end
return _M
