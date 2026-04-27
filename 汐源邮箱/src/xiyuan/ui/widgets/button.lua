--[[
    GUI Button Widget
    GUI 按钮控件

    Supports normal buttons, icon buttons, toggle buttons
    支持普通按钮、图标按钮、切换按钮
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
--[[
    按钮类型
]]
_M.ButtonType = {
    NORMAL = "normal",
    TOGGLE = "toggle",
    RADIO = "radio",
    CHECKBOX = "checkbox",
}
--[[
    创建按钮
    @param options table 配置选项
    @return Button
]]
function _M.new(options)
    options = options or {}

    local button = Base.new()
    setmetatable(button, { __index = _M.Button })

    -- 按钮属性
    button.type = "Button"
    button.text = options.text or "按钮"
    button.button_type = options.button_type or _M.ButtonType.NORMAL

    -- 尺寸
    button.width = options.width or 10
    button.height = options.height or 3

    -- 颜色配置（可被主题覆盖）
    button.colors = {
        normal = {
            bg = options.bg_color or Style.color(60, 60, 60),
            fg = options.fg_color or Style.color(255, 255, 255),
            border = Style.color(80, 80, 80),
        },
        hover = {
            bg = Style.color(70, 70, 70),
            fg = Style.color(255, 255, 255),
            border = Style.color(100, 100, 100),
        },
        pressed = {
            bg = Style.color(40, 40, 40),
            fg = Style.color(200, 200, 200),
            border = Style.color(60, 60, 60),
        },
        disabled = {
            bg = Style.color(50, 50, 50),
            fg = Style.color(100, 100, 100),
            border = Style.color(60, 60, 60),
        },
    }

    -- 状态
    button.flags = {
        visible = true,
        enabled = true,
        focused = false,
        hover = false,
        pressed = false,
        checked = false,  -- 用于切换按钮
    }

    -- 文字对齐
    button.text_align = options.text_align or "center"

    -- 图标
    button.icon = options.icon
    button.icon_position = options.icon_position or "left"  -- left, right

    -- 圆角
    button.border_radius = options.border_radius or 0

    -- 启用事件
    Event.enable_events(button)

    -- 绑定事件
    Event.on(button, Event.EventType.CLICK, function(event)
        if button.on_click then
            return button:on_click(event)
        end
    end)

    Event.on(button, Event.EventType.PRESS, function(_)
        button.flags.pressed = true
        button:mark_dirty()
    end)

    Event.on(button, Event.EventType.RELEASE, function(_)
        button.flags.pressed = false
        button:mark_dirty()
    end)

    return button
end
--[[
    获取当前颜色
    @return table { bg, fg, border }
]]
function _M.Button:get_current_colors()
    if not self.flags.enabled then
        return self.colors.disabled
    end

    if self.flags.pressed then
        return self.colors.pressed
    end

    if self.flags.hover then
        return self.colors.hover
    end

    return self.colors.normal
end
--[[
    设置文本
    @param text string 文本
]]
function _M.Button:set_text(text)
    self.text = text
    self:mark_dirty()
end
--[[
    获取文本
    @return string 文本
]]
function _M.Button:get_text()
    return self.text
end
--[[
    设置选中状态
    @param checked boolean 是否选中
]]
function _M.Button:set_checked(checked)
    self.flags.checked = checked
    self:mark_dirty()
end
--[[
    获取选中状态
    @return boolean 是否选中
]]
function _M.Button:is_checked()
    return self.flags.checked
end
--[[
    切换选中状态
]]
function _M.Button:toggle()
    self.flags.checked = not self.flags.checked
    self:mark_dirty()
end
--[[
    渲染按钮
    @param renderer Renderer 渲染器
]]
function _M.Button:render(renderer)
    if not self.flags.visible then return end

    local colors = self:get_current_colors()

    -- 绘制背景
    renderer:fill_rect(self.x, self.y, self.width, self.height, colors.bg)

    -- 绘制边框
    renderer:draw_border(self, { border_color = colors.border, border_width = 1 })

    -- 绘制焦点指示
    if self.flags.focused then
        local focus_border = Style.color(0, 150, 255)
        renderer:draw_border(self, { border_color = focus_border, border_width = 1 })
    end

    -- 构建显示文本
    local display_text = self.text

    if self.button_type == _M.ButtonType.CHECKBOX then
        local check_char = self.flags.checked and "☑" or "☐"
        display_text = check_char .. " " .. self.text
    elseif self.button_type == _M.ButtonType.RADIO then
        local radio_char = self.flags.checked and "◉" or "○"
        display_text = radio_char .. " " .. self.text
    end

    -- 绘制文本
    local text_x = self.x + 2
    local text_y = self.y + ((self.height - 1) // 2)
    local text_width = self.width - 4

    renderer:draw_text(display_text, text_x, text_y, {
        max_width = text_width,
        align = self.text_align,
        color = colors.fg,
    })
end
--[[
    命中测试
    @param x number X坐标
    @param y number Y坐标
    @return boolean 是否命中
]]
function _M.Button:hit_test(x, y)
    return x >= 0 and x < self.width and y >= 0 and y < self.height
end
--[[
    鼠标进入事件
    @param event table 事件
]]
function _M.Button:on_enter(_)
    self.flags.hover = true
    self:mark_dirty()
end
--[[
    鼠标离开事件
    @param event table 事件
]]
function _M.Button:on_leave(_)
    self.flags.hover = false
    self.flags.pressed = false
    self:mark_dirty()
end
--[[
    鼠标按下事件
    @param event table 事件
]]
function _M.Button:on_press(_)
    if not self.flags.enabled then return end
    self.flags.pressed = true

    -- 切换按钮在按下时切换状态
    if self.button_type == _M.ButtonType.TOGGLE or
       self.button_type == _M.ButtonType.CHECKBOX or
       self.button_type == _M.ButtonType.RADIO then
        self:toggle()

        -- 触发状态变化事件
        local change_event = Event.new_event(Event.EventType.CHANGE, self)
        change_event.checked = self.flags.checked
        Event.emit(self, change_event, true)
    end

    self:mark_dirty()
end
--[[
    鼠标释放事件
    @param event table 事件
]]
function _M.Button:on_release(_)
    if not self.flags.enabled then return end

    local was_pressed = self.flags.pressed
    self.flags.pressed = false

    -- 普通按钮在释放时触发点击
    if was_pressed and self.button_type == _M.ButtonType.NORMAL then
        local click_event = Event.new_event(Event.EventType.CLICK, self)
        Event.emit(self, click_event, true)
    end

    self:mark_dirty()
end
return _M
