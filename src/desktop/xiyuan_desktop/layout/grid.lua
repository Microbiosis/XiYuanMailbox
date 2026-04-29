---
--- 汐源邮箱桌面布局 - 网格布局
---

local xiyuan_desktop_grid = {}
local _M = xiyuan_desktop_grid

_M._VERSION = "2.0.0"

-- ============================================
-- 网格布局
-- ============================================

local Grid = {}
Grid.__index = Grid

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Grid)

    -- 网格配置
    self.columns = options.columns or 2
    self.rows = options.rows or 0  -- 0 表示自动计算
    self.row_height = options.row_height or 30
    self.column_width = options.column_width or 100
    self.column_spacing = options.column_spacing or 0
    self.row_spacing = options.row_spacing or 0

    -- 内边距
    self.padding = options.padding or {left = 0, right = 0, top = 0, bottom = 0}

    -- 对齐
    self.halign = options.halign or "start"
    self.valign = options.valign or "start"

    -- 子元素（按位置）
    self.children = {}  -- {[row][col] = widget}
    self.child_list = {}  -- 顺序列表

    -- 尺寸
    self.width = options.width or "fill"
    self.height = options.height or "fill"

    -- 实际尺寸
    self._width = 0
    self._height = 0
    self._x = 0
    self._y = 0

    -- 父元素
    self.parent = nil

    -- 主题
    self.theme = nil

    -- 可见性
    self.visible = true

    return self
end

-- ============================================
-- 子元素管理
-- ============================================

function Grid:add(widget, row, col, row_span, col_span)
    row = row or 0
    col = col or 0
    row_span = row_span or 1
    col_span = col_span or 1

    widget.parent = self
    widget.grid_row = row
    widget.grid_col = col
    widget.grid_row_span = row_span
    widget.grid_col_span = col_span

    -- 存储
    self.children[row] = self.children[row] or {}
    self.children[row][col] = widget

    -- 添加到列表
    table.insert(self.child_list, widget)

    self:invalidate()
    return self
end

function Grid:remove(widget)
    local row = widget.grid_row
    local col = widget.grid_col

    if self.children[row] then
        self.children[row][col] = nil
    end

    for i, child in ipairs(self.child_list) do
        if child == widget then
            table.remove(self.child_list, i)
            break
        end
    end

    widget.parent = nil
    self:invalidate()
end

function Grid:clear()
    self.children = {}
    self.child_list = {}
    self:invalidate()
end

function Grid:get_children()
    return self.child_list
end

function Grid:get_at(row, col)
    if self.children[row] then
        return self.children[row][col]
    end
    return nil
end

-- ============================================
-- 布局计算
-- ============================================

function Grid:invalidate()
    if self.parent then
        self.parent:invalidate()
    end
end

function Grid:measure()
    local max_row = 0
    local max_col = 0

    for row, cols in pairs(self.children) do
        max_row = math.max(max_row, row)
        for col, _ in pairs(cols) do
            max_col = math.max(max_col, col)
        end
    end

    local total_width = self.padding.left + self.padding.right +
                        (max_col + 1) * self.column_width +
                        max_col * self.column_spacing

    local rows_count = self.rows > 0 and self.rows or (max_row + 1)
    local total_height = self.padding.top + self.padding.bottom +
                         rows_count * self.row_height +
                         (rows_count - 1) * self.row_spacing

    return total_width, total_height
end

function Grid:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height

    self:_do_layout(x, y, width, height)
end

function Grid:_do_layout(x, y, width, height)
    -- 计算实际列宽
    local available_width = width - self.padding.left - self.padding.right
    local col_count = 0
    local max_col = 0

    for row, cols in pairs(self.children) do
        for col, _ in pairs(cols) do
            max_col = math.max(max_col, col)
        end
    end

    col_count = max_col + 1
    local actual_col_width = available_width / col_count

    -- 遍历并布局
    for _, widget in ipairs(self.child_list) do
        local row = widget.grid_row
        local col = widget.grid_col
        local row_span = widget.grid_row_span or 1
        local col_span = widget.grid_col_span or 1

        local wx = x + self.padding.left + col * actual_col_width + col * self.column_spacing
        local wy = y + self.padding.top + row * self.row_height + row * self.row_spacing

        local ww = actual_col_width * col_span + (col_span - 1) * self.column_spacing
        local wh = self.row_height * row_span + (row_span - 1) * self.row_spacing

        widget:layout(wx, wy, ww, wh)
    end
end

-- ============================================
-- 渲染
-- ============================================

function Grid:render()
    if not self.visible then
        return
    end

    for _, child in ipairs(self.child_list) do
        if child.visible then
            child:render()
        end
    end
end

function Grid:update()
    for _, child in ipairs(self.child_list) do
        if child.visible then
            child:update()
        end
    end
end

-- ============================================
-- 事件处理
-- ============================================

function Grid:handle_event(event)
    for _, child in ipairs(self.child_list) do
        if child.visible and child.enabled then
            if event.x >= child._x and event.x < child._x + child._width and
               event.y >= child._y and event.y < child._y + child._height then
                if child:handle_event(event) then
                    return true
                end
            end
        end
    end
    return false
end

-- ============================================
-- 尺寸
-- ============================================

function Grid:set_size(width, height)
    self.width = width
    self.height = height
    self:invalidate()
end

function Grid:get_size()
    return self._width, self._height
end

function Grid:set_theme(theme)
    self.theme = theme
    for _, child in ipairs(self.child_list) do
        child:set_theme(theme)
    end
end

return _M
