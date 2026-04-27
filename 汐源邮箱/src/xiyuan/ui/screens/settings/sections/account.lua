--[[
    Account Settings Section
    账户设置页面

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
    创建账户设置面板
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
    Helpers.createSectionTitle("账户设置", 20, section, y)
    y = y + 2

    -- 邮箱地址
    controls.email = Helpers.createSettingRow("邮箱地址:", settings.email or "", 50, section, y)
    y = y + 3

    -- 显示名称
    controls.display_name = Helpers.createSettingRow("显示名称:", settings.display_name or "", 50, section, y)
    y = y + 3

    -- 签名标签
    local Label = require("xiyuan.ui.widgets.label")
    local sig_label = Label.new({
        text = "签名:",
        width = 10,
        height = 1,
    })
    sig_label:set_pos(1, y)
    section:add_child(sig_label)
    y = y + 1

    -- 签名输入框
    controls.signature = Helpers.createTextArea(settings.signature or "", 40, 3, section, y)
    y = y + 4

    -- 保存按钮
    controls.save_btn = Helpers.createButton("💾 保存", 10, 2, 12, y, section)

    section:set_pos(2, 1)

    return section, controls
end
return _M
