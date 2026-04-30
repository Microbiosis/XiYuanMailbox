--[[
  xiyuan_widget/splitter.lua - 分割器组件

  提供可拖动调整大小的分割面板
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local Splitter = setmetatable({}, { __index = Widget })
Splitter.__index = Splitter

-- 分割方向
Splitter.DIRECTION = {
    HORIZONTAL = "horizontal",
    VERTICAL = "vertical",
}

-- 创建 Splitter 实例
function Splitter.new(options)
    local self = setmetatable(Widget.new(options), Splitter)

    options = options or {}

    -- 方向
    self.direction = options.direction or Splitter.DIRECTION.HORIZONTAL

    -- 面板
    self.first_panel = options.first_panel or Widget.new()
    self.second_panel = options.second_panel or Widget.new()

    -- 分割条
    self.splitter_size = options.splitter_size or 6
    self.splitter_position = options.splitter_position or 0.5  -- 0-1 比例
    self.min_first_size = options.min_first_size or 50
    self.min_second_size = options.min_second_size or 50

    -- 拖拽状态
    self.is_dragging = false
    self.drag_start_pos = 0
    self.drag_start_split = 0

    -- 颜色
    self.colors = {
        background = options.background or "#f0f0f0",
        splitter = options.splitter_color or "#c0c0c0",
        splitter_hover = options.splitter_hover or "#a0a0a0",
        splitter_drag = options.splitter_drag or "#808080",
    }

    -- 添加子面板
    self:add_child(self.first_panel)
    self:add_child(self.second_panel)

    return self
end

-- 设置第一个面板
function Splitter:set_first_panel(panel)
    if self.first_panel then
        self:remove_child(self.first_panel)
    end
    self.first_panel = panel
    self:add_child(panel)
    self:invalidate()
end

-- 设置第二个面板
function Splitter:set_second_panel(panel)
    if self.second_panel then
        self:remove_child(self.second_panel)
    end
    self.second_panel = panel
    self:add_child(panel)
    self:invalidate()
end

-- 获取分割条位置
function Splitter:get_splitter_position()
    return self.splitter_position
end

-- 设置分割条位置
function Splitter:set_splitter_position(position)
    self.splitter_position = math.max(0, math.min(1, position))
    self:layout()
    self:invalidate()
end

-- 获取分割条坐标
function Splitter:_get_splitter_coords()
    local x, y

    if self.direction == Splitter.DIRECTION.HORIZONTAL then
        x = self.splitter_position * (self.width - self.splitter_size)
        y = 0
    else
        x = 0
        y = self.splitter_position * (self.height - self.splitter_size)
    end

    return x, y
end

-- 是否在分割条上
function Splitter:_is_on_splitter(x, y)
    local sx, sy = self:_get_splitter_coords()

    if self.direction == Splitter.DIRECTION.HORIZONTAL then
        return y >= sy and y < sy + self.splitter_size and
               x >= sx and x < sx + self.splitter_size
    else
        return x >= sx and x < sx + self.splitter_size and
               y >= sy and y < sy + self.splitter_size
    end
end

-- 布局
function Splitter:layout()
    local sx, sy = self:_get_splitter_coords()

    if self.direction == Splitter.DIRECTION.HORIZONTAL then
        self.first_panel:set_bounds({
            x = 0,
            y = 0,
            width = sx,
            height = self.height,
        })

        self.second_panel:set_bounds({
            x = sx + self.splitter_size,
            y = 0,
            width = self.width - sx - self.splitter_size,
            height = self.height,
        })
    else
        self.first_panel:set_bounds({
            x = 0,
            y = 0,
            width = self.width,
            height = sy,
        })

        self.second_panel:set_bounds({
            x = 0,
            y = sy + self.splitter_size,
            width = self.width,
            height = self.height - sy - self.splitter_size,
        })
    end
end

-- 鼠标按下
function Splitter:on_mouse_down(x, y, button)
    if button == 1 and self:_is_on_splitter(x, y) then
        self.is_dragging = true
        self.drag_start_pos = self.direction == Splitter.DIRECTION.HORIZONTAL and x or y
        self.drag_start_split = self.splitter_position
        return true
    end

    return false
end

-- 鼠标移动
function Splitter:on_mouse_move(x, y, button)
    -- 更新悬停状态
    local old_hovered = self.splitter_hovered
    self.splitter_hovered = self:_is_on_splitter(x, y)

    if self.is_dragging then
        local total_size = self.direction == Splitter.DIRECTION.HORIZONTAL and self.width or self.height
        local splitter_total = total_size - self.splitter_size
        local current_pos = self.direction == Splitter.DIRECTION.HORIZONTAL and x or y

        local delta = current_pos - self.drag_start_pos
        local delta_ratio = delta / splitter_total

        local new_position = self.drag_start_split + delta_ratio

        -- 应用最小尺寸限制
        local min_ratio = self.min_first_size / splitter_total
        local max_ratio = 1 - (self.min_second_size / splitter_total)

        new_position = math.max(min_ratio, math.min(max_ratio, new_position))

        self.splitter_position = new_position
        self:layout()
        self:invalidate()

        return true
    elseif old_hovered ~= self.splitter_hovered then
        self:invalidate()
    end

    return false
end

-- 鼠标释放
function Splitter:on_mouse_up(x, y, button)
    if self.is_dragging then
        self.is_dragging = false
        return true
    end
    return false
end

-- 获取首选尺寸
function Splitter:get_preferred_size()
    local first = self.first_panel:get_preferred_size()
    local second = self.second_panel:get_preferred_size()

    if self.direction == Splitter.DIRECTION.HORIZONTAL then
        return {
            width = first.width + second.width + self.splitter_size,
            height = math.max(first.height, second.height),
        }
    else
        return {
            width = math.max(first.width, second.width),
            height = first.height + second.height + self.splitter_size,
        }
    end
end

-- 渲染自身
function Splitter:_render_self(context)
    -- 背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 分割条
    local sx, sy = self:_get_splitter_coords()

    local splitter_color
    if self.is_dragging then
        splitter_color = self.colors.splitter_drag
    elseif self.splitter_hovered then
        splitter_color = self.colors.splitter_hover
    else
        splitter_color = self.colors.splitter
    end

    if self.direction == Splitter.DIRECTION.HORIZONTAL then
        context:fill_rect(sx, 0, self.splitter_size, self.height, splitter_color)
    else
        context:fill_rect(0, sy, self.width, self.splitter_size, splitter_color)
    end
end

-- 工厂函数
function Splitter.splitter(options)
    return Splitter.new(options)
end

return Splitter
