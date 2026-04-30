--[[
  xiyuan_widget/checkbox.lua - 复选框组件

  提供复选框 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local CheckBox = setmetatable({}, { __index = Widget })
CheckBox.__index = CheckBox

-- 创建 CheckBox 实例
function CheckBox.new(options)
    local self = setmetatable(Widget.new(options), CheckBox)

    options = options or {}

    -- 文本
    self.text = options.text or ""
    self.label_position = options.label_position or "right"  -- left, right

    -- 状态
    self.checked = options.checked or false
    self.indeterminate = options.indeterminate or false

    -- 三态
    self.tristate = options.tristate or false

    -- 快捷键
    self.shortcut = options.shortcut or nil

    -- 颜色
    self.colors = {
        unchecked = options.unchecked_color or "#a0a0a0",
        checked = options.checked_color or "#194d7e",
        indeterminate = options.indeterminate_color or "#2e8b8b",
        hover = options.hover_color or "#e0e0e0",
        text = options.text_color or "#000000",
        disabled = options.disabled_color or "#c0c0c0",
    }

    -- 大小
    self.box_size = options.box_size or 18
    self.spacing = options.spacing or 8

    -- 事件回调
    self.on_change_callback = options.on_change or nil

    -- 可聚焦
    self.focusable = true

    -- 注册事件
    if self.on_change_callback then
        self:on("change", self.on_change_callback)
    end

    return self
end

-- 设置选中状态
function CheckBox:set_checked(checked)
    self.checked = checked
    self.indeterminate = false
    self:invalidate()
    self:emit("change", self.checked)
    if self.on_change_callback then
        self.on_change_callback(self, self.checked)
    end
end

-- 获取选中状态
function CheckBox:is_checked()
    return self.checked
end

-- 切换状态
function CheckBox:toggle()
    if not self:is_enabled() then
        return
    end

    if self.tristate and self.checked then
        self.indeterminate = true
        self.checked = false
    elseif self.tristate and self.indeterminate then
        self.indeterminate = false
        self.checked = false
    else
        self.checked = not self.checked
    end

    self:invalidate()
    self:emit("change", self.checked)
    if self.on_change_callback then
        self.on_change_callback(self, self.checked)
    end
end

-- 点击
function CheckBox:on_single_click(x, y, button)
    if button == 1 then
        self:toggle()
        return true
    end
    return false
end

-- 键盘
function CheckBox:on_key_down(key, modifiers)
    if key == "space" or key == "enter" then
        self:toggle()
        return true
    end

    return Widget.on_key_down(self, key, modifiers)
end

-- 获取首选尺寸
function CheckBox:get_preferred_size()
    local text_width = #self.text * 10
    local width = self.box_size + self.spacing + text_width
    local height = math.max(self.box_size, 20)

    return {
        width = width + 8,
        height = height + 4,
    }
end

-- 渲染自身
function CheckBox:_render_self(context)
    -- 计算复选框位置
    local box_x, box_y

    if self.label_position == "left" then
        local text_width = #self.text * 10
        box_x = self.width - self.box_size - 4
        box_y = math.floor((self.height - self.box_size) / 2)
    else
        box_x = 4
        box_y = math.floor((self.height - self.box_size) / 2)
    end

    -- 绘制复选框背景
    local bg_color = self:is_hovered() and self.colors.hover or "transparent"
    context:fill_rect(box_x - 2, box_y - 2, self.box_size + 4, self.box_size + 4, bg_color)

    -- 绘制复选框边框
    local border_color = self:is_enabled() and self.colors.unchecked or self.colors.disabled
    context:draw_rect(box_x, box_y, self.box_size, self.box_size, border_color)

    -- 绘制勾选标记
    if self.checked then
        context:draw_check(box_x + 2, box_y + 2, self.box_size - 4, self.colors.checked)
    elseif self.indeterminate then
        context:draw_box(box_x + 2, box_y + 2, self.box_size - 4, self.box_size - 4, self.colors.indeterminate)
    end

    -- 绘制文本
    local text_x = self.label_position == "left" and 4 or box_x + self.box_size + self.spacing
    local text_y = math.floor((self.height - 16) / 2)
    local text_color = self:is_enabled() and self.colors.text or self.colors.disabled

    if self.label_position == "left" then
        text_x = 4
    end

    context:draw_text(text_x, text_y, self.text, text_color)

    -- 聚焦指示
    if self:is_focused() then
        context:draw_focus_rect(1, 1, self.width - 2, self.height - 2)
    end
end

-- 获取组件类型
function CheckBox:get_type()
    return "checkbox"
end

return CheckBox
