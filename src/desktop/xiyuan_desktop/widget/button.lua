---
--- 汐源邮箱桌面组件 - 按钮
---

local xiyuan_desktop_button = {}
local _M = xiyuan_desktop_button

_M._VERSION = "2.0.0"

-- ============================================
-- 按钮状态
-- ============================================

_M.STATE = {
    NORMAL = "normal",
    HOVER = "hover",
    PRESSED = "pressed",
    DISABLED = "disabled",
}

-- ============================================
-- 按钮类型
-- ============================================

_M.TYPE = {
    NORMAL = "normal",
    TOGGLE = "toggle",
    RADIO = "radio",
    CHECK = "check",
}

-- ============================================
-- 按钮
-- ============================================

local Button = {}
Button.__index = Button

function _M.create(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, Button)

    -- 内容
    self.text = options.text or "Button"
    self.icon = options.icon or nil
    self.image = options.image or nil

    -- 类型
    self.type = options.type or _M.TYPE.NORMAL
    self.toggle = options.toggle or false

    -- 状态
    self.state = _M.STATE.NORMAL
    self.checked = options.checked or false
    self.enabled = options.enabled ~= false

    -- 快捷键
    self.shortcut = options.shortcut or nil
    self.shortcut_text = nil

    -- 对齐
    self.align = options.align or "center"  -- left, center, right
    self.valign = options.valign or "center"

    -- 圆角
    self.border_radius = options.border_radius or 4

    -- 尺寸
    self.padding = options.padding or {x = 8, y = 4}
    self.min_width = options.min_width or 80
    self.min_height = options.min_height or 28

    -- 样式
    self.colors = options.colors or {
        normal = {bg = 0x2E, fg = 0xFF, border = 0x5C},
        hover = {bg = 0x3E, fg = 0xFF, border = 0x6C},
        pressed = {bg = 0x1E, fg = 0xFF, border = 0x4C},
        disabled = {bg = 0x1A, fg = 0x80, border = 0x30},
        checked = {bg = 0x27, fg = 0xFF, border = 0x39},
    }

    -- 回调
    self.on_click = options.on_click
    self.on_toggle = options.on_toggle

    -- 父类属性
    self.focusable = true

    return self
end

function Button:measure()
    -- 计算文本尺寸
    local text_width = self:_measure_text(self.text)
    local text_height = self.font_size or 14

    -- 加上图标
    if self.icon then
        text_width = text_width + 20
    end

    -- 加上内边距
    local width = text_width + self.padding.x * 2 + 10
    local height = text_height + self.padding.y * 2 + 10

    return math.max(width, self.min_width),
           math.max(height, self.min_height)
end

function Button:_render_content()
    -- 获取当前状态颜色
    local colors = self.colors[self.state]
    if self.checked then
        colors = self.colors.checked or colors
    end

    if not self.enabled then
        colors = self.colors.disabled
    end

    -- 背景
    self:_draw_rect(self._x, self._y, self._width, self._height, colors.bg)

    -- 边框
    self:_draw_rect_border(self._x, self._y, self._width, self._height, 1, colors.border)

    -- 内容
    local content_x = self._x
    local content_y = self._y
    local content_width = self._width
    local content_height = self._height

    -- 计算文本位置
    local text_width = self:_measure_text(self.text)
    local text_height = self.font_size or 14

    local x = content_x + self.padding.x
    if self.align == "center" then
        x = content_x + (content_width - text_width) / 2
    elseif self.align == "right" then
        x = content_x + content_width - text_width - self.padding.x
    end

    local y = content_y + (content_height - text_height) / 2
    if self.valign == "top" then
        y = content_y + self.padding.y
    elseif self.valign == "bottom" then
        y = content_y + content_height - text_height - self.padding.y
    end

    -- 绘制图标
    if self.icon then
        self:_draw_text(self.icon, x, y, colors.fg)
        x = x + 20
    end

    -- 绘制文本
    self:_draw_text(self.text, x, y, colors.fg)

    -- 绘制快捷键
    if self.shortcut_text then
        local sx = content_x + content_width - self.padding.x - self:_measure_text(self.shortcut_text)
        self:_draw_text(self.shortcut_text, sx, y, colors.fg)
    end
end

function Button:_on_click(event)
    if not self.enabled then
        return false
    end

    -- 切换状态
    if self.type == _M.TYPE.TOGGLE or self.toggle then
        self.checked = not self.checked
        if self.on_toggle then
            self.on_toggle(self, self.checked)
        end
    end

    if self.on_click then
        return self.on_click(self, event)
    end

    return true
end

function Button:_on_mouse_press(event)
    if not self.enabled then
        return false
    end

    self.state = _M.STATE.PRESSED
    return true
end

function Button:_on_mouse_release(event)
    self.state = _M.STATE.HOVER
    return true
end

function Button:_on_hover(event)
    if self.enabled then
        self.state = _M.STATE.HOVER
    end
    return false
end

function Button:_on_leave(event)
    self.state = _M.STATE.NORMAL
    return false
end

function Button:_on_key_press(event)
    if event.key == "enter" or event.key == "space" then
        self.state = _M.STATE.PRESSED
        return true
    end
    return false
end

function Button:_on_key_release(event)
    if event.key == "enter" or event.key == "space" then
        if self.state == _M.STATE.PRESSED then
            self:_on_click(event)
        end
        self.state = _M.STATE.NORMAL
        return true
    end
    return false
end

-- ============================================
-- 方法
-- ============================================

function Button:set_text(text)
    self.text = text
    self:invalidate()
end

function Button:get_text()
    return self.text
end

function Button:set_icon(icon)
    self.icon = icon
    self:invalidate()
end

function Button:set_checked(checked)
    self.checked = checked
    self:invalidate()
end

function Button:is_checked()
    return self.checked
end

function Button:toggle()
    self:set_checked(not self.checked)
end

function Button:set_enabled(enabled)
    self.enabled = enabled
    self.state = enabled and _M.STATE.NORMAL or _M.STATE.DISABLED
    self:invalidate()
end

-- ============================================
-- 绘制工具
-- ============================================

function Button:_measure_text(text)
    -- 原生绑定
    return #text * 8  -- 估算
end

function Button:_draw_rect(x, y, w, h, color)
    -- 原生绑定
end

function Button:_draw_rect_border(x, y, w, h, bw, color)
    -- 原生绑定
end

function Button:_draw_text(text, x, y, color)
    -- 原生绑定
end

return _M
