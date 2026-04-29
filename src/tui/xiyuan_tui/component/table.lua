---
--- 汐源邮箱 TUI - 表格组件
---

local xiyuan_tui_table = {}
local _M = xiyuan_tui_table

_M._VERSION = "2.0.0"

-- ============================================
-- 表格组件
-- ============================================

local Table = {}
Table.__index = Table

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Table)

    -- 列定义
    self.columns = options.columns or {
        {key = "name", title = "名称", width = 20},
        {key = "value", title = "值", width = 30},
    }

    -- 数据
    self.rows = options.rows or {}
    self.selected_row = options.selected_row or 0

    -- 滚动
    self.scroll_x = 0
    self.scroll_y = 0
    self.visible_rows = 0

    -- 表头
    self.show_header = options.show_header ~= false
    self.header_height = 1

    -- 焦点
    self.focusable = options.focusable ~= false
    self._focused = false

    -- 尺寸
    self.width = options.width or 80
    self.height = options.height or 10

    -- 位置
    self.x = options.x or 0
    self.y = options.y or 0

    -- 样式
    self.colors = {
        header_bg = 39,
        header_fg = 250,
        row_alt_bg = 237,
        row_selected_bg = 39,
        row_selected_fg = 250,
        border = 59,
    }

    -- 回调
    self.on_row_select = options.on_row_select
    self.on_row_activate = options.on_row_activate

    return self
end

-- ============================================
-- 渲染
-- ============================================

function Table:render()
    local y = self.y
    local content_height = self.height

    -- 表头
    if self.show_header then
        self:_draw_header(y)
        y = y + self.header_height
        content_height = content_height - self.header_height
    end

    -- 计算可见行数
    self.visible_rows = math.min(content_height, #self.rows)

    -- 行
    local start_row = self.scroll_y + 1
    local end_row = math.min(start_row + self.visible_rows - 1, #self.rows)

    for i = start_row, end_row do
        local row_y = y + (i - start_row)
        self:_draw_row(self.rows[i], i, row_y, i == self.selected_row)
    end

    -- 边框
    self:_draw_border()

    -- 滚动条
    if #self.rows > self.visible_rows then
        self:_draw_scrollbar()
    end
end

function Table:_draw_header(y)
    local x = self.x

    for _, col in ipairs(self.columns) do
        local width = col.width or 10
        local title = col.title or col.key

        -- 列标题
        self:_draw_box(x, y, width, self.header_height, self.colors.header_bg)
        self:_draw_text(title, x + 1, y, width - 2)

        x = x + width
    end
end

function Table:_draw_row(row, index, y, is_selected)
    local x = self.x

    for _, col in ipairs(self.columns) do
        local width = col.width or 10
        local value = row[col.key]

        if value == nil then
            value = ""
        end

        -- 格式化
        if col.formatter then
            value = col.formatter(value, row)
        end

        -- 截断
        local display_value = tostring(value)
        if #display_value > width - 2 then
            display_value = display_value:sub(1, width - 4) .. ".."
        end

        -- 背景
        if is_selected and self._focused then
            self:_draw_box(x + 1, y, width - 1, 1, self.colors.row_selected_bg)
        elseif index % 2 == 0 then
            -- 斑马纹
            self:_draw_box(x + 1, y, width - 1, 1, self.colors.row_alt_bg)
        end

        -- 值
        self:_draw_text(display_value, x + 2, y, width - 4)
        x = x + width
    end
end

function Table:_draw_border()
    -- 水平分隔线
    local y = self.y + self.header_height
    local sep = "─"

    for _, col in ipairs(self.columns) do
        local width = col.width or 10
        self:_draw_text(sep:rep(width - 1), self.x, y, width - 1)
        self.x = self.x + width
    end
end

function Table:_draw_scrollbar()
    local bar_height = self.visible_rows
    local bar_y = self.y + self.header_height + 1

    -- 滚动条轨道
    for y = bar_y, bar_y + self.visible_rows - 1 do
        self:_draw_text("│", self.x + self.width - 1, y, 1)
    end

    -- 滚动条滑块
    local slider_size = math.max(1, math.floor(self.visible_rows * self.visible_rows / #self.rows))
    local slider_pos = math.floor((self.scroll_y / #self.rows) * (self.visible_rows - slider_size))

    for i = 0, slider_size - 1 do
        self:_draw_text("█", self.x + self.width - 1, bar_y + slider_pos + i, 1)
    end
end

-- ============================================
-- 输入处理
-- ============================================

function Table:handle_input(ch, key)
    if key == "up" or key == "k" then
        if self.selected_row > 1 then
            self.selected_row = self.selected_row - 1
            self:_ensure_visible()
            self:_trigger_select()
        end
        return true
    elseif key == "down" or key == "j" then
        if self.selected_row < #self.rows then
            self.selected_row = self.selected_row + 1
            self:_ensure_visible()
            self:_trigger_select()
        end
        return true
    elseif key == "pageup" then
        self.selected_row = math.max(1, self.selected_row - self.visible_rows)
        self.scroll_y = math.max(0, self.scroll_y - self.visible_rows)
        self:_trigger_select()
        return true
    elseif key == "pagedown" then
        self.selected_row = math.min(#self.rows, self.selected_row + self.visible_rows)
        self.scroll_y = math.min(#self.rows - self.visible_rows, self.scroll_y + self.visible_rows)
        self:_trigger_select()
        return true
    elseif key == "home" then
        self.selected_row = 1
        self.scroll_y = 0
        self:_trigger_select()
        return true
    elseif key == "end" then
        self.selected_row = #self.rows
        self.scroll_y = math.max(0, #self.rows - self.visible_rows)
        self:_trigger_select()
        return true
    elseif key == "enter" or key == " " then
        self:_trigger_activate()
        return true
    end

    return false
end

function Table:_ensure_visible()
    if self.selected_row <= self.scroll_y then
        self.scroll_y = math.max(0, self.selected_row - 1)
    elseif self.selected_row > self.scroll_y + self.visible_rows then
        self.scroll_y = self.selected_row - self.visible_rows
    end
end

function Table:_trigger_select()
    if self.on_row_select and self.selected_row > 0 then
        self.on_row_select(self.rows[self.selected_row], self.selected_row)
    end
end

function Table:_trigger_activate()
    if self.on_row_activate and self.selected_row > 0 then
        self.on_row_activate(self.rows[self.selected_row], self.selected_row)
    end
end

-- ============================================
-- 方法
-- ============================================

function Table:set_columns(columns)
    self.columns = columns
end

function Table:set_rows(rows)
    self.rows = rows or {}
    self.selected_row = math.min(self.selected_row, #self.rows)
    self.scroll_y = math.max(0, math.min(self.scroll_y, #self.rows - self.visible_rows))
end

function Table:add_row(row)
    table.insert(self.rows, row)
end

function Table:remove_row(index)
    if index >= 1 and index <= #self.rows then
        table.remove(self.rows, index)
        if self.selected_row > #self.rows then
            self.selected_row = #self.rows
        end
    end
end

function Table:get_selected_row()
    return self.rows[self.selected_row]
end

function Table:get_selected_index()
    return self.selected_row
end

function Table:select_row(index)
    if index >= 1 and index <= #self.rows then
        self.selected_row = index
        self:_ensure_visible()
        self:_trigger_select()
    end
end

function Table:clear()
    self.rows = {}
    self.selected_row = 0
    self.scroll_y = 0
end

function Table:sort_by(col_key, order)
    table.sort(self.rows, function(a, b)
        local va = a[col_key]
        local vb = b[col_key]

        if order == "desc" then
            return va > vb
        else
            return va < vb
        end
    end)
end

-- ============================================
-- 绘制工具
-- ============================================

function Table:_draw_text(text, x, y, width)
    print(string.format("Table._draw_text: %s at (%d,%d)", text, x, y))
end

function Table:_draw_box(x, y, width, height, bg)
    -- 可被 Screen 重写
end

return _M
