--[[
  xiyuan_desktop/layout/grid.lua - Grid 网格布局

  网格布局，支持行/列定义和跨行/跨列
]]

local GridLayout = {}
GridLayout.__index = GridLayout

-- 创建网格布局
function GridLayout.new(config)
    local self = setmetatable({}, GridLayout)

    self.rows = config.rows or 0
    self.columns = config.columns or 0
    self.spacing = config.spacing or { row = 4, column = 4 }
    self.padding = config.padding or { top = 0, right = 0, bottom = 0, left = 0 }

    self.children = {}  -- { child, row, column, row_span, col_span }
    self.row_heights = config.row_heights or {}  -- 固定行高
    self.column_widths = config.column_widths or {}  -- 固定列宽

    self.row_stretch = config.row_stretch or {}  -- 行拉伸因子
    self.column_stretch = config.column_stretch or {}  -- 列拉伸因子

    return self
end

-- 添加子元素到网格
function GridLayout:add(child, row, column, row_span, col_span)
    table.insert(self.children, {
        child = child,
        row = row,
        column = column,
        row_span = row_span or 1,
        col_span = col_span or 1,
    })

    -- 更新行列数
    self.rows = math.max(self.rows, row + row_span)
    self.columns = math.max(self.columns, column + col_span)

    return self
end

-- 设置行高
function GridLayout:set_row_height(row, height)
    self.row_heights[row] = height
end

-- 设置列宽
function GridLayout:set_column_width(column, width)
    self.column_widths[column] = width
end

-- 设置行拉伸
function GridLayout:set_row_stretch(row, stretch)
    self.row_stretch[row] = stretch
end

-- 设置列拉伸
function GridLayout:set_column_stretch(column, stretch)
    self.column_stretch[column] = stretch
end

-- 移除子元素
function GridLayout:remove(child)
    for i, item in ipairs(self.children) do
        if item.child == child then
            table.remove(self.children, i)
            return true
        end
    end
    return false
end

-- 布局计算
function GridLayout:layout(container_width, container_height)
    if #self.children == 0 then
        return {}
    end

    local layouts = {}

    local available_width = container_width - self.padding.left - self.padding.right
    local available_height = container_height - self.padding.top - self.padding.bottom

    -- 计算行列尺寸
    local col_widths = self:_calculate_column_widths(available_width)
    local row_heights = self:_calculate_row_heights(available_height)

    -- 计算每个子元素的位置
    for _, item in ipairs(self.children) do
        local x = self.padding.left
        local y = self.padding.top
        local width = 0
        local height = 0

        -- 计算 X 位置
        for c = 0, item.column - 1 do
            x = x + col_widths[c] + self.spacing.column
        end

        -- 计算 Y 位置
        for r = 0, item.row - 1 do
            y = y + row_heights[r] + self.spacing.row
        end

        -- 计算宽度
        for c = item.column, item.column + item.col_span - 1 do
            width = width + col_widths[c]
            if c > item.column then
                width = width + self.spacing.column
            end
        end

        -- 计算高度
        for r = item.row, item.row + item.row_span - 1 do
            height = height + row_heights[r]
            if r > item.row then
                height = height + self.spacing.row
            end
        end

        layouts[item.child] = {
            x = x,
            y = y,
            width = width,
            height = height,
        }
    end

    return layouts
end

-- 计算列宽
function GridLayout:_calculate_column_widths(available_width)
    local widths = {}

    local fixed_total = 0
    local stretch_total = 0
    local stretch_count = 0

    for c = 0, self.columns - 1 do
        if self.column_widths[c] then
            widths[c] = self.column_widths[c]
            fixed_total = fixed_total + widths[c]
        else
            stretch_count = stretch_count + 1
            stretch_total = stretch_total + (self.column_stretch[c] or 1)
        end
    end

    -- 间距总宽度
    local spacing_total = (self.columns - 1) * self.spacing.column
    fixed_total = fixed_total + spacing_total

    -- 可用拉伸空间
    local stretch_space = math.max(0, available_width - fixed_total)

    for c = 0, self.columns - 1 do
        if not widths[c] then
            widths[c] = math.floor(stretch_space * ((self.column_stretch[c] or 1) / stretch_total))
        end
    end

    return widths
end

-- 计算行高
function GridLayout:_calculate_row_heights(available_height)
    local heights = {}

    local fixed_total = 0
    local stretch_total = 0
    local stretch_count = 0

    for r = 0, self.rows - 1 do
        if self.row_heights[r] then
            heights[r] = self.row_heights[r]
            fixed_total = fixed_total + heights[r]
        else
            stretch_count = stretch_count + 1
            stretch_total = stretch_total + (self.row_stretch[r] or 1)
        end
    end

    -- 间距总高度
    local spacing_total = (self.rows - 1) * self.spacing.row
    fixed_total = fixed_total + spacing_total

    -- 可用拉伸空间
    local stretch_space = math.max(0, available_height - fixed_total)

    for r = 0, self.rows - 1 do
        if not heights[r] then
            heights[r] = math.floor(stretch_space * ((self.row_stretch[r] or 1) / stretch_total))
        end
    end

    return heights
end

-- 获取首选尺寸
function GridLayout:get_preferred_size()
    local width = 0
    local height = 0

    local col_widths = {}
    local row_heights = {}

    for c = 0, self.columns - 1 do
        col_widths[c] = self.column_widths[c] or 0
    end

    for r = 0, self.rows - 1 do
        row_heights[r] = self.row_heights[r] or 0
    end

    -- 计算每个子元素的首选尺寸
    for _, item in ipairs(self.children) do
        local size = self:_get_preferred_size(item.child)

        -- 分配给跨的列
        local col_size = math.ceil(size.width / item.col_span)
        local row_size = math.ceil(size.height / item.row_span)

        for c = item.column, item.column + item.col_span - 1 do
            col_widths[c] = math.max(col_widths[c], col_size)
        end

        for r = item.row, item.row + item.row_span - 1 do
            row_heights[r] = math.max(row_heights[r], row_size)
        end
    end

    -- 汇总
    for c = 0, self.columns - 1 do
        width = width + col_widths[c] + self.spacing.column
    end

    for r = 0, self.rows - 1 do
        height = height + row_heights[r] + self.spacing.row
    end

    -- 减去最后间距
    if self.columns > 0 then
        width = width - self.spacing.column
    end
    if self.rows > 0 then
        height = height - self.spacing.row
    end

    return {
        width = width + self.padding.left + self.padding.right,
        height = height + self.padding.top + self.padding.bottom,
    }
end

-- 获取子元素首选尺寸
function GridLayout:_get_preferred_size(child)
    if child.get_preferred_size then
        return child:get_preferred_size()
    end

    return {
        width = child.width or 100,
        height = child.height or 30,
    }
end

-- 设置间距
function GridLayout:set_spacing(row_spacing, column_spacing)
    self.spacing = {
        row = row_spacing or 4,
        column = column_spacing or 4,
    }
end

-- 设置内边距
function GridLayout:set_padding(padding)
    self.padding = padding
end

return GridLayout
