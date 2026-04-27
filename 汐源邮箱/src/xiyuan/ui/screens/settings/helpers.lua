--[[
    Settings UI Helpers
    设置界面通用UI辅助函数

    提供创建设置界面常用UI组件的辅助函数

    @version 1.1.0
]]
local _M = {}
-- 延迟加载控件
local Panel, Button, Input, Label
local function loadWidgets()
    if not Panel then
        Panel = require("xiyuan.ui.widgets.panel")
        Button = require("xiyuan.ui.widgets.button")
        Input = require("xiyuan.ui.widgets.input")
        Label = require("xiyuan.ui.widgets.label")
    end
    return Panel, Button, Input, Label
end
--============================================
-- 通用UI组件创建辅助函数
--============================================
--[[
    创建通用section面板
    @param parentPanel table 父面板
    @param width number 宽度
    @param height number 高度
    @return Panel
]]
function _M.createSectionPanel(_, width, height)
    loadWidgets()
    return Panel.new({
        width = width or 60,
        height = height or 25,
        show_border = false,
    })
end
--[[
    创建section标题
    @param text string 标题文本
    @param width number 宽度
    @param parentPanel table 父面板
    @param y number Y坐标
]]
function _M.createSectionTitle(text, width, parentPanel, y)
    loadWidgets()
    local title = Label.new({
        text = text,
        width = width or 15,
        height = 1,
    })
    if y then
        title:set_pos(1, y)
    end
    if parentPanel then
        parentPanel:add_child(title)
    end
    return title
end
--[[
    创建设置行（标签+输入框）
    @param label_text string 标签文本
    @param value string 值
    @param width number 整体宽度
    @param parentPanel table 父面板
    @param y number Y坐标
    @return Input 输入框
]]
function _M.createSettingRow(label_text, value, width, parentPanel, y)
    loadWidgets()
    local label = Label.new({
        text = label_text,
        width = 10,
        height = 1,
    })
    if y then
        label:set_pos(1, y)
    end
    if parentPanel then
        parentPanel:add_child(label)
    end

    local inputWidth = (width or 40) - 12
    local input = Input.new({
        value = value or "",
        width = inputWidth,
        height = 1,
    })
    if y then
        input:set_pos(12, y)
    end
    if parentPanel then
        parentPanel:add_child(input)
    end

    return input
end
--[[
    创建文本输入区域（多行）
    @param value string 值
    @param width number 宽度
    @param height number 高度
    @param parentPanel table 父面板
    @param y number Y坐标
    @return Input 输入框
]]
function _M.createTextArea(value, width, height, parentPanel, y)
    loadWidgets()
    local input = Input.new({
        value = value or "",
        width = width or 40,
        height = height or 3,
    })
    if y then
        input:set_pos(12, y)
    end
    if parentPanel then
        parentPanel:add_child(input)
    end
    return input
end
--[[
    创建单选按钮组
    @param options table 选项列表 { {id, name}, ... }
    @param selectedId string 当前选中ID
    @param startX number 起始X坐标
    @param startY number 起始Y坐标
    @param parentPanel table 父面板
    @return table 按钮映射表
]]
function _M.createRadioGroup(options, selectedId, startX, startY, parentPanel)
    loadWidgets()
    local buttons = {}

    for i, option in ipairs(options) do
        local btn = Button.new({
            text = option.name,
            width = 10,
            height = 2,
            button_type = "radio",
        })
        btn:set_pos(startX + (i - 1) * 12, startY)

        if selectedId == option.id then
            btn:set_checked(true)
        end

        buttons[option.id] = btn
        if parentPanel then
            parentPanel:add_child(btn)
        end
    end

    return buttons
end
--[[
    创建复选框按钮
    @param text string 文本
    @param checked boolean 是否选中
    @param startX number 起始X坐标
    @param startY number 起始Y坐标
    @param parentPanel table 父面板
    @return Button 按钮
]]
function _M.createCheckbox(text, checked, startX, startY, parentPanel)
    loadWidgets()
    local btn = Button.new({
        text = text,
        width = 20,
        height = 2,
        button_type = "checkbox",
    })
    btn:set_pos(startX, startY)

    if checked then
        btn:set_checked(true)
    end

    if parentPanel then
        parentPanel:add_child(btn)
    end

    return btn
end
--[[
    创建普通按钮
    @param text string 文本
    @param width number 宽度
    @param height number 高度
    @param startX number 起始X坐标
    @param startY number 起始Y坐标
    @param parentPanel table 父面板
    @return Button 按钮
]]
function _M.createButton(text, width, height, startX, startY, parentPanel)
    loadWidgets()
    local btn = Button.new({
        text = text,
        width = width or 10,
        height = height or 2,
    })
    btn:set_pos(startX, startY)

    if parentPanel then
        parentPanel:add_child(btn)
    end

    return btn
end
--[[
    创建下拉选择框
    @param options table 选项列表 { {id, name}, ... }
    @param selectedId string 当前选中ID
    @param width number 宽度
    @param startX number 起始X坐标
    @param startY number 起始Y坐标
    @param parentPanel table 父面板
    @return Input 选择框
]]
function _M.createSelect(options, selectedId, width, startX, startY, parentPanel)
    loadWidgets()
    local selectedName = ""
    for _, opt in ipairs(options) do
        if opt.id == selectedId then
            selectedName = opt.name
            break
        end
    end

    local input = Input.new({
        value = selectedName,
        width = width or 20,
        height = 1,
    })
    input:set_pos(startX, startY)

    if parentPanel then
        parentPanel:add_child(input)
    end

    return input
end
return _M
