---
--- 汐源邮箱桌面组件 - 分割面板
---

local xiyuan_desktop_splitter = {}
local _M = xiyuan_desktop_splitter

_M._VERSION = "2.0.0"

-- ============================================
-- 分割方向
-- ============================================

_M.DIRECTION = {
    HORIZONTAL = "horizontal",  -- 左右分割
    VERTICAL = "vertical",     -- 上下分割
}

-- ============================================
-- 分割面板
-- ============================================

local Splitter = {}
Splitter.__index = Splitter

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Splitter)

    -- 方向
    self.direction = options.direction or _M.DIRECTION.HORIZONTAL

    -- 第一个面板
    self.first = options.first or nil
    self.first_size = options.first_size or 0.5  -- 比例或像素

    -- 第二个面板
    self.second = options.second or nil
    self.second_size = options.second_size or nil

    -- 分割条
    self.splitter_size = options.splitter_size or 6
    self.splitter_pos = 0.5  -- 比例位置
    self.min_first_size = options.min_first_size or 100
    self.min_second_size = options.min_second_size or 100

    -- 可折叠
    self.collapsible = options.collapsible or false
    self.first_collapsed = false
    self.second_collapsed = false
    self.collapsed_size = 24  -- 折叠后的标题栏大小

    -- 折叠按钮
    self.show_collapse_buttons = options.show_collapse_buttons ~= false

    -- 样式
    self.colors = {
        splitter_bg = 0x2D2D2D,
        splitter_hover = 0x3D3D3D,
        splitter_active = 0x194D7E,
        border = 0x3D3D3D,
    }

    -- 拖拽状态
    self._dragging = false
    self._drag_start = 0
    self._drag_pos = 0

    -- 回调
    self.on_resize = options.on_resize
    self.on_splitter_move = options.on_splitter_move

    return self
end

function Splitter:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height

    self:_calculate_positions()
    self:_do_layout()
end

function Splitter:_calculate_positions()
    local total_size

    if self.direction == _M.DIRECTION.HORIZONTAL then
        total_size = self._width
    else
        total_size = self._height
    end

    -- 计算分割条位置
    local first_size
    if self.first_collapsed then
        first_size = self.collapsed_size
    elseif self.second_collapsed then
        first_size = total_size - self.splitter_size - self.collapsed_size
    else
        if type(self.first_size) == "number" and self.first_size > 1 then
            -- 像素值
            first_size = self.first_size
        else
            -- 比例
            first_size = total_size * self.splitter_pos
        end
    end

    -- 限制最小大小
    if not self.first_collapsed then
        first_size = math.max(first_size, self.min_first_size)
    end
    if not self.second_collapsed then
        local second_min = math.max(self.min_second_size, self.splitter_size)
        first_size = math.min(first_size, total_size - second_min)
    end

    -- 计算各区域
    if self.direction == _M.DIRECTION.HORIZONTAL then
        self._first_x = self._x
        self._first_y = self._y
        self._first_width = first_size
        self._first_height = self._height

        self._splitter_x = self._x + first_size
        self._splitter_y = self._y
        self._splitter_width = self.splitter_size
        self._splitter_height = self._height

        self._second_x = self._x + first_size + self.splitter_size
        self._second_y = self._y
        self._second_width = self._width - first_size - self.splitter_size
        self._second_height = self._height
    else
        self._first_x = self._x
        self._first_y = self._y
        self._first_width = self._width
        self._first_height = first_size

        self._splitter_x = self._x
        self._splitter_y = self._y + first_size
        self._splitter_width = self._width
        self._splitter_height = self.splitter_size

        self._second_x = self._x
        self._second_y = self._y + first_size + self.splitter_size
        self._second_width = self._width
        self._second_height = self._height - first_size - self.splitter_size
    end
end

function Splitter:_do_layout()
    -- 布局第一个面板
    if self.first then
        local collapsed = self.first_collapsed
        local x, y, w, h

        if self.direction == _M.DIRECTION.HORIZONTAL then
            if collapsed then
                x = self._first_x
                y = self._first_y
                w = self.collapsed_size
                h = self._first_height
            else
                x = self._first_x
                y = self._first_y
                w = self._first_width
                h = self._first_height
            end
        else
            x = self._first_x
            y = self._first_y
            w = self._first_width
            h = collapsed and self.collapsed_size or self._first_height
        end

        self.first:layout(x, y, w, h)
    end

    -- 布局第二个面板
    if self.second and not self.second_collapsed then
        self.second:layout(self._second_x, self._second_y, self._second_width, self._second_height)
    end
end

function Splitter:render()
    -- 渲染第一个面板
    if self.first then
        self.first:render()
    end

    -- 渲染第二个面板
    if self.second and not self.second_collapsed then
        self.second:render()
    end

    -- 渲染分割条
    self:_render_splitter()
end

function Splitter:_render_splitter()
    local colors = self.colors

    -- 背景
    local bg = colors.splitter_bg
    if self._dragging then
        bg = colors.splitter_active
    elseif self._hovered then
        bg = colors.splitter_hover
    end

    self:_draw_rect(self._splitter_x, self._splitter_y, self._splitter_width, self._splitter_height, bg)

    -- 拖拽指示器
    if self._dragging then
        local indicator_size = 4
        local indicator_spacing = 8

        if self.direction == _M.DIRECTION.HORIZONTAL then
            -- 垂直拖拽指示器
            local x = self._splitter_x + self.splitter_size / 2
            local y_start = self._splitter_y + indicator_spacing
            local y_end = self._splitter_y + self._splitter_height - indicator_spacing

            for y = y_start, y_end, indicator_size * 2 do
                self:_draw_rect(x - indicator_size / 2, y, indicator_size, indicator_size, 0xFFFFFF)
            end
        else
            -- 水平拖拽指示器
            local y = self._splitter_y + self.splitter_size / 2
            local x_start = self._splitter_x + indicator_spacing
            local x_end = self._splitter_x + self._splitter_width - indicator_spacing

            for x = x_start, x_end, indicator_size * 2 do
                self:_draw_rect(x, y - indicator_size / 2, indicator_size, indicator_size, 0xFFFFFF)
            end
        end
    else
        -- 普通分割条样式
        if self.direction == _M.DIRECTION.HORIZONTAL then
            -- 三条线
            for i = 0, 2 do
                local x = self._splitter_x + 2
                local y = self._splitter_y + self._splitter_height / 2 - 1 + i * 2
                self:_draw_rect(x, y, self.splitter_size - 4, 1, colors.border)
            end
        else
            for i = 0, 2 do
                local y = self._splitter_y + 2
                local x = self._splitter_x + self._splitter_width / 2 - 1 + i * 2
                self:_draw_rect(x, y, 1, self.splitter_size - 4, colors.border)
            end
        end
    end

    -- 折叠按钮
    if self.show_collapse_buttons then
        self:_render_collapse_buttons()
    end
end

function Splitter:_render_collapse_buttons()
    local btn_size = 16
    local icon_size = 10

    if self.direction == _M.DIRECTION.HORIZONTAL then
        local btn_x = self._splitter_x + (self.splitter_size - btn_size) / 2
        local first_btn_y = self._splitter_y + 4
        local second_btn_y = self._splitter_y + self._splitter_height - btn_size - 4

        -- 第一个面板折叠按钮
        if self.collapsible then
            local first_icon = self.first_collapsed and "▶" or "◀"
            local first_bg = self.first_collapsed and 0x194D7E or self.colors.splitter_bg
            self:_draw_rect(btn_x, first_btn_y, btn_size, btn_size, first_bg)
            self:_draw_text(first_icon, btn_x + (btn_size - icon_size) / 2, first_btn_y + (btn_size - icon_size) / 2, 0xFFFFFF)

            -- 第二个面板折叠按钮
            local second_icon = self.second_collapsed and "◀" or "▶"
            local second_bg = self.second_collapsed and 0x194D7E or self.colors.splitter_bg
            self:_draw_rect(btn_x, second_btn_y, btn_size, btn_size, second_bg)
            self:_draw_text(second_icon, btn_x + (btn_size - icon_size) / 2, second_btn_y + (btn_size - icon_size) / 2, 0xFFFFFF)
        end
    else
        local btn_y = self._splitter_y + (self.splitter_size - btn_size) / 2
        local first_btn_x = self._splitter_x + 4
        local second_btn_x = self._splitter_x + self._splitter_width - btn_size - 4

        if self.collapsible then
            local first_icon = self.first_collapsed and "▼" or "▲"
            self:_draw_rect(first_btn_x, btn_y, btn_size, btn_size, self.colors.splitter_bg)
            self:_draw_text(first_icon, first_btn_x + 3, btn_y + 3, 0xFFFFFF)

            local second_icon = self.second_collapsed and "▲" or "▼"
            self:_draw_rect(second_btn_x, btn_y, btn_size, btn_size, self.colors.splitter_bg)
            self:_draw_text(second_icon, second_btn_x + 3, btn_y + 3, 0xFFFFFF)
        end
    end
end

-- ============================================
-- 输入处理
-- ============================================

function Splitter:handle_event(event)
    local handled = false

    -- 检查分割条拖拽
    if event.type == "mouse_press" then
        if self:_is_on_splitter(event.x, event.y) then
            self._dragging = true
            self._drag_start = self.direction == _M.DIRECTION.HORIZONTAL and event.x or event.y
            self._drag_pos = self.splitter_pos
            handled = true
        end
    elseif event.type == "mouse_move" then
        -- 更新悬停状态
        self._hovered = self:_is_on_splitter(event.x, event.y)

        -- 拖拽
        if self._dragging then
            local total_size = self.direction == _M.DIRECTION.HORIZONTAL and self._width or self._height
            local current = self.direction == _M.DIRECTION.HORIZONTAL and event.x or event.y

            local delta = current - self._drag_start
            local delta_ratio = delta / total_size

            local new_pos = self._drag_pos + delta_ratio
            new_pos = math.max(self.min_first_size / total_size, new_pos)
            new_pos = math.min(1 - self.min_second_size / total_size, new_pos)

            self.splitter_pos = new_pos
            self:_calculate_positions()
            self:_do_layout()

            if self.on_splitter_move then
                self.on_splitter_move(self, new_pos)
            end

            handled = true
        end
    elseif event.type == "mouse_release" then
        if self._dragging then
            self._dragging = false
            handled = true

            if self.on_resize then
                self.on_resize(self)
            end
        end
    end

    -- 分发给子面板
    if not handled then
        -- 检查第一个面板
        if self.first and self:_is_in_first(event.x, event.y) then
            if self.first_collapsed then
                -- 检查折叠按钮
                if self.show_collapse_buttons and self:_is_on_collapse_button(1, event.x, event.y) then
                    self:toggle_first()
                    handled = true
                end
            else
                handled = self.first:handle_event(event)
            end
        end

        -- 检查第二个面板
        if not handled and self.second and self:_is_in_second(event.x, event.y) then
            if self.second_collapsed then
                if self.show_collapse_buttons and self:_is_on_collapse_button(2, event.x, event.y) then
                    self:toggle_second()
                    handled = true
                end
            else
                handled = self.second:handle_event(event)
            end
        end
    end

    return handled
end

function Splitter:_is_on_splitter(x, y)
    return x >= self._splitter_x and x < self._splitter_x + self._splitter_width
        and y >= self._splitter_y and y < self._splitter_y + self._splitter_height
end

function Splitter:_is_in_first(x, y)
    return x >= self._first_x and x < self._first_x + self._first_width
        and y >= self._first_y and y < self._first_y + self._first_height
end

function Splitter:_is_in_second(x, y)
    return x >= self._second_x and x < self._second_x + self._second_width
        and y >= self._second_y and y < self._second_y + self._second_height
end

function Splitter:_is_on_collapse_button(panel, x, y)
    local btn_size = 16
    if self.direction == _M.DIRECTION.HORIZONTAL then
        local btn_x = self._splitter_x + (self.splitter_size - btn_size) / 2
        if panel == 1 then
            return x >= btn_x and x < btn_x + btn_size
               and y >= self._splitter_y + 4 and y < self._splitter_y + 20
        else
            return x >= btn_x and x < btn_x + btn_size
               and y >= self._splitter_y + self._splitter_height - 20 and y < self._splitter_y + self._splitter_height - 4
        end
    else
        local btn_y = self._splitter_y + (self.splitter_size - btn_size) / 2
        if panel == 1 then
            return y >= btn_y and y < btn_y + btn_size
               and x >= self._splitter_x + 4 and x < self._splitter_x + 20
        else
            return y >= btn_y and y < btn_y + btn_size
               and x >= self._splitter_x + self._splitter_width - 20 and x < self._splitter_x + self._splitter_width - 4
        end
    end
end

-- ============================================
-- 方法
-- ============================================

function Splitter:toggle_first()
    if not self.collapsible then return end
    self.first_collapsed = not self.first_collapsed
    self:_calculate_positions()
    self:_do_layout()
end

function Splitter:toggle_second()
    if not self.collapsible then return end
    self.second_collapsed = not self.second_collapsed
    self:_calculate_positions()
    self:_do_layout()
end

function Splitter:set_first(widget)
    self.first = widget
    self:_calculate_positions()
    self:_do_layout()
end

function Splitter:set_second(widget)
    self.second = widget
    self:_calculate_positions()
    self:_do_layout()
end

function Splitter:set_position(pos)
    self.splitter_pos = math.max(0, math.min(1, pos))
    self:_calculate_positions()
    self:_do_layout()
end

function Splitter:get_position()
    return self.splitter_pos
end

-- ============================================
-- 绘制工具
-- ============================================

function Splitter:_draw_rect(x, y, w, h, color)
end

function Splitter:_draw_text(text, x, y, color)
end

return _M
