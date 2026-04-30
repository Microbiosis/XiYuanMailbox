---
--- 汐源邮箱桌面组件 - 输入框
---

local xiyuan_desktop_input = {}
local _M = xiyuan_desktop_input

_M._VERSION = "2.0.0"

-- ============================================
-- 输入框
-- ============================================

local Input = {}
Input.__index = Input

function _M.create(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, Input)

    -- 值
    self.value = options.value or ""
    self.placeholder = options.placeholder or ""

    -- 类型
    self.type = options.type or "text"  -- text, password, number, email, url
    self.readonly = options.readonly or false
    self.multiline = options.multiline or false

    -- 验证
    self.validator = options.validator or nil
    self.error = options.error or nil

    -- 限制
    self.max_length = options.max_length or nil
    self.min_length = options.min_length or 0

    -- 光标
    self.cursor_pos = #self.value + 1
    self.selection_start = 0
    self.selection_end = 0

    -- 滚动（单行）
    self.scroll_x = 0

    -- 尺寸
    self.padding = options.padding or {x = 8, y = 4}
    self.min_width = options.min_width or 120
    self.min_height = options.multiline and (options.min_height or 80) or (options.min_height or 28)

    -- 样式
    self.colors = options.colors or {
        normal = {bg = 0x1E, fg = 0xFF, border = 0x3E, placeholder = 0x80},
        focused = {bg = 0x1E, fg = 0xFF, border = 0x27, placeholder = 0x80},
        readonly = {bg = 0x1A, fg = 0xA0, border = 0x3E, placeholder = 0x60},
        error = {bg = 0x1E, fg = 0xFF, border = 0xC4, placeholder = 0x80},
    }

    -- 边框
    self.border_radius = options.border_radius or 4

    -- 图标
    self.icon_left = options.icon_left or nil
    self.icon_right = options.icon_right or nil

    -- 清除按钮
    self.show_clear_button = options.show_clear_button or false

    -- 回调
    self.on_change = options.on_change
    self.on_validate = options.on_validate
    self.on_submit = options.on_submit

    -- 父类属性
    self.focusable = true

    return self
end

function Input:measure()
    if self.multiline then
        return self.min_width, self.min_height
    end

    local text_width = self:_measure_text(self.value .. " ")
    local width = text_width + self.padding.x * 2 + 20
    local height = (self.font_size or 14) + self.padding.y * 2 + 10

    return math.max(width, self.min_width),
           math.max(height, self.min_height)
end

function Input:_render_content()
    -- 获取状态颜色
    local colors = self:_get_colors()

    -- 背景
    self:_draw_rect(self._x, self._y, self._width, self._height, colors.bg)

    -- 边框
    self:_draw_rect_border(self._x, self._y, self._width, self._height, 1, colors.border)

    -- 内容区域
    local content_x = self._x + self.padding.x
    local content_y = self._y + self.padding.y
    local content_width = self._width - self.padding.x * 2
    local content_height = self._height - self.padding.y * 2

    -- 左侧图标
    if self.icon_left then
        self:_draw_text(self.icon_left, content_x, content_y + 2, colors.fg)
        content_x = content_x + 20
        content_width = content_width - 20
    end

    -- 绘制文本或占位符
    local display_text = self:_get_display_text()
    local text_x = content_x

    if self:_should_show_placeholder() then
        -- 占位符
        self:_draw_text(display_text, text_x, content_y + 2, colors.placeholder)
    else
        -- 文本
        if self.multiline then
            self:_render_multiline(display_text, content_x, content_y, content_width, content_height)
        else
            self:_render_single_line(display_text, content_x, content_y, content_width)
        end
    end

    -- 右侧图标/清除按钮
    if self.show_clear_button and self.value ~= "" and not self.readonly then
        local clear_x = self._x + self._width - 24
        self:_draw_text("×", clear_x, content_y + 2, colors.placeholder)
    elseif self.icon_right then
        self:_draw_text(self.icon_right, self._x + self._width - 24, content_y + 2, colors.placeholder)
    end

    -- 错误信息
    if self.error then
        local error_y = self._y + self._height + 4
        self:_draw_text(self.error, self._x, error_y, 0xC4)
    end
end

function Input:_render_single_line(text, x, y, max_width)
    -- 计算滚动偏移
    local text_width = self:_measure_text(text)
    if self.cursor_pos > #text + 1 then
        self.cursor_pos = #text + 1
    end

    local cursor_x = self:_measure_text(text:sub(1, self.cursor_pos - 1))

    -- 确保光标可见
    if cursor_x < self.scroll_x then
        self.scroll_x = math.max(0, cursor_x - 10)
    elseif cursor_x > self.scroll_x + max_width then
        self.scroll_x = cursor_x - max_width + 10
    end

    -- 计算可见文本
    local visible_text = self:_get_visible_text(text, max_width)
    self:_draw_text(visible_text, x - self.scroll_x, y + 2, 0xFF)

    -- 绘制选择
    if self.selection_start ~= self.selection_end then
        local sel_start_x = self:_measure_text(text:sub(1, math.min(self.selection_start, self.selection_end)))
        local sel_end_x = self:_measure_text(text:sub(1, math.max(self.selection_start, self.selection_end)))
        self:_draw_selection(x + sel_start_x - self.scroll_x, y, sel_end_x - sel_start_x, self.font_size or 14)
    end

    -- 绘制光标
    if self._focused and not self.readonly then
        local cursor_draw_x = x + cursor_x - self.scroll_x
        if cursor_draw_x >= x and cursor_draw_x < x + max_width then
            self:_draw_cursor(cursor_draw_x, y, self.font_size or 14)
        end
    end
end

function Input:_render_multiline(text, x, y, width, height)
    -- 换行处理
    local lines = self:_wrap_text(text, width)
    local line_height = self.font_size or 14

    for i, line in ipairs(lines) do
        local line_y = y + (i - 1) * line_height
        if line_y + line_height <= y + height then
            self:_draw_text(line, x, line_y + 2, 0xFF)
        end
    end

    -- 绘制光标（简化版）
    if self._focused and not self.readonly then
        local cursor_line = 1
        local chars_before = 0
        for i, line in ipairs(lines) do
            if chars_before + #line >= self.cursor_pos - 1 then
                cursor_line = i
                break
            end
            chars_before = chars_before + #line + 1
        end

        local cursor_x = self:_measure_text(text:sub(1, self.cursor_pos - 1):match("[^%n]*$"))
        self:_draw_cursor(x + cursor_x, y + (cursor_line - 1) * line_height, line_height)
    end
end

function Input:_get_display_text()
    if self:_should_show_placeholder() then
        return self.placeholder
    end

    if self.type == "password" then
        return string.rep("●", #self.value)
    end

    return self.value
end

function Input:_should_show_placeholder()
    return self.placeholder ~= "" and self.value == "" and not self._focused
end

function Input:_get_visible_text(text, max_width)
    local start_pos = 1
    local end_pos = #text

    -- 简单实现：从开头开始截断
    local current_width = 0
    for i = 1, #text do
        local char_width = self:_measure_text(text:sub(i, i))
        if current_width + char_width > max_width then
            end_pos = i - 1
            break
        end
        current_width = current_width + char_width
    end

    return text:sub(start_pos, end_pos)
end

function Input:_wrap_text(text, max_width)
    local lines = {}
    local current_line = ""

    for word in text:gmatch("[^%s]+") do
        local test_line = current_line == "" and word or current_line .. " " .. word
        if self:_measure_text(test_line) <= max_width then
            current_line = test_line
        else
            if current_line ~= "" then
                table.insert(lines, current_line)
            end
            current_line = word
        end
    end

    if current_line ~= "" then
        table.insert(lines, current_line)
    end

    return lines
end

function Input:_get_colors()
    if self.readonly then
        return self.colors.readonly
    elseif self.error then
        return self.colors.error
    elseif self._focused then
        return self.colors.focused
    else
        return self.colors.normal
    end
end

-- ============================================
-- 输入处理
-- ============================================

function Input:_on_key_press(event)
    if self.readonly then
        return false
    end

    local key = event.key

    if key == "backspace" then
        self:_delete_selection()
        if self.cursor_pos > 1 then
            local before = self.value:sub(1, self.cursor_pos - 2)
            local after = self.value:sub(self.cursor_pos)
            self.value = before .. after
            self.cursor_pos = self.cursor_pos - 1
        end
        self:_trigger_change()
        return true
    elseif key == "delete" then
        self:_delete_selection()
        if self.cursor_pos <= #self.value then
            local before = self.value:sub(1, self.cursor_pos - 1)
            local after = self.value:sub(self.cursor_pos + 1)
            self.value = before .. after
        end
        self:_trigger_change()
        return true
    elseif key == "left" then
        if self.cursor_pos > 1 then
            self.cursor_pos = self.cursor_pos - 1
        end
        return true
    elseif key == "right" then
        if self.cursor_pos <= #self.value then
            self.cursor_pos = self.cursor_pos + 1
        end
        return true
    elseif key == "home" then
        self.cursor_pos = 1
        return true
    elseif key == "end" then
        self.cursor_pos = #self.value + 1
        return true
    elseif key == "enter" and not self.multiline then
        if self.on_submit then
            self.on_submit(self, self.value)
        end
        return true
    elseif event.char then
        local char = string.char(event.char)
        if #char == 1 then
            self:_delete_selection()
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

function Input:_delete_selection()
    if self.selection_start ~= self.selection_end then
        local start = math.min(self.selection_start, self.selection_end)
        local end_pos = math.max(self.selection_start, self.selection_end)
        local before = self.value:sub(1, start - 1)
        local after = self.value:sub(end_pos)
        self.value = before .. after
        self.cursor_pos = start
        self.selection_start = 0
        self.selection_end = 0
    end
end

function Input:_trigger_change()
    if self.on_change then
        self.on_change(self, self.value)
    end
end

-- ============================================
-- 方法
-- ============================================

function Input:set_value(value)
    self.value = value or ""
    self.cursor_pos = #self.value + 1
    self.scroll_x = 0
    self.error = nil
    self:_trigger_change()
end

function Input:get_value()
    return self.value
end

function Input:clear()
    self:set_value("")
end

function Input:set_error(error)
    self.error = error
    self:invalidate()
end

function Input:clear_error()
    self.error = nil
    self:invalidate()
end

function Input:select_all()
    self.selection_start = 1
    self.selection_end = #self.value + 1
    self.cursor_pos = #self.value + 1
end

function Input:select(start, end_pos)
    self.selection_start = start
    self.selection_end = end_pos
end

function Input:get_selected_text()
    if self.selection_start == self.selection_end then
        return ""
    end
    return self.value:sub(
        math.min(self.selection_start, self.selection_end),
        math.max(self.selection_start, self.selection_end) - 1
    )
end

-- ============================================
-- 绘制工具
-- ============================================

function Input:_measure_text(text)
    return #text * 8
end

function Input:_draw_rect(x, y, w, h, color)
end

function Input:_draw_rect_border(x, y, w, h, bw, color)
end

function Input:_draw_text(text, x, y, color)
end

function Input:_draw_cursor(x, y, height)
end

function Input:_draw_selection(x, y, width, height)
end

return _M
