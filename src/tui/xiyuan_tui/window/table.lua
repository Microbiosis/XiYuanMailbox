--[[
  xiyuan_tui/window/table.lua - TUI 表格窗口

  提供可排序、可选择的表格组件
]]

local xiyuan_tui_table = {
    version = "2.0.0",
}

local Table = {}
Table.__index = Table

-- 创建表格
function xiyuan_tui_table.new(config)
    local self = setmetatable({}, Table)

    self.columns = config.columns or {}  -- { name, width, align, sortable }
    self.rows = config.rows or {}
    self.width = config.width or 80
    self.height = config.height or 20
    self.x = config.x or 0
    self.y = config.y or 0
    self.focused = config.focused or false
    self.visible_start_row = 1
    self.visible_start_col = 1
    self.current_row = 1
    self.current_col = 1
    self.sort_column = nil
    self.sort_desc = false
    self.selected_rows = {}
    self.show_header = config.show_header ~= false
    self.show_borders = config.show_borders ~= false
    self.row_height = 1
    self.selectable = config.selectable ~= false
    self.on_select = config.on_select
    self.on_sort = config.on_sort

    return self
end

-- 渲染表格
function Table:render(screen, offset_x, offset_y)
    offset_x = offset_x or 0
    offset_y = offset_y or 0
    local x, y = self.x + offset_x, self.y + offset_y

    local visible_rows = self.height
    local header_height = self.show_header and 1 or 0

    -- 上边框
    if self.show_borders then
        local header_line = "┌"
        for i, col in ipairs(self.columns) do
            local w = self:_get_col_width(i)
            header_line = header_line .. string.rep("─", w)
            if i < #self.columns then
                header_line = header_line .. "┬"
            end
        end
        header_line = header_line .. "┐"
        screen:set(x, y, header_line)
    end

    -- 表头
    if self.show_header then
        local row_y = y + 1
        local cell_x = x + 1
        for i = self.visible_start_col, #self.columns do
            local col = self.columns[i]
            local w = self:_get_col_width(i - self.visible_start_col + 1)

            -- 排序指示器
            local indicator = "  "
            if self.sort_column == i then
                indicator = self.sort_desc and " ▼" or " ▲"
            end

            local header_text = col.name .. indicator
            header_text = self:_pad_text(header_text, w)

            -- 当前列高亮
            local prefix = ""
            if i == self.current_col and self.focused then
                prefix = ">"
            end

            screen:set(cell_x, row_y, prefix .. header_text)
            cell_x = cell_x + w + 1

            if cell_x > x + self.width - 1 then
                break
            end
        end
    end

    -- 分隔线
    if self.show_borders and self.show_header then
        local sep_y = y + header_height + 1
        local sep_line = "├"
        for i, col in ipairs(self.columns) do
            local w = self:_get_col_width(i)
            sep_line = sep_line .. string.rep("─", w)
            if i < #self.columns then
                sep_line = sep_line .. "┼"
            end
        end
        sep_line = sep_line .. "┤"
        screen:set(x, sep_y, sep_line)
    end

    -- 数据行
    local data_start_y = y + header_height + (self.show_borders and 1 or 0) + 1
    local visible_count = visible_rows - header_height - (self.show_borders and 2 or 0)

    for row_idx = self.visible_start_row, math.min(#self.rows, self.visible_start_row + visible_count - 1) do
        local row_y = data_start_y + (row_idx - self.visible_start_row) * self.row_height
        local cell_x = x + 1
        local row = self.rows[row_idx]

        -- 行边框
        if self.show_borders then
            screen:set(x, row_y, "│")
            screen:set(x + self.width - 1, row_y, "│")
        end

        -- 单元格
        for col_idx = self.visible_start_col, #self.columns do
            local col = self.columns[col_idx]
            local w = self:_get_col_width(col_idx - self.visible_start_col + 1)
            local cell_idx = col_idx - self.visible_start_col + 1

            local value = row[col_idx] or ""
            value = self:_format_cell(value, col)
            value = self:_pad_text(value, w, col.align)

            -- 行选择高亮
            local prefix = ""
            if self.selectable and self.selected_rows[row_idx] then
                prefix = "◉"
            elseif row_idx == self.current_row and self.focused then
                prefix = ">"
            end

            if #prefix > 0 then
                screen:set(cell_x, row_y, prefix .. value:sub(2))
            else
                screen:set(cell_x, row_y, value)
            end

            cell_x = cell_x + w + 1

            if cell_x > x + self.width - 2 then
                break
            end
        end
    end

    -- 下边框
    if self.show_borders then
        local bottom_y = data_start_y + visible_count
        local bottom_line = "└"
        for i, col in ipairs(self.columns) do
            local w = self:_get_col_width(i)
            bottom_line = bottom_line .. string.rep("─", w)
            if i < #self.columns then
                bottom_line = bottom_line .. "┴"
            end
        end
        bottom_line = bottom_line .. "┘"
        screen:set(x, bottom_y, bottom_line)
    end

    -- 滚动条
    if #self.rows > visible_count then
        local vbar_height = visible_count
        local vbar_pos = math.floor((self.visible_start_row - 1) / (#self.rows - visible_count) * (vbar_height - 1)) + 1
        screen:set(x + self.width - 1, data_start_y + vbar_pos - 1, "█")
    end

    -- 状态栏
    local status = string.format("行 %d/%d", self.current_row, #self.rows)
    if self.sort_column then
        status = status .. string.format(" | 排序: %s %s", self.columns[self.sort_column].name, self.sort_desc and "↓" or "↑")
    end
    screen:set(x + 1, y + self.height - 1, status)
end

-- 处理按键
function Table:handle_keypress(key)
    if key == "Up" or key == "k" then
        self:move_up()
        return true
    elseif key == "Down" or key == "j" then
        self:move_down()
        return true
    elseif key == "Left" or key == "h" then
        self:move_left()
        return true
    elseif key == "Right" or key == "l" then
        self:move_right()
        return true
    elseif key == "Home" then
        self:go_to_start()
        return true
    elseif key == "End" then
        self:go_to_end()
        return true
    elseif key == "PageUp" then
        self:page_up()
        return true
    elseif key == "PageDown" then
        self:page_down()
        return true
    elseif key == " " or key == "Enter" then
        if self.selectable then
            self:toggle_row_selection()
        end
        return true
    elseif key == "*" or key == "Ctrl-a" then
        if self.selectable then
            self:select_all_rows()
        end
        return true
    elseif key == "+" or key == "-" then
        if self:_can_sort() then
            self:toggle_sort(self.current_col)
        end
        return true
    end
    return false
end

-- 移动
function Table:move_up()
    if self.current_row > 1 then
        self.current_row = self.current_row - 1
        self:_adjust_visible()
        self:_trigger_select()
    end
end

function Table:move_down()
    if self.current_row < #self.rows then
        self.current_row = self.current_row + 1
        self:_adjust_visible()
        self:_trigger_select()
    end
end

function Table:move_left()
    if self.current_col > 1 then
        self.current_col = self.current_col - 1
        self:_adjust_col_visible()
    end
end

function Table:move_right()
    if self.current_col < #self.columns then
        self.current_col = self.current_col + 1
        self:_adjust_col_visible()
    end
end

function Table:page_up()
    local visible_count = self.height - 4
    self.current_row = math.max(1, self.current_row - visible_count)
    self.visible_start_row = math.max(1, self.visible_start_row - visible_count)
    self:_trigger_select()
end

function Table:page_down()
    local visible_count = self.height - 4
    self.current_row = math.min(#self.rows, self.current_row + visible_count)
    self.visible_start_row = math.min(self.visible_start_row + visible_count, #self.rows)
    self:_trigger_select()
end

function Table:go_to_start()
    self.current_row = 1
    self.visible_start_row = 1
    self:_trigger_select()
end

function Table:go_to_end()
    self.current_row = #self.rows
    self.visible_start_row = math.max(1, #self.rows - self.height + 5)
    self:_trigger_select()
end

-- 排序
function Table:toggle_sort(col)
    if not self.columns[col].sortable then
        return
    end

    if self.sort_column == col then
        self.sort_desc = not self.sort_desc
    else
        self.sort_column = col
        self.sort_desc = false
    end

    -- 执行排序
    table.sort(self.rows, function(a, b)
        local va, vb = a[col], b[col]
        if self.sort_desc then
            return tostring(va) > tostring(vb)
        else
            return tostring(va) < tostring(vb)
        end
    end)

    if self.on_sort then
        self.on_sort(self.sort_column, self.sort_desc)
    end
end

function Table:_can_sort()
    return self.columns[self.current_col] and self.columns[self.current_col].sortable
end

-- 选择
function Table:toggle_row_selection()
    self.selected_rows[self.current_row] = not self.selected_rows[self.current_row]
    self:_trigger_select()
end

function Table:select_all_rows()
    local all_selected = true
    for _ in pairs(self.selected_rows) do
        all_selected = false
        break
    end

    if all_selected then
        self.selected_rows = {}
    else
        for i = 1, #self.rows do
            self.selected_rows[i] = true
        end
    end
end

-- 辅助方法
function Table:_get_col_width(display_idx)
    local col = self.columns[self.visible_start_col + display_idx - 1]
    if col and col.width then
        return col.width
    end
    return 15
end

function Table:_pad_text(text, width, align)
    text = tostring(text)
    if #text > width then
        return text:sub(1, width - 1) .. "…"
    end

    local padding = width - #text
    if align == "right" then
        return string.rep(" ", padding) .. text
    elseif align == "center" then
        local left = math.floor(padding / 2)
        return string.rep(" ", left) .. text .. string.rep(" ", padding - left)
    else
        return text .. string.rep(" ", padding)
    end
end

function Table:_format_cell(value, column)
    if column.formatter then
        return column.formatter(value)
    end
    return value
end

function Table:_adjust_visible()
    local visible_count = self.height - 4
    if self.current_row < self.visible_start_row then
        self.visible_start_row = self.current_row
    elseif self.current_row > self.visible_start_row + visible_count - 1 then
        self.visible_start_row = self.current_row - visible_count + 1
    end
end

function Table:_adjust_col_visible()
    -- 列可见性调整（简化）
end

function Table:_trigger_select()
    if self.on_select then
        self.on_select(self.current_row, self.rows[self.current_row], self.selected_rows)
    end
end

-- 数据操作
function Table:set_data(rows)
    self.rows = rows
    self.current_row = 1
    self.visible_start_row = 1
    self.selected_rows = {}
end

function Table:get_row(index)
    return self.rows[index]
end

function Table:get_selected_rows()
    local result = {}
    for i, selected in pairs(self.selected_rows) do
        if selected then
            table.insert(result, self.rows[i])
        end
    end
    return result
end

return xiyuan_tui_table
