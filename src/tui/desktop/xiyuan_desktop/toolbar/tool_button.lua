--[[
  xiyuan_desktop/toolbar/tool_button.lua - 工具按钮组件

  提供单个工具栏按钮的完整实现
]]

local ToolButton = {}
ToolButton.__index = ToolButton

-- 按钮状态
local BUTTON_STATE = {
    NORMAL = "normal",
    HOVERED = "hovered",
    PRESSED = "pressed",
    DISABLED = "disabled",
}

-- 创建工具按钮
function ToolButton.new(config)
    local self = setmetatable({}, ToolButton)

    self.id = config.id or ""
    self.icon = config.icon or "●"
    self.label = config.label or ""
    self.tooltip = config.tooltip or ""
    self.width = config.width
    self.height = config.height or 1
    self.state = BUTTON_STATE.NORMAL

    -- 状态
    self.enabled = config.enabled ~= false
    self.checked = config.checked or false
    self.hovered = false
    self.pressed = false
    self.visible = config.visible ~= false

    -- 图标样式
    self.icon_style = config.icon_style or {
        normal = "│",
        hovered = "█",
        pressed = "▓",
        disabled = "○",
    }

    -- 回调
    self.action = config.action
    self.on_state_change = config.on_state_change

    return self
end

-- 渲染按钮
function ToolButton:render(screen, x, y, width)
    if not self.visible then
        return
    end

    width = width or self.width or (#self.icon + #self.label + 4)

    -- 背景
    local bg = self:_get_background_char()
    screen:fill(x, y, width, self.height, bg)

    -- 图标
    local icon = self:_get_icon()
    local content_x = x + 1
    screen:set(content_x, y + 1, icon)

    -- 标签
    if #self.label > 0 then
        screen:set(content_x + #icon + 1, y + 1, self.label)
    end

    -- 选中标记
    if self.checked then
        screen:set(x, y + 1, "◉")
    end

    -- 禁用效果
    if not self.enabled then
        screen:set(content_x, y + 1, "○")
    end
end

-- 获取背景字符
function ToolButton:_get_background_char()
    if not self.enabled then
        return "░"
    elseif self.pressed then
        return "█"
    elseif self.hovered then
        return "▓"
    else
        return " "
    end
end

-- 获取图标
function ToolButton:_get_icon()
    if not self.enabled then
        return self.icon_style.disabled
    elseif self.pressed then
        return self.icon_style.pressed
    elseif self.hovered then
        return self.icon_style.hovered
    else
        return self.icon_style.normal
    end
end

-- 处理按键
function ToolButton:handle_keypress(key)
    if not self.visible or not self.enabled then
        return false
    end

    if key == "Enter" or key == " " then
        self.pressed = true
        if self.action then
            self.action(self)
        end
        self.pressed = false
        return true
    end

    return false
end

-- 鼠标交互
function ToolButton:handle_click(x, y, width)
    if not self.visible or not self.enabled then
        return false
    end

    self.pressed = true

    if self.action then
        self.action(self)
    end

    self.pressed = false
    return true
end

function ToolButton:handle_mouse_enter()
    if self.visible and self.enabled then
        self.hovered = true
        return true
    end
    return false
end

function ToolButton:handle_mouse_leave()
    if self.hovered then
        self.hovered = false
        return true
    end
    return false
end

-- 状态管理
function ToolButton:set_enabled(enabled)
    local changed = self.enabled ~= enabled
    self.enabled = enabled
    if not enabled then
        self.state = BUTTON_STATE.DISABLED
    elseif self.hovered then
        self.state = BUTTON_STATE.HOVERED
    else
        self.state = BUTTON_STATE.NORMAL
    end

    if changed and self.on_state_change then
        self.on_state_change(self)
    end
end

function ToolButton:set_checked(checked)
    local changed = self.checked ~= checked
    self.checked = checked

    if changed and self.on_state_change then
        self.on_state_change(self)
    end
end

function ToolButton:toggle_checked()
    self:set_checked(not self.checked)
end

function ToolButton:set_visible(visible)
    self.visible = visible
end

-- 获取提示文本
function ToolButton:get_tooltip()
    return self.tooltip
end

-- 获取状态
function ToolButton:get_state()
    return {
        state = self.state,
        enabled = self.enabled,
        checked = self.checked,
        hovered = self.hovered,
        pressed = self.pressed,
    }
end

return ToolButton
