---
--- 汐源邮箱 TUI - 输入框组件
---

local xiyuan_tui_input = {}
local _M = xiyuan_tui_input

_M._VERSION = "2.0.0"

-- ============================================
-- 输入框组件
-- ============================================

local Input = {}
Input.__index = Input

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Input)

    -- 值
    self.value = options.value or ""
    self.placeholder = options.placeholder or ""

    -- 验证
    self.validator = options.validator or nil
    self.error = nil

    -- 类型
    self.password = options.password or false
    self.readonly = options.readonly or false
    self.multiline = options.multiline or false

    -- 限制
    self.max_length = options.max_length or nil
    self.min_length = options.min_length or 0

    -- 尺寸
    self.width = options.width or 20
    self.height = options.height or 1
    self.scroll_x = 0
    self.scroll_y = 0

    -- 光标
    self.cursor_x = #self.value + 1
    self.cursor_y = 1

    -- 位置
    self.x = options.x or 0
    self.y = options.y or 0

    -- 焦点
    self.focusable = options.focusable ~= false
    self._focused = false

    -- 样式
    self.colors = options.colors or {
        normal = {border = 59, bg = 0, fg = 250},
        focused = {border = 39, bg = 0, fg = 250},
        error = {border = 196, bg = 0, fg = 250},
        disabled = {border = 59, bg = 0, fg = 245},
    }
    self._state = "normal"

    -- 回调
    self.on_change = options.on_change
    self.on_submit = options.on_submit
    self.on_validate = options.on_validate

    return self
end

-- ============================================
-- 渲染
-- ============================================

function Input:render()
    -- 确定状态
    if self.readonly then
        self._state = "disabled"
    elseif self.error then
        self._state = "error"
    elseif self._focused then
        self._state = "focused"
    else
        self._state = "normal"
    end

    local colors = self.colors[self._state]

    -- 边框
    self:_draw_box(self.x, self.y, self.width, self.height, colors.border)

    -- 内容区域
    local content_x = self.x + 1
    local content_y = self.y
    local content_width = self.width - 2

    local display_value
    if self.password then
        display_value = string.rep("*", #self.value)
    else
        display_value = self.value
    end

    if display_value == "" then
        -- 占位符
        if self.placeholder ~= "" then
            self:_draw_text(self.placeholder, content_x, content_y, content_width, 0, colors.fg)
        end
    else
        -- 滚动处理
        local visible_text = self:_get_visible_text(display_value, content_width)
        self:_draw_text(visible_text, content_x, content_y, content_width)
    end

    -- 错误信息
    if self.error then
        local error_y = self.y + self.height
        self:_draw_text(self.error, self.x, error_y, self.width)
    end

    -- 光标
    if self._focused and not self.readonly then
        self:_draw_cursor()
    end
end

function Input:_get_visible_text(text, width)
    if #text <= width then
        self.scroll_x = 0
        return text
    end

    if self.scroll_x > #text - width then
        self.scroll_x = #text - width
    end

    return text:sub(self.scroll_x + 1, self.scroll_x + width)
end

function Input:_draw_cursor()
    local cx = self.cursor_x - self.scroll_x - 1
    if cx >= 0 and cx < self.width - 2 then
        self:_draw_char("_", self.x + 1 + cx, self.y, 7)  -- reverse
    end
end

-- ============================================
-- 输入处理
-- ============================================

function Input:handle_input(ch, key)
    if self.readonly then
        return false
    end

    if key == "backspace" then
        self:_delete_before_cursor()
        return true
    elseif key == "delete" then
        self:_delete_at_cursor()
        return true
    elseif key == "left" then
        self:_move_cursor(-1)
        return true
    elseif key == "right" then
        self:_move_cursor(1)
        return true
    elseif key == "home" then
        self.cursor_x = 1
        self.scroll_x = 0
        return true
    elseif key == "end" then
        self.cursor_x = #self.value + 1
        self.scroll_x = math.max(0, self.cursor_x - self.width + 2)
        return true
    elseif key == "enter" then
        if self.on_submit then
            self:_validate()
            if not self.error then
                self.on_submit(self.value)
            end
        end
        return true
    elseif ch then
        local char = string.char(ch)
        if #char == 1 and char:match("%S") then
            self:_insert_at_cursor(char)
            return true
        end
    end

    return false
end

function Input:_insert_at_cursor(char)
    if self.max_length and #self.value >= self.max_length then
        return
    end

    local before = self.value:sub(1, self.cursor_x - 1)
    local after = self.value:sub(self.cursor_x)
    self.value = before .. char .. after
    self.cursor_x = self.cursor_x + 1

    self:_ensure_cursor_visible()
    self:_trigger_change()
end

function Input:_delete_before_cursor()
    if self.cursor_x > 1 then
        local before = self.value:sub(1, self.cursor_x - 2)
        local after = self.value:sub(self.cursor_x)
        self.value = before .. after
        self.cursor_x = self.cursor_x - 1
        self:_trigger_change()
    end
end

function Input:_delete_at_cursor()
    if self.cursor_x <= #self.value then
        local before = self.value:sub(1, self.cursor_x - 1)
        local after = self.value:sub(self.cursor_x + 1)
        self.value = before .. after
        self:_trigger_change()
    end
end

function Input:_move_cursor(delta)
    local new_x = self.cursor_x + delta
    if new_x >= 1 and new_x <= #self.value + 1 then
        self.cursor_x = new_x
        self:_ensure_cursor_visible()
    end
end

function Input:_ensure_cursor_visible()
    if self.cursor_x <= self.scroll_x + 1 then
        self.scroll_x = math.max(0, self.cursor_x - 2)
    elseif self.cursor_x > self.scroll_x + self.width - 2 then
        self.scroll_x = self.cursor_x - self.width + 2
    end
end

function Input:_trigger_change()
    self.error = nil
    if self.on_change then
        self.on_change(self.value)
    end
end

function Input:_validate()
    self.error = nil

    if self.min_length and #self.value < self.min_length then
        self.error = string.format("至少需要 %d 个字符", self.min_length)
        return false
    end

    if self.validator then
        local ok, err = self.validator(self.value)
        if not ok then
            self.error = err or "输入无效"
            return false
        end
    end

    if self.on_validate then
        local ok, err = self.on_validate(self.value)
        if not ok then
            self.error = err or "验证失败"
            return false
        end
    end

    return true
end

-- ============================================
-- 方法
-- ============================================

function Input:set_value(value)
    self.value = value or ""
    self.cursor_x = #self.value + 1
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

function Input:focus()
    self._focused = true
end

function Input:blur()
    self._focused = false
end

function Input:is_focused()
    return self._focused
end

function Input:set_position(x, y)
    self.x = x
    self.y = y
end

function Input:set_size(width, height)
    self.width = width
    self.height = height
end

function Input:set_error(error)
    self.error = error
end

function Input:has_error()
    return self.error ~= nil
end

-- ============================================
-- 绘制工具
-- ============================================

function Input:_draw_text(text, x, y, width, attr, fg)
    print(string.format("Input._draw_text: %s at (%d,%d)", text, x, y))
end

function Input:_draw_box(x, y, width, height, border_color)
    -- 可被 Screen 重写
end

function Input:_draw_char(char, x, y, attr)
    -- 可被 Screen 重写
end

return _M
