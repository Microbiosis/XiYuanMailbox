---
--- 汐源邮箱桌面组件 - 滑块和进度条
---

local xiyuan_desktop_slider = {}
local _M = xiyuan_desktop_slider

_M._VERSION = "2.0.0"

-- ============================================
-- 滑块方向
-- ============================================

_M.DIRECTION = {
    HORIZONTAL = "horizontal",
    VERTICAL = "vertical",
}

-- ============================================
-- 滑块
-- ============================================

local Slider = {}
Slider.__index = Slider

function _M.create_slider(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, Slider)

    -- 方向
    self.direction = options.direction or _M.DIRECTION.HORIZONTAL

    -- 范围
    self.min = options.min or 0
    self.max = options.max or 100
    self.value = options.value or 50
    self.step = options.step or 1

    -- 轨道
    self.track_thickness = options.track_thickness or 4
    self.track_padding = options.track_padding or 6

    -- 滑块
    self.thumb_size = options.thumb_size or 16
    self.thumb_shape = options.thumb_shape or "circle"  -- circle, square, rounded

    -- 样式
    self.colors = {
        track_bg = 0x3D3D3D,
        track_fill = 0x194D7E,
        thumb_bg = 0xFFFFFF,
        thumb_border = 0xCCCCCC,
        thumb_hover_bg = 0xF0F0F0,
        thumb_pressed_bg = 0xE0E0E0,
        disabled_fill = 0x666666,
        disabled_thumb = 0x999999,
    }

    -- 回调
    self.on_change = options.on_change
    self.on_value_changed = options.on_value_changed

    -- 父类属性
    self.focusable = true
    self.enabled = options.enabled ~= false

    -- 拖拽状态
    self._dragging = false

    return self
end

function Slider:measure()
    if self.direction == _M.DIRECTION.HORIZONTAL then
        return 200, self.track_thickness + self.thumb_size + self.track_padding * 2
    else
        return self.track_thickness + self.thumb_size + self.track_padding * 2, 200
    end
end

function Slider:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height

    self:_calculate_thumb()
end

function Slider:_calculate_thumb()
    local range = self.max - self.min
    local ratio = range > 0 and (self.value - self.min) / range or 0

    if self.direction == _M.DIRECTION.HORIZONTAL then
        local track_start = self._x + self.track_padding + self.thumb_size / 2
        local track_end = self._x + self._width - self.track_padding - self.thumb_size / 2
        local track_length = track_end - track_start

        self._thumb_x = track_start + track_length * ratio
        self._thumb_y = self._y + self._height / 2

        self._track_start = self._x + self.track_padding
        self._track_end = self._x + self._width - self.track_padding
        self._track_y = self._y + (self._height - self.track_thickness) / 2
    else
        local track_start = self._y + self.track_padding + self.thumb_size / 2
        local track_end = self._y + self._height - self.track_padding - self.thumb_size / 2
        local track_length = track_end - track_start

        self._thumb_x = self._x + self._width / 2
        self._thumb_y = track_start + track_length * (1 - ratio)

        self._track_start = self._y + self.track_padding
        self._track_end = self._y + self._height - self.track_padding
        self._track_x = self._x + (self._width - self.track_thickness) / 2
    end
end

function Slider:_render_content()
    -- 轨道背景
    if self.direction == _M.DIRECTION.HORIZONTAL then
        self:_draw_rect(self._track_start, self._track_y, self._track_end - self._track_start, self.track_thickness, self.colors.track_bg)
    else
        self:_draw_rect(self._track_x, self._track_start, self.track_thickness, self._track_end - self._track_start, self.colors.track_bg)
    end

    -- 轨道填充
    local fill_color = self.enabled and self.colors.track_fill or self.colors.disabled_fill
    if self.direction == _M.DIRECTION.HORIZONTAL then
        self:_draw_rect(self._track_start, self._track_y, self._thumb_x - self._track_start, self.track_thickness, fill_color)
    else
        self:_draw_rect(self._track_x, self._thumb_y, self.track_thickness, self._track_end - self._thumb_y, fill_color)
    end

    -- 滑块
    local thumb_bg = self.colors.thumb_bg
    if not self.enabled then
        thumb_bg = self.colors.disabled_thumb
    elseif self._dragging then
        thumb_bg = self.colors.thumb_pressed_bg
    elseif self._hovered then
        thumb_bg = self.colors.thumb_hover_bg
    end

    if self.thumb_shape == "circle" then
        self:_draw_circle(self._thumb_x, self._thumb_y, self.thumb_size / 2, thumb_bg)
        self:_draw_circle_border(self._thumb_x, self._thumb_y, self.thumb_size / 2, 1, self.colors.thumb_border)
    elseif self.thumb_shape == "rounded" then
        local r = 3
        self:_draw_round_rect(self._thumb_x - self.thumb_size / 2, self._thumb_y - self.thumb_size / 2, self.thumb_size, self.thumb_size, r, thumb_bg)
    else
        self:_draw_rect(self._thumb_x - self.thumb_size / 2, self._thumb_y - self.thumb_size / 2, self.thumb_size, self.thumb_size, thumb_bg)
    end

    -- 焦点指示器
    if self._focused then
        local focus_size = self.thumb_size + 4
        self:_draw_circle_border(self._thumb_x, self._thumb_y, focus_size / 2, 1, self.colors.track_fill)
    end
end

-- ============================================
-- 输入处理
-- ============================================

function Slider:_on_mouse_press(event)
    if not self.enabled then return false end

    self._dragging = true
    self:_set_value_from_pos(event.x, event.y)
    return true
end

function Slider:_on_mouse_move(event)
    if self._dragging then
        self:_set_value_from_pos(event.x, event.y)
    end
end

function Slider:_on_mouse_release(event)
    if self._dragging then
        self._dragging = false
        return true
    end
    return false
end

function Slider:_on_key_press(event)
    if not self.enabled then return false end

    local old_value = self.value
    local changed = false

    if self.direction == _M.DIRECTION.HORIZONTAL then
        if event.key == "left" then
            self.value = math.max(self.min, self.value - self.step)
            changed = true
        elseif event.key == "right" then
            self.value = math.min(self.max, self.value + self.step)
            changed = true
        end
    else
        if event.key == "up" then
            self.value = math.min(self.max, self.value + self.step)
            changed = true
        elseif event.key == "down" then
            self.value = math.max(self.min, self.value - self.step)
            changed = true
        end
    end

    if event.key == "home" then
        self.value = self.min
        changed = true
    elseif event.key == "end" then
        self.value = self.max
        changed = true
    end

    if changed then
        self:_calculate_thumb()
        if old_value ~= self.value and self.on_change then
            self.on_change(self, self.value)
        end
        return true
    end

    return false
end

function Slider:_set_value_from_pos(x, y)
    local range = self.max - self.min
    local ratio

    if self.direction == _M.DIRECTION.HORIZONTAL then
        local track_start = self._track_start
        local track_end = self._track_end
        ratio = (x - track_start) / (track_end - track_start)
    else
        local track_start = self._track_start
        local track_end = self._track_end
        ratio = 1 - (y - track_start) / (track_end - track_start)
    end

    ratio = math.max(0, math.min(1, ratio))
    local new_value = self.min + ratio * range

    -- 按步长取整
    if self.step >= 1 then
        new_value = math.floor(new_value / self.step) * self.step
    end

    new_value = math.max(self.min, math.min(self.max, new_value))

    local old_value = self.value
    self.value = new_value
    self:_calculate_thumb()

    if old_value ~= self.value and self.on_change then
        self.on_change(self, self.value)
    end
end

-- ============================================
-- 方法
-- ============================================

function Slider:get_value()
    return self.value
end

function Slider:set_value(value)
    local old_value = self.value
    self.value = math.max(self.min, math.min(self.max, value))

    if self.step >= 1 then
        self.value = math.floor(self.value / self.step) * self.step
    end

    self:_calculate_thumb()

    if old_value ~= self.value and self.on_change then
        self.on_change(self, self.value)
    end
end

function Slider:set_range(min, max)
    self.min = min
    self.max = max
    self:set_value(self.value)
end

function Slider:get_percentage()
    local range = self.max - self.min
    return range > 0 and ((self.value - self.min) / range) * 100 or 0
end

-- ============================================
-- 绘制工具
-- ============================================

function Slider:_draw_rect(x, y, w, h, color)
end

function Slider:_draw_circle(x, y, r, color)
end

function Slider:_draw_circle_border(x, y, r, bw, color)
end

function Slider:_draw_round_rect(x, y, w, h, r, color)
end

-- ============================================
-- 进度条
-- ============================================

local ProgressBar = {}
ProgressBar.__index = ProgressBar

function _M.create_progress_bar(options)
    options = options or {}

    local self = setmetatable({}, ProgressBar)

    -- 范围
    self.min = options.min or 0
    self.max = options.max or 100
    self.value = options.value or 0

    -- 样式
    self.show_text = options.show_text ~= false
    self.show_percentage = options.show_percentage ~= false
    self.animated = options.animated or false
    self.indeterminate = options.indeterminate or false

    -- 轨道
    self.track_thickness = options.track_thickness or 8
    self.track_padding = options.track_padding or 2
    self.corner_radius = options.corner_radius or 4

    -- 样式
    self.colors = {
        track_bg = 0x3D3D3D,
        fill = 0x194D7E,
        text = 0xFFFFFF,
        disabled_fill = 0x666666,
    }

    -- 动画
    self._animation_pos = 0

    return self
end

function ProgressBar:measure()
    return 200, self.track_thickness + self.track_padding * 2
end

function ProgressBar:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height

    self._track_x = x + self.track_padding
    self._track_y = y + (height - self.track_thickness) / 2
    self._track_width = width - self.track_padding * 2
    self._track_height = self.track_thickness
end

function ProgressBar:_render_content()
    -- 轨道背景
    self:_draw_round_rect(self._track_x, self._track_y, self._track_width, self._track_height, self.corner_radius, self.colors.track_bg)

    -- 计算填充宽度
    local fill_width
    if self.indeterminate then
        -- 不确定状态动画
        local phase = (self._animation_pos % 1)
        fill_width = self._track_width * 0.3
        local fill_x = self._track_x + phase * self._track_width
        self:_draw_round_rect(fill_x, self._track_y, fill_width, self._track_height, self.corner_radius, self.colors.fill)
    else
        local range = self.max - self.min
        local ratio = range > 0 and (self.value - self.min) / range or 0
        fill_width = self._track_width * ratio

        if fill_width > 0 then
            self:_draw_round_rect(self._track_x, self._track_y, fill_width, self._track_height, self.corner_radius, self.colors.fill)
        end
    end

    -- 文字
    if self.show_text then
        local text
        if self.show_percentage then
            local pct = self:get_percentage()
            text = string.format("%d%%", pct)
        else
            text = string.format("%d / %d", self.value, self.max)
        end

        local text_width = #text * 8
        local text_x = self._x + (self._width - text_width) / 2
        local text_y = self._y + (self._height - 14) / 2

        self:_draw_text(text, text_x, text_y, self.colors.text)
    end
end

-- ============================================
-- 方法
-- ============================================

function ProgressBar:get_value()
    return self.value
end

function ProgressBar:set_value(value)
    self.value = math.max(self.min, math.min(self.max, value))
end

function ProgressBar:get_percentage()
    local range = self.max - self.min
    return range > 0 and math.floor((self.value - self.min) / range * 100) or 0
end

function ProgressBar:set_percentage(pct)
    pct = math.max(0, math.min(100, pct))
    local range = self.max - self.min
    self.value = self.min + pct / 100 * range
end

function ProgressBar:increment(delta)
    self:set_value(self.value + (delta or 1))
end

function ProgressBar:set_indeterminate(indeterminate)
    self.indeterminate = indeterminate
end

function ProgressBar:tick()
    if self.indeterminate then
        self._animation_pos = (self._animation_pos + 0.02) % 1.3
    end
end

return _M
