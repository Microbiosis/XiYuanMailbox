---
--- 汐源邮箱桌面组件 - 组件基类
---

local xiyuan_desktop_widget = {}
local _M = xiyuan_desktop_widget

_M._VERSION = "2.0.0"

-- ============================================
-- 组件基类
-- ============================================

local Widget = {}
Widget.__index = Widget

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Widget)

    -- ID
    self.id = options.id or nil

    -- 名称
    self.name = options.name or ""

    -- 尺寸
    self.width = options.width or "fill"
    self.height = options.height or "auto"
    self.min_width = options.min_width or 0
    self.min_height = options.min_height or 0

    -- 实际尺寸（运行时）
    self._width = 0
    self._height = 0
    self._x = 0
    self._y = 0

    -- 布局选项
    self.layout_options = nil

    -- 可见性和启用
    self.visible = options.visible ~= false
    self.enabled = options.enabled ~= false
    self.sensitive = options.sensitive ~= false

    -- 焦点
    self.focusable = options.focusable or false
    self._focused = false

    -- 样式
    self.style = options.style or {}
    self.fg_color = options.fg_color or nil
    self.bg_color = options.bg_color or nil
    self.border_color = options.border_color or nil
    self.border_width = options.border_width or 0

    -- 字体
    self.font = options.font or nil
    self.font_size = options.font_size or 14

    -- 工具提示
    self.tooltip = options.tooltip or nil

    -- 回调
    self.on_click = options.on_click
    self.on_double_click = options.on_double_click
    self.on_hover = options.on_hover
    self.on_leave = options.on_leave
    self.on_focus = options.on_focus
    self.on_blur = options.on_blur
    self.on_key_press = options.on_key_press
    self.on_key_release = options.on_key_release
    self.on_mouse_press = options.on_mouse_press
    self.on_mouse_release = options.on_mouse_release
    self.on_change = options.on_change

    -- 状态
    self.state = "normal"  -- normal, hover, pressed, disabled, focused

    -- 父元素
    self.parent = nil

    -- 主题
    self.theme = nil

    return self
end

-- ============================================
-- 生命周期
-- ============================================

function Widget:show()
    self.visible = true
    self:invalidate()
    return self
end

function Widget:hide()
    self.visible = false
    self:invalidate()
    return self
end

function Widget:toggle()
    self.visible = not self.visible
    self:invalidate()
    return self
end

function Widget:enable()
    self.enabled = true
    self.sensitive = true
    return self
end

function Widget:disable()
    self.enabled = false
    self.sensitive = false
    return self
end

-- ============================================
-- 焦点
-- ============================================

function Widget:focus()
    if not self.focusable or not self.visible or not self.enabled then
        return false
    end

    if not self._focused then
        self._focused = true
        self.state = "focused"
        self:_on_focus()
    end

    return true
end

function Widget:blur()
    if self._focused then
        self._focused = false
        self.state = "normal"
        self:_on_blur()
    end
    return self
end

function Widget:focused()
    return self._focused
end

-- ============================================
-- 布局
-- ============================================

function Widget:invalidate()
    if self.parent then
        self.parent:invalidate()
    end
end

function Widget:measure()
    -- 子类重写
    return self._width, self._height
end

function Widget:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height
end

-- ============================================
-- 渲染
-- ============================================

function Widget:render()
    if not self.visible then
        return
    end

    -- 渲染背景
    self:_render_background()

    -- 渲染内容
    self:_render_content()
end

function Widget:_render_background()
    -- 背景
    if self.bg_color then
        self:_draw_rect(self._x, self._y, self._width, self._height, self.bg_color)
    end

    -- 边框
    if self.border_width > 0 then
        local color = self.border_color or 0x59
        self:_draw_rect_border(self._x, self._y, self._width, self._height, self.border_width, color)
    end
end

function Widget:_render_content()
    -- 子类重写
end

-- ============================================
-- 事件处理
-- ============================================

function Widget:handle_event(event)
    if not self.visible or not self.enabled then
        return false
    end

    local handled = false

    -- 鼠标事件
    if event.type == "mouse_enter" then
        if self:contains(event.x, event.y) then
            self.state = "hover"
            handled = self:_on_hover(event)
        end
    elseif event.type == "mouse_leave" then
        self.state = "normal"
        handled = self:_on_leave(event)
    elseif event.type == "mouse_move" then
        handled = self:_on_hover(event)
    elseif event.type == "mouse_press" then
        if self:contains(event.x, event.y) then
            self.state = "pressed"
            handled = self:_on_mouse_press(event)
        end
    elseif event.type == "mouse_release" then
        if self.state == "pressed" then
            self.state = self:_focused and "focused" or "normal"
            if self:contains(event.x, event.y) then
                handled = self:_on_click(event)
            end
            handled = self:_on_mouse_release(event) or handled
        end
    elseif event.type == "double_click" then
        if self:contains(event.x, event.y) then
            handled = self:_on_double_click(event)
        end
    elseif event.type == "key_press" then
        handled = self:_on_key_press(event)
    elseif event.type == "key_release" then
        handled = self:_on_key_release(event)
    end

    return handled
end

function Widget:contains(x, y)
    return x >= self._x and x < self._x + self._width
        and y >= self._y and y < self._y + self._height
end

-- ============================================
-- 事件回调
-- ============================================

function Widget:_on_click(event)
    if self.on_click then
        return self.on_click(self, event)
    end
    return false
end

function Widget:_on_double_click(event)
    if self.on_double_click then
        return self.on_double_click(self, event)
    end
    return false
end

function Widget:_on_hover(event)
    if self.on_hover then
        return self.on_hover(self, event)
    end
    return false
end

function Widget:_on_leave(event)
    if self.on_leave then
        return self.on_leave(self, event)
    end
    return false
end

function Widget:_on_focus()
    if self.on_focus then
        self.on_focus(self)
    end
end

function Widget:_on_blur()
    if self.on_blur then
        self.on_blur(self)
    end
end

function Widget:_on_mouse_press(event)
    if self.on_mouse_press then
        return self.on_mouse_press(self, event)
    end
    return false
end

function Widget:_on_mouse_release(event)
    if self.on_mouse_release then
        return self.on_mouse_release(self, event)
    end
    return false
end

function Widget:_on_key_press(event)
    if self.on_key_press then
        return self.on_key_press(self, event)
    end
    return false
end

function Widget:_on_key_release(event)
    if self.on_key_release then
        return self.on_key_release(self, event)
    end
    return false
end

-- ============================================
-- 绘制工具
-- ============================================

function Widget:_draw_rect(x, y, width, height, color)
    -- 原生绑定
end

function Widget:_draw_rect_border(x, y, width, height, border_width, color)
    -- 原生绑定
end

function Widget:_draw_text(text, x, y, color, align)
    -- 原生绑定
end

function Widget:_draw_image(image, x, y)
    -- 原生绑定
end

-- ============================================
-- 尺寸和位置
-- ============================================

function Widget:get_size()
    return self._width, self._height
end

function Widget:get_position()
    return self._x, self._y
end

function Widget:get_bounds()
    return {
        x = self._x,
        y = self._y,
        width = self._width,
        height = self._height,
    }
end

function Widget:set_size(width, height)
    self.width = width
    self.height = height
    self:invalidate()
end

function Widget:set_theme(theme)
    self.theme = theme
end

return _M
