---
--- 汐源邮箱桌面组件 - 列表
---

local xiyuan_desktop_list = {}
local _M = xiyuan_desktop_list

_M._VERSION = "2.0.0"

-- ============================================
-- 列表组件
-- ============================================

local List = {}
List.__index = List

function _M.create(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, List)

    -- 列定义
    self.columns = options.columns or {
        {key = "text", title = "Text", width = 100},
    }

    -- 数据
    self.items = options.items or {}
    self.selected_index = 0
    self.hover_index = 0

    -- 多选
    self.multi_select = options.multi_select or false
    self.selected_indices = {}

    -- 行高
    self.row_height = options.row_height or 28
    self.header_height = options.header_height or 32

    -- 显示选项
    self.show_header = options.show_header ~= false
    self.show_row_numbers = options.show_row_numbers or false
    self.alternate_rows = options.alternate_rows ~= false

    -- 滚动
    self.scroll_y = 0
    self.visible_count = 0

    -- 排序
    self.sort_column = nil
    self.sort_order = "asc"

    -- 尺寸
    self.min_width = options.min_width or 200
    self.min_height = options.min_height or 100

    -- 样式
    self.colors = options.colors or {
        header_bg = 0x2E,
        header_fg = 0xFF,
        row_bg = 0x1E,
        row_alt_bg = 0x22,
        row_selected_bg = 0x27,
        row_selected_fg = 0xFF,
        row_hover_bg = 0x2A,
        border = 0x3E,
    }

    -- 回调
    self.on_select = options.on_select
    self.on_activate = options.on_activate
    self.on_context_menu = options.on_context_menu

    -- 父类属性
    self.focusable = true

    return self
end

function List:measure()
    local width = self.min_width
    for _, col in ipairs(self.columns) do
        width = width + (col.width or 100)
    end

    local height = self.show_header and self.header_height or 0
    height = height + #self.items * self.row_height

    return math.max(width, self.min_width),
           math.max(height, self.min_height)
end

function List:_render_content()
    local x = self._x
    local y = self._y

    -- 标题栏
    if self.show_header then
        self:_render_header(x, y)
        y = y + self.header_height
    end

    -- 计算可见行
    local content_height = self._height - (self.show_header and self.header_height or 0)
    self.visible_count = math.floor(content_height / self.row_height)

    -- 渲染可见行
    local start_index = self.scroll_y + 1
    local end_index = math.min(start_index + self.visible_count - 1, #self.items)

    for i = start_index, end_index do
        local row_y = y + (i - start_index) * self.row_height
        self:_render_row(self.items[i], i, x, row_y)
    end

    -- 边框
    self:_draw_rect_border(x, self._y, self._width, self._height, 1, self.colors.border)
end

function List:_render_header(x, y)
    local col_x = x

    -- 背景
    self:_draw_rect(x, y, self._width, self.header_height, self.colors.header_bg)

    for _, col in ipairs(self.columns) do
        local width = col.width or 100

        -- 列标题
        self:_draw_text(col.title or col.key, col_x + 4, y + 8, self.colors.header_fg)

        -- 排序指示器
        if self.sort_column == col.key then
            local arrow = self.sort_order == "asc" and " ▲" or " ▼"
            self:_draw_text(arrow, col_x + width - 16, y + 8, self.colors.header_fg)
        end

        -- 分隔线
        self:_draw_rect(col_x + width - 1, y, 1, self.header_height, self.colors.border)

        col_x = col_x + width
    end
end

function List:_render_row(item, index, x, y)
    local is_selected = self.selected_index == index
    local is_hover = self.hover_index == index

    -- 背景
    local bg_color = self.colors.row_bg
    if is_selected then
        bg_color = self.colors.row_selected_bg
    elseif is_hover then
        bg_color = self.colors.row_hover_bg
    elseif self.alternate_rows and index % 2 == 0 then
        bg_color = self.colors.row_alt_bg
    end

    self:_draw_rect(x + 1, y, self._width - 2, self.row_height, bg_color)

    -- 列内容
    local col_x = x

    for _, col in ipairs(self.columns) do
        local width = col.width or 100
        local value = item[col.key]

        if value ~= nil then
            local display_text = tostring(value)

            -- 格式化
            if col.formatter then
                display_text = col.formatter(value, item)
            end

            -- 截断
            if #display_text > width / 8 then
                display_text = display_text:sub(1, math.floor(width / 8) - 2) .. ".."
            end

            -- 颜色
            local text_color = is_selected and self.colors.row_selected_fg or 0xFF
            if col.color then
                text_color = col.color(value, item)
            end

            self:_draw_text(display_text, col_x + 4, y + (self.row_height - 14) / 2, text_color)
        end

        col_x = col_x + width
    end

    -- 分隔线
    self:_draw_rect(x, y + self.row_height - 1, self._width, 1, self.colors.border)
end

-- ============================================
-- 输入处理
-- ============================================

function List:_on_mouse_press(event)
    local row = self:_get_row_at(event.y)
    if row then
        if self.multi_select and event.button == "left" then
            -- Ctrl + 点击
            if event.modifiers and event.modifiers.ctrl then
                self.selected_indices[row] = not self.selected_indices[row]
            elseif event.modifiers and event.modifiers.shift then
                -- Shift + 点击范围选择
                local start = self.selected_index
                for i = math.min(start, row), math.max(start, row) do
                    self.selected_indices[i] = true
                end
            else
                self.selected_indices = {}
            end
        end

        self.selected_index = row

        if self.on_select then
            self.on_select(self, self.items[row], row)
        end
    end

    return true
end

function List:_on_mouse_release(event)
    if event.button == "right" then
        local row = self:_get_row_at(event.y)
        if row and self.on_context_menu then
            self.on_context_menu(self, self.items[row], row, event)
        end
    end

    return true
end

function List:_on_mouse_press(event)
    local row = self:_get_row_at(event.y)
    if row then
        self.selected_index = row
        self:hover_index(row)

        if self.on_select then
            self.on_select(self, self.items[row], row)
        end
    end
    return true
end

function List:_on_double_click(event)
    local row = self:_get_row_at(event.y)
    if row and self.on_activate then
        self.on_activate(self, self.items[row], row)
    end
    return true
end

function List:_on_key_press(event)
    local key = event.key

    if key == "up" or key == "k" then
        if self.selected_index > 1 then
            self.selected_index = self.selected_index - 1
            self:_ensure_visible()
            self:_trigger_select()
        end
        return true
    elseif key == "down" or key == "j" then
        if self.selected_index < #self.items then
            self.selected_index = self.selected_index + 1
            self:_ensure_visible()
            self:_trigger_select()
        end
        return true
    elseif key == "pageup" then
        self.selected_index = math.max(1, self.selected_index - self.visible_count)
        self.scroll_y = math.max(0, self.scroll_y - self.visible_count)
        self:_trigger_select()
        return true
    elseif key == "pagedown" then
        self.selected_index = math.min(#self.items, self.selected_index + self.visible_count)
        self.scroll_y = math.min(#self.items - self.visible_count, self.scroll_y + self.visible_count)
        self:_trigger_select()
        return true
    elseif key == "home" then
        self.selected_index = 1
        self.scroll_y = 0
        self:_trigger_select()
        return true
    elseif key == "end" then
        self.selected_index = #self.items
        self.scroll_y = math.max(0, #self.items - self.visible_count)
        self:_trigger_select()
        return true
    elseif key == "enter" or key == " " then
        if self.on_activate then
            self.on_activate(self, self.items[self.selected_index], self.selected_index)
        end
        return true
    end

    return false
end

function List:_on_hover(event)
    local row = self:_get_row_at(event.y)
    if row then
        self.hover_index = row
    end
    return false
end

function List:_get_row_at(y)
    if self.show_header then
        y = y - self.header_height
    end

    if y < 0 then return nil end

    local row = math.floor(y / self.row_height) + self.scroll_y + 1
    if row >= 1 and row <= #self.items then
        return row
    end

    return nil
end

function List:hover_index(index)
    self.hover_index = index
end

function List:_ensure_visible()
    if self.selected_index <= self.scroll_y then
        self.scroll_y = math.max(0, self.selected_index - 1)
    elseif self.selected_index > self.scroll_y + self.visible_count then
        self.scroll_y = self.selected_index - self.visible_count
    end
end

function List:_trigger_select()
    if self.selected_index > 0 and self.on_select then
        self.on_select(self, self.items[self.selected_index], self.selected_index)
    end
end

-- ============================================
-- 方法
-- ============================================

function List:set_items(items)
    self.items = items or {}
    self.selected_index = 0
    self.scroll_y = 0
    self.selected_indices = {}
end

function List:get_items()
    return self.items
end

function List:add_item(item)
    table.insert(self.items, item)
end

function List:remove_item(index)
    if index >= 1 and index <= #self.items then
        table.remove(self.items, index)
        if self.selected_index == index then
            self.selected_index = math.min(index, #self.items)
        end
    end
end

function List:get_selected_item()
    if self.selected_index > 0 then
        return self.items[self.selected_index]
    end
    return nil
end

function List:get_selected_index()
    return self.selected_index
end

function List:select(index)
    if index >= 1 and index <= #self.items then
        self.selected_index = index
        self:_ensure_visible()
        self:_trigger_select()
    end
end

function List:sort_by(column, order)
    self.sort_column = column
    self.sort_order = order or "asc"

    table.sort(self.items, function(a, b)
        local va = a[column]
        local vb = b[column]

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

function List:_draw_rect(x, y, w, h, color)
end

function List:_draw_rect_border(x, y, w, h, bw, color)
end

function List:_draw_text(text, x, y, color)
end

return _M
