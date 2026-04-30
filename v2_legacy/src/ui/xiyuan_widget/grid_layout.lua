--[[
  xiyuan_widget/grid_layout.lua - 网格布局

  提供行列网格布局容器
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local GridLayout = setmetatable({}, { __index = Widget })
GridLayout.__index = GridLayout

-- 创建 GridLayout 实例
function GridLayout.new(options)
    local self = setmetatable(Widget.new(options), GridLayout)

    options = options or {}

    -- 网格配置
    self.rows = options.rows or 0  -- 0 表示自动
    self.columns = options.columns or 1
    self.row_spacing = options.row_spacing or 0
    self.column_spacing = options.column_spacing or 0

    -- 拉伸
    self.row_stretch = options.row_stretch or {}
    self.column_stretch = options.column_stretch or {}

    -- 边距
    self.padding = options.padding or 0

    -- 单元格对齐
    self.cell_align_x = options.cell_align_x or "start"
    self.cell_align_y = options.cell_align_y or "start"

    -- 位置追踪
    self._current_row = 0
    self._current_col = 0
    self._cell_positions = {}  -- { child = { row, col, row_span, col_span } }

    return self
end

-- 添加子项 (自动定位)
function GridLayout:add(child, options)
    options = options or {}

    local row = options.row or self._current_row
    local col = options.column or self._current_col
    local row_span = options.row_span or 1
    local col_span = options.col_span or 1

    self:_set_child_position(child, row, col, row_span, col_span)

    Widget.add_child(self, child)

    -- 更新当前位置
    self._current_col = self._current_col + col_span
    if self._current_col >= self.columns then
        self._current_col = 0
        self._current_row = self._current_row + 1
    end

    return self
end

-- 设置子项位置
function GridLayout:_set_child_position(child, row, col, row_span, col_span)
    self._cell_positions[child] = {
        row = row,
        col = col,
        row_span = row_span or 1,
        col_span = col_span or 1,
    }
end

-- 移除子项
function GridLayout:remove(child)
    self._cell_positions[child] = nil
    Widget.remove_child(self, child)
end

-- 设置行高
function GridLayout:set_row_height(row, height)
    self.row_stretch[row] = { type = "fixed", value = height }
    self:invalidate()
end

-- 设置列宽
function GridLayout:set_column_width(col, width)
    self.column_stretch[col] = { type = "fixed", value = width }
    self:invalidate()
end

-- 设置行拉伸
function GridLayout:set_row_stretch(row, stretch)
    self.row_stretch[row] = { type = "stretch", value = stretch }
    self:invalidate()
end

-- 设置列拉伸
function GridLayout:set_column_stretch(col, stretch)
    self.column_stretch[col] = { type = "stretch", value = stretch }
    self:invalidate()
end

-- 获取实际行数
function GridLayout:_get_actual_rows()
    if self.rows > 0 then
        return self.rows
    end

    local max_row = 0
    for child, pos in pairs(self._cell_positions) do
        local bottom = pos.row + pos.row_span - 1
        if bottom > max_row then
            max_row = bottom
        end
    end

    return max_row + 1
end

-- 计算布局
function GridLayout:_calculate_layout()
    local rows = self:_get_actual_rows()
    local cols = self.columns

    -- 计算行高
    local row_heights = {}
    local total_fixed_height = 0
    local stretch_rows = 0

    for r = 0, rows - 1 do
        local config = self.row_stretch[r]
        if config then
            if config.type == "fixed" then
                row_heights[r] = config.value
                total_fixed_height = total_fixed_height + config.value
            else
                stretch_rows = stretch_rows + (config.value or 1)
            end
        else
            stretch_rows = stretch_rows + 1
        end
    end

    -- 计算列宽
    local col_widths = {}
    local total_fixed_width = 0
    local stretch_cols = 0

    for c = 0, cols - 1 do
        local config = self.column_stretch[c]
        if config then
            if config.type == "fixed" then
                col_widths[c] = config.value
                total_fixed_width = total_fixed_width + config.value
            else
                stretch_cols = stretch_cols + (config.value or 1)
            end
        else
            stretch_cols = stretch_cols + 1
        end
    end

    -- 获取子项的首选尺寸
    local child_sizes = {}
    for _, child in ipairs(self.children) do
        child_sizes[child] = child:get_preferred_size()
    end

    -- 计算每行最大高度
    for r = 0, rows - 1 do
        if not row_heights[r] then
            local max_height = 0

            for child, pos in pairs(self._cell_positions) do
                if pos.row == r and pos.row_span == 1 then
                    local size = child_sizes[child]
                    max_height = math.max(max_height, size.height)
                end
            end

            row_heights[r] = max_height
            total_fixed_height = total_fixed_height + max_height
        end
    end

    -- 计算每列最大宽度
    for c = 0, cols - 1 do
        if not col_widths[c] then
            local max_width = 0

            for child, pos in pairs(self._cell_positions) do
                if pos.col == c and pos.col_span == 1 then
                    local size = child_sizes[child]
                    max_width = math.max(max_width, size.width)
                end
            end

            col_widths[c] = max_width
            total_fixed_width = total_fixed_width + max_width
        end
    end

    -- 分配剩余空间
    local available_height = self.height - 2 * self.padding - (rows - 1) * self.row_spacing
    local remaining_height = available_height - total_fixed_height

    if remaining_height > 0 and stretch_rows > 0 then
        local extra_per_stretch = remaining_height / stretch_rows
        for r = 0, rows - 1 do
            if not self.row_stretch[r] or self.row_stretch[r].type ~= "fixed" then
                row_heights[r] = row_heights[r] + extra_per_stretch * (self.row_stretch[r] and self.row_stretch[r].value or 1)
            end
        end
    end

    local available_width = self.width - 2 * self.padding - (cols - 1) * self.column_spacing
    local remaining_width = available_width - total_fixed_width

    if remaining_width > 0 and stretch_cols > 0 then
        local extra_per_stretch = remaining_width / stretch_cols
        for c = 0, cols - 1 do
            if not self.column_stretch[c] or self.column_stretch[c].type ~= "fixed" then
                col_widths[c] = col_widths[c] + extra_per_stretch * (self.column_stretch[c] and self.column_stretch[c].value or 1)
            end
        end
    end

    -- 计算累积位置
    local row_positions = { [0] = self.padding }
    for r = 1, rows do
        row_positions[r] = row_positions[r - 1] + row_heights[r - 1] + self.row_spacing
    end

    local col_positions = { [0] = self.padding }
    for c = 1, cols do
        col_positions[c] = col_positions[c - 1] + col_widths[c - 1] + self.column_spacing
    end

    return {
        row_heights = row_heights,
        col_widths = col_widths,
        row_positions = row_positions,
        col_positions = col_positions,
    }
end

-- 布局
function GridLayout:layout()
    if #self.children == 0 then
        return
    end

    local layout = self:_calculate_layout()

    for _, child in ipairs(self.children) do
        local pos = self._cell_positions[child]
        if pos then
            local x = layout.col_positions[pos.col]
            local y = layout.row_positions[pos.row]

            local width = 0
            for c = pos.col, pos.col + pos.col_span - 1 do
                width = width + layout.col_widths[c]
            end
            width = width + (pos.col_span - 1) * self.column_spacing

            local height = 0
            for r = pos.row, pos.row + pos.row_span - 1 do
                height = height + layout.row_heights[r]
            end
            height = height + (pos.row_span - 1) * self.row_spacing

            -- 单元格对齐
            local child_size = child:get_preferred_size()
            local offset_x = 0
            local offset_y = 0

            if self.cell_align_x == "center" then
                offset_x = (width - child_size.width) / 2
            elseif self.cell_align_x == "end" then
                offset_x = width - child_size.width
            end

            if self.cell_align_y == "center" then
                offset_y = (height - child_size.height) / 2
            elseif self.cell_align_y == "end" then
                offset_y = height - child_size.height
            end

            child:set_bounds({
                x = x + offset_x,
                y = y + offset_y,
                width = child_size.width,
                height = child_size.height,
            })
        end
    end
end

-- 获取首选尺寸
function GridLayout:get_preferred_size()
    local layout = self:_calculate_layout()

    local rows = self:_get_actual_rows()
    local cols = self.columns

    local total_width = 0
    local total_height = 0

    for c = 0, cols - 1 do
        total_width = total_width + (layout.col_widths[c] or 0)
    end

    for r = 0, rows - 1 do
        total_height = total_height + (layout.row_heights[r] or 0)
    end

    total_width = total_width + 2 * self.padding + (cols - 1) * self.column_spacing
    total_height = total_height + 2 * self.padding + (rows - 1) * self.row_spacing

    return {
        width = total_width,
        height = total_height,
    }
end

-- 工厂函数
function GridLayout.grid_layout(options)
    return GridLayout.new(options)
end

return GridLayout
