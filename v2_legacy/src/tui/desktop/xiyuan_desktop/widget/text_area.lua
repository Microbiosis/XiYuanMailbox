---
--- 汐源邮箱桌面组件 - 文本区域
---

local xiyuan_desktop_text_area = {}
local _M = xiyuan_desktop_text_area

_M._VERSION = "2.0.0"

-- ============================================
-- 文本区域
-- ============================================

local TextArea = {}
TextArea.__index = TextArea

function _M.create(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, Input)

    -- 内容
    self.value = options.value or ""
    self.placeholder = options.placeholder or ""

    -- 只读
    self.readonly = options.readonly or false

    -- 换行
    self.word_wrap = options.word_wrap ~= false
    self.wrap_width = options.wrap_width or 80

    -- 行号
    self.show_line_numbers = options.show_line_numbers or false
    self.line_number_width = options.line_number_width or 50

    -- 行高
    self.line_height = options.line_height or 20
    self.tab_width = options.tab_width or 4

    -- 滚动
    self.scroll_x = 0
    self.scroll_y = 0

    -- 尺寸
    self.padding = options.padding or {x = 8, y = 8}
    self.min_width = options.min_width or 200
    self.min_height = options.min_height or 100

    -- 样式
    self.colors = options.colors or {
        bg = 0x1E,
        fg = 0xFF,
        placeholder = 0x80,
        cursor = 0xFF,
        selection = 0x3E5C,
        line_number_bg = 0x1A,
        line_number_fg = 0x60,
        current_line_bg = 0x22,
        border = 0x3E,
    }

    -- 显示当前行
    self.highlight_current_line = options.highlight_current_line ~= false

    -- 回调
    self.on_change = options.on_change
    self.on_submit = options.on_submit

    -- 父类属性
    self.focusable = true
    self.multiline = true

    return self
end

function TextArea:measure()
    local lines = self:_get_lines()
    local height = #lines * self.line_height + self.padding.y * 2

    return math.max(self.min_width, 200),
           math.max(height, self.min_height)
end

function TextArea:_render_content()
    -- 获取颜色
    local colors = self.colors

    -- 背景
    self:_draw_rect(self._x, self._y, self._width, self._height, colors.bg)

    -- 边框
    self:_draw_rect_border(self._x, self._y, self._width, self._height, 1, colors.border)

    -- 内容区域
    local content_x = self._x + self.padding.x
    local content_y = self._y + self.padding.y
    local content_width = self._width - self.padding.x * 2
    local content_height = self._height - self.padding.y * 2

    -- 行号区域
    if self.show_line_numbers then
        self:_render_line_numbers(content_x, content_y, content_height)
        content_x = content_x + self.line_number_width
        content_width = content_width - self.line_number_width
    end

    -- 内容
    self:_render_text(content_x, content_y, content_width, content_height)

    -- 占位符
    if self.value == "" and self.placeholder ~= "" then
        self:_draw_text(self.placeholder, content_x, content_y, colors.placeholder)
    end
end

function TextArea:_render_line_numbers(x, y, height)
    local lines = self:_get_lines()
    local visible_start = math.floor(self.scroll_y / self.line_height) + 1
    local visible_end = math.min(#lines, visible_start + math.floor(height / self.line_height))

    -- 背景
    self:_draw_rect(x - self.padding.x, y - self.padding.y, self.line_number_width, self._height, self.colors.line_number_bg)

    -- 绘制行号
    for i = visible_start, visible_end do
        local line_y = y + (i - visible_start) * self.line_height

        -- 当前行高亮
        local current_line = self:_get_line_at_cursor()
        if self.highlight_current_line and i == current_line then
            self:_draw_rect(x - self.padding.x, line_y - self.padding.y, self.line_number_width + content_width, self.line_height, self.colors.current_line_bg)
        end

        local line_num = tostring(i)
        self:_draw_text(line_num, x - self.padding.x + self.line_number_width - #line_num * 8 - 8, line_y + 3, self.colors.line_number_fg)
    end
end

function TextArea:_render_text(x, y, width, height)
    local lines = self:_get_lines()
    local visible_lines = math.floor(height / self.line_height)
    local start_line = math.floor(self.scroll_y / self.line_height) + 1
    local end_line = math.min(#lines, start_line + visible_lines)

    for i = start_line, end_line do
        local line_y = y + (i - start_line) * self.line_height
        local line_text = lines[i] or ""

        -- Tab 展开
        line_text = line_text:gsub("\t", string.rep(" ", self.tab_width))

        -- 渲染行
        local visible_text = self:_get_visible_text(line_text, width)
        self:_draw_text(visible_text, x, line_y + 3, self.colors.fg)

        -- 渲染选择
        self:_render_line_selection(line_text, x, line_y, visible_text)
    end

    -- 渲染光标
    if self._focused and not self.readonly then
        local cursor_x, cursor_y = self:_get_cursor_position()
        if cursor_y >= y and cursor_y < y + height then
            self:_draw_cursor(cursor_x, cursor_y, self.line_height)
        end
    end
end

function TextArea:_render_line_selection(line, x, y, visible_text)
    -- 简化实现
end

function TextArea:_get_visible_text(text, max_width)
    local result = ""
    for i = 1, #text do
        local char = text:sub(i, i)
        local char_width = self:_measure_text(char)

        if self:_measure_text(result) + char_width > max_width then
            break
        end

        result = result .. char
    end
    return result
end

function TextArea:_get_lines()
    local lines = {}
    for line in self.value:gmatch("[^\n]*") do
        table.insert(lines, line)
    end
    return lines
end

function TextArea:_get_line_at_cursor()
    local text_before = self.value:sub(1, self.cursor_pos - 1)
    return #text_before:gmatch("[^\n]+")() or 1
end

function TextArea:_get_cursor_position()
    local text_before = self.value:sub(1, self.cursor_pos - 1)
    local lines = {}
    for line in text_before:gmatch("[^\n]+") do
        table.insert(lines, line)
    end

    local line = #lines
    local col = lines[line] and #lines[line] + 1 or 1

    local x = self._x + self.padding.x + (self.show_line_numbers and self.line_number_width or 0) + col * 8 - self.scroll_x
    local y = self._y + self.padding.y + (line - 1) * self.line_height - self.scroll_y

    return x, y
end

-- ============================================
-- 输入处理
-- ============================================

function TextArea:_on_key_press(event)
    if self.readonly then
        return false
    end

    local key = event.key

    if key == "backspace" then
        if self.cursor_pos > 1 then
            local before = self.value:sub(1, self.cursor_pos - 2)
            local after = self.value:sub(self.cursor_pos)
            self.value = before .. after
            self.cursor_pos = self.cursor_pos - 1
        end
        self:_trigger_change()
        return true
    elseif key == "delete" then
        if self.cursor_pos <= #self.value then
            local before = self.value:sub(1, self.cursor_pos - 1)
            local after = self.value:sub(self.cursor_pos + 1)
            self.value = before .. after
        end
        self:_trigger_change()
        return true
    elseif key == "enter" then
        local before = self.value:sub(1, self.cursor_pos - 1)
        local after = self.value:sub(self.cursor_pos)
        self.value = before .. "\n" .. after
        self.cursor_pos = self.cursor_pos + 1
        self:_trigger_change()
        return true
    elseif key == "tab" then
        local before = self.value:sub(1, self.cursor_pos - 1)
        local after = self.value:sub(self.cursor_pos)
        self.value = before .. string.rep(" ", self.tab_width) .. after
        self.cursor_pos = self.cursor_pos + self.tab_width
        self:_trigger_change()
        return true
    elseif event.char then
        local char = string.char(event.char)
        if #char == 1 then
            local before = self.value:sub(1, self.cursor_pos - 1)
            local after = self.value:sub(self.cursor_pos)
            self.value = before .. char .. after
            self.cursor_pos = self.cursor_pos + 1
            self:_trigger_change()
            return true
        end
    end

    return false
end

function TextArea:_trigger_change()
    if self.on_change then
        self.on_change(self, self.value)
    end
end

-- ============================================
-- 绘制工具
-- ============================================

function TextArea:_measure_text(text)
    return #text * 8
end

function TextArea:_draw_rect(x, y, w, h, color)
end

function TextArea:_draw_rect_border(x, y, w, h, bw, color)
end

function TextArea:_draw_text(text, x, y, color)
end

function TextArea:_draw_cursor(x, y, height)
end

return _M
