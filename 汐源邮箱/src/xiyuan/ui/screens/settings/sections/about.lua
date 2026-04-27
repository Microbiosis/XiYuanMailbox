--[[
    About Section
    关于页面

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
    创建关于面板
    @param parentPanel table 父面板
    @param version_info table 版本信息
    @return Panel, table 返回面板和控件引用
]]
function _M.create(parentPanel, version_info)
    -- 获取辅助函数
    getHelpers()

    local section = Helpers.createSectionPanel(parentPanel,
        parentPanel.width - 2, parentPanel.height - 2)

    local y = 1

    -- 标题
    Helpers.createSectionTitle("关于", 15, section, y)
    y = y + 2

    -- 应用名称
    Helpers.createInfoLine("汐源Lua邮箱", 30, false, 1, y, section)
    y = y + 2

    -- 版本
    local version_text = "版本: " .. (version_info.VERSION or "1.0.0")
    Helpers.createInfoLine(version_text, 20, true, 1, y, section)
    y = y + 2

    -- 描述
    Helpers.createInfoLine("一个轻量级的 Lua 邮件解决方案", 40, true, 1, y, section)
    y = y + 3

    -- 作者
    local author_text = "作者: " .. (version_info.AUTHOR_CN or "Microbiosis")
    Helpers.createInfoLine(author_text, 20, false, 1, y, section)

    section:set_pos(2, 1)

    return section, {}
end
return _M
