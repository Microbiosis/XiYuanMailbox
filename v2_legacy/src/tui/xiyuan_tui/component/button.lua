--[[
  xiyuan_tui/component/button.lua - TUI 按钮组件

  提供终端界面按钮
]]

local Button = {}
Button.__index = Button

-- 继承自 Widget
setmetatable(Button, { __index = require("src.tui.xiyuan_tui.widget") })

-- 按钮状态
local BUTTON_STATE = {
    NORMAL = "normal",
    HOVER = "hover",
    PRESSED = "pressed",
    DISABLED = "disabled",
}

-- 创建按钮
function Button.new(config)
    local Widget = require("src.tui.xiyuan_tui.widget")
    local self = Widget.new({
        id = config.id,
        x = config.x,
        y = config.y,
        width = config.width or 10,
        height = config.height or 1,
        padding = config.padding or 0,
        style = config.style,
    })

    setmetatable(self, Button)

    -- 按钮属性
    self.text = config.text or "Button"
    self.icon = config.icon
    self.state = BUTTON_STATE.NORMAL
    self.align = config.align or "center"
    self.valign = config.valign or "middle"

    -- 回调
    self.on_click = config.on_click
    self.on_hover = config.on_hover
    self.on_leave = config.on_leave

    -- 可用状态
    self.enabled = config.enabled ~= false
    self.clickable = true

    -- 快捷键
    self.shortcut = config.shortcut

    -- 样式
    self.normal_bg = config.normal_bg or "cyan"
    self.normal_fg = config.normal_fg or "black"
    self.hover_bg = config.hover_bg or "lcyan"
    self.hover_fg = config.hover_fg or "black"
    self.pressed_bg = config.pressed_bg or "cyan"
    self.pressed_fg = config.pressed_fg or "white"
    self.disabled_bg = config.disabled_bg or "black"
    self.disabled_fg = config.disabled_fg or "gray"

    return self
end

-- 设置文本
function Button:set_text(text)
    self.text = text
end

-- 获取文本
function Button:get_text()
    return self.text
end

-- 设置可用状态
function Button:set_enabled(enabled)
    self.enabled = enabled
    self.state = enabled and BUTTON_STATE.NORMAL or BUTTON_STATE.DISABLED
end

-- 是否可用
function Button:is_enabled()
    return self.enabled
end

-- 处理悬停
function Button:hover()
    if not self.enabled then
        return
    end

    self.state = BUTTON_STATE.HOVER
    if self.on_hover then
        self.on_hover(self)
    end
end

-- 处理离开
function Button:leave()
    if not self.enabled then
        return
    end

    self.state = BUTTON_STATE.NORMAL
    if self.on_leave then
        self.on_leave(self)
    end
end

-- 点击
function Button:click(button)
    if not self.enabled or not self.clickable then
        return false
    end

    self.state = BUTTON_STATE.PRESSED

    -- 延迟恢复状态
    local btn = self
    -- 在实际实现中会使用定时器
    btn.state = BUTTON_STATE.NORMAL

    if self.on_click then
        self.on_click(self)
    end

    return true
end

-- 渲染
function Button:render(screen)
    if not self.visible then
        return
    end

    screen = screen or require("src.tui.xiyuan_tui.screen").current

    -- 获取当前样式
    local bg, fg = self:_get_current_style()

    -- 渲染背景
    screen:fill(self.x, self.y, self.width, self.height, " ", fg, bg)

    -- 计算文本位置
    local display_text = self.text
    if self.icon then
        display_text = self.icon .. " " .. display_text
    end

    local text_x, text_y = self:_calculate_text_position(display_text)

    -- 渲染文本
    screen:write(text_x, text_y, display_text, fg, bg)

    -- 渲染快捷键下划线
    if self.shortcut then
        self:_render_shortcut_underline(screen, bg)
    end
end

-- 获取当前样式
function Button:_get_current_style()
    local state = self.state

    if not self.enabled then
        return self.disabled_bg, self.disabled_fg
    end

    if state == BUTTON_STATE.HOVER then
        return self.hover_bg, self.hover_fg
    elseif state == BUTTON_STATE.PRESSED then
        return self.pressed_bg, self.pressed_fg
    end

    return self.normal_bg, self.normal_fg
end

-- 计算文本位置
function Button:_calculate_text_position(text)
    local text_width = #text

    local x = self.x
    local y = self.y + self.y + self.padding

    -- 水平对齐
    if self.align == "center" then
        x = self.x + math.floor((self.width - text_width) / 2)
    elseif self.align == "right" then
        x = self.x + self.width - text_width - self.padding
    else
        x = self.x + self.padding
    end

    -- 垂直对齐
    if self.valign == "middle" then
        y = self.y + math.floor((self.height - 1) / 2)
    elseif self.valign == "bottom" then
        y = self.y + self.height - 1 - self.padding
    else
        y = self.y + self.padding
    end

    return x, y
end

-- 渲染快捷键下划线
function Button:_render_shortcut_underline(screen, bg)
    if not self.shortcut then
        return
    end

    -- 查找快捷键字符位置
    local shortcut_char = self.shortcut:sub(1, 1):upper()
    local text_start, _ = self:_calculate_text_position(self.text)
    local pos = self.text:upper():find(shortcut_char, 1, true)

    if pos then
        local underline_x = text_start + pos - 1
        local underline_y = self.y + math.floor((self.height - 1) / 2)
        screen:write(underline_x, underline_y, "_", bg, bg)
    end
end

-- 处理按键
function Button:handle_keypress(key)
    if not self.enabled then
        return false
    end

    if key == "enter" or key == "space" then
        return self:click()
    end

    return false
end

-- 处理点击
function Button:handle_click(x, y, button)
    if not self.enabled then
        return false
    end

    return self:click(button)
end

Button.STATE = BUTTON_STATE

return Button
