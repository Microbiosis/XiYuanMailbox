--[[
  xiyuan_widget/button.lua - 按钮组件

  提供可点击的按钮 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local Button = setmetatable({}, { __index = Widget })
Button.__index = Button

-- Button 类型
Button.TYPE = {
    NORMAL = "normal",
    TOGGLE = "toggle",
    RADIO = "radio",
    CHECK = "check",
    TOOL = "tool",
    SPLIT = "split",
    DROPDOWN = "dropdown",
}

-- 创建 Button 实例
function Button.new(options)
    local self = setmetatable(Widget.new(options), Button)

    options = options or {}

    -- 文本
    self.text = options.text or ""
    self.text_align = options.text_align or Widget.ALIGN.CENTER

    -- 图标
    self.icon = options.icon or nil
    self.icon_position = options.icon_position or "left" -- left, right, top, bottom

    -- 类型
    self.button_type = options.button_type or Button.TYPE.NORMAL

    -- 切换状态
    self.toggle_group = options.toggle_group or nil
    self.is_toggled = false

    -- 快捷键
    self.shortcut = options.shortcut or nil

    -- 样式
    self.colors = {
        normal_bg = options.normal_bg or "#e0e0e0",
        normal_fg = options.normal_fg or "#000000",
        normal_border = options.normal_border or "#a0a0a0",
        hover_bg = options.hover_bg or "#d0d0d0",
        hover_fg = options.hover_fg or "#000000",
        hover_border = options.hover_border or "#808080",
        pressed_bg = options.pressed_bg or "#b0b0b0",
        pressed_fg = options.pressed_fg or "#000000",
        pressed_border = options.pressed_border or "#606060",
        disabled_bg = options.disabled_bg or "#f0f0f0",
        disabled_fg = options.disabled_fg or "#a0a0a0",
        disabled_border = options.disabled_border or "#c0c0c0",
        toggled_bg = options.toggled_bg or "#194d7e",
        toggled_fg = options.toggled_fg or "#ffffff",
    }

    -- 圆角
    self.corner_radius = options.corner_radius or 4

    -- 事件回调
    self.on_click_callback = options.on_click or nil
    self.on_toggle_callback = options.on_toggle or nil

    -- 可聚焦
    self.focusable = true

    -- 注册点击事件
    if self.on_click_callback then
        self:on("click", self.on_click_callback)
    end

    return self
end

-- 设置文本
function Button:set_text(text)
    self.text = text
    self:invalidate()
end

-- 获取文本
function Button:get_text()
    return self.text
end

-- 设置图标
function Button:set_icon(icon)
    self.icon = icon
    self:invalidate()
end

-- 设置切换状态
function Button:set_toggled(toggled)
    self.is_toggled = toggled
    self:invalidate()
    self:emit("toggle", toggled)
    if self.on_toggle_callback then
        self.on_toggle_callback(self, toggled)
    end
end

-- 获取切换状态
function Button:is_toggled()
    return self.is_toggled
end

-- 点击
function Button:on_single_click(x, y, button)
    if not self:is_enabled() then
        return false
    end

    if button == 1 then  -- 左键
        if self.button_type == Button.TYPE.TOGGLE then
            self:set_toggled(not self.is_toggled)
        elseif self.button_type == Button.TYPE.RADIO and self.toggle_group then
            -- 同组内其他按钮取消选中
            self:set_toggled(true)
        elseif self.button_type == Button.TYPE.NORMAL then
            self.state = Widget.STATE.PRESSED
        end

        self:emit("click", button, self)
        return true
    end

    return false
end

-- 鼠标按下
function Button:on_mouse_down(x, y, button)
    if not self:is_enabled() then
        return false
    end

    if button == 1 then
        self.state = Widget.STATE.PRESSED
        self:invalidate()
        return true
    end

    return false
end

-- 鼠标释放
function Button:on_mouse_up(x, y, button)
    if self.state == Widget.STATE.PRESSED then
        self.state = Widget.STATE.NORMAL
        self:invalidate()

        -- 在按钮范围内释放才算点击
        if self:contains_point(x, y) then
            return self:on_click(x, y, button)
        end
    end

    return false
end

-- 鼠标进入
function Button:on_mouse_enter()
    if self:is_enabled() and self.state ~= Widget.STATE.PRESSED then
        self.state = Widget.STATE.HOVERED
        self:invalidate()
    end
    return true
end

-- 鼠标离开
function Button:on_mouse_leave()
    if self.state == Widget.STATE.HOVERED or self.state == Widget.STATE.PRESSED then
        self.state = Widget.STATE.NORMAL
        self:invalidate()
    end
    return true
end

-- 键盘快捷键
function Button:on_key_down(key, modifiers)
    if self.shortcut then
        if key == self.shortcut.key and modifiers == self.shortcut.modifiers then
            self:on_single_click(0, 0, 1)
            return true
        end
    end

    if key == "enter" or key == "space" then
        if self:is_enabled() then
            self:on_single_click(0, 0, 1)
            return true
        end
    end

    return Widget.on_key_down(self, key, modifiers)
end

-- 获取首选尺寸
function Button:get_preferred_size()
    local font_height = 16  -- 假设字体高度
    local text_width = #self.text * 10  -- 估算文本宽度
    local padding = 16

    local width = text_width + padding * 2
    if self.icon then
        width = width + 20
    end

    local height = font_height + padding

    return {
        width = math.max(width, 60),
        height = math.max(height, 30),
    }
end

-- 渲染自身
function Button:_render_self(context)
    -- 获取颜色
    local bg_color, fg_color, border_color

    if self.state == Widget.STATE.DISABLED then
        bg_color = self.colors.disabled_bg
        fg_color = self.colors.disabled_fg
        border_color = self.colors.disabled_border
    elseif self.state == Widget.STATE.PRESSED then
        bg_color = self.colors.pressed_bg
        fg_color = self.colors.pressed_fg
        border_color = self.colors.pressed_border
    elseif self.state == Widget.STATE.HOVERED then
        bg_color = self.colors.hover_bg
        fg_color = self.colors.hover_fg
        border_color = self.colors.hover_border
    elseif self.is_toggled then
        bg_color = self.colors.toggled_bg
        fg_color = self.colors.toggled_fg
        border_color = self.colors.toggled_bg
    else
        bg_color = self.colors.normal_bg
        fg_color = self.colors.normal_fg
        border_color = self.colors.normal_border
    end

    -- 绘制背景
    context:fill_rect(0, 0, self.width, self.height, bg_color)

    -- 绘制圆角矩形边框
    context:draw_rounded_rect(0, 0, self.width, self.height, self.corner_radius, border_color)

    -- 绘制图标和文本
    local content_y = math.floor((self.height - 16) / 2)
    local content_x = 8

    if self.icon then
        local icon_size = 16
        context:draw_icon(self.icon, content_x, content_y, icon_size, icon_size, fg_color)

        if self.icon_position == "left" then
            content_x = content_x + icon_size + 4
        end
    end

    -- 绘制文本
    if self.text then
        local text_y = content_y
        local text_x = content_x

        if self.text_align == Widget.ALIGN.CENTER then
            text_x = math.floor((self.width - #self.text * 8) / 2)
        elseif self.text_align == Widget.ALIGN.END then
            text_x = self.width - #self.text * 8 - 8
        end

        context:draw_text(text_x, text_y, self.text, fg_color)
    end

    -- 聚焦指示
    if self.state == Widget.STATE.FOCUSED then
        context:draw_focus_rect(2, 2, self.width - 4, self.height - 4)
    end
end

-- 获取组件类型
function Button:get_type()
    return "button"
end

return Button
