--[[
  xiyuan_widget/input.lua - 输入框组件

  提供单行文本输入 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local Input = setmetatable({}, { __index = Widget })
Input.__index = Input

-- Input 类型
Input.TYPE = {
    TEXT = "text",
    PASSWORD = "password",
    NUMBER = "number",
    EMAIL = "email",
    URL = "url",
    SEARCH = "search",
    TEL = "tel",
}

-- 创建 Input 实例
function Input.new(options)
    local self = setmetatable(Widget.new(options), Input)

    options = options or {}

    -- 类型
    self.input_type = options.type or Input.TYPE.TEXT

    -- 值
    self.value = options.value or ""
    self.placeholder = options.placeholder or ""

    -- 约束
    self.max_length = options.max_length or nil
    self.min_value = options.min_value or nil
    self.max_value = options.max_value or nil

    -- 只读
    self.readonly = options.readonly or false

    -- 密码模式
    self.password_char = options.password_char or "*"

    -- 格式
    self.pattern = options.pattern or nil  -- 正则表达式
    self.validator = options.validator or nil  -- 自定义验证函数

    -- 光标
    self.cursor_position = #self.value
    self.selection_start = nil
    self.selection_end = nil

    -- 颜色
    self.colors = {
        background = options.background or "#ffffff",
        foreground = options.foreground or "#000000",
        placeholder = options.placeholder_color or "#888888",
        selection = options.selection_color or "#194d7e",
        cursor = options.cursor_color or "#000000",
    }

    -- 边框
    self.border_style = options.border_style or Widget.BORDER.SOLID

    -- 内边距
    self.padding = options.padding or { top = 4, right = 8, bottom = 4, left = 8 }

    -- 事件
    self.on_change_callback = options.on_change or nil
    self.on_validate_callback = options.on_validate or nil

    -- 可聚焦
    self.focusable = true

    -- 注册事件
    if self.on_change_callback then
        self:on("change", self.on_change_callback)
    end

    return self
end

-- 获取/设置值
function Input:get_value()
    return self.value
end

function Input:set_value(value)
    local old_value = self.value
    self.value = value or ""

    -- 限制长度
    if self.max_length and #self.value > self.max_length then
        self.value = self.value:sub(1, self.max_length)
    end

    -- 调整光标位置
    if self.cursor_position > #self.value then
        self.cursor_position = #self.value
    end

    -- 触发变化事件
    if self.value ~= old_value then
        self:emit("change", self.value, old_value)
    end

    self:invalidate()
end

-- 获取占位符文本
function Input:get_placeholder()
    return self.placeholder
end

function Input:set_placeholder(placeholder)
    self.placeholder = placeholder
    self:invalidate()
end

-- 获取显示文本
function Input:get_display_text()
    if self.input_type == Input.TYPE.PASSWORD then
        return string.rep(self.password_char, #self.value)
    end
    return self.value
end

-- 光标操作
function Input:set_cursor_position(pos)
    pos = math.max(0, math.min(#self.value, pos))
    self.cursor_position = pos
    self.selection_start = nil
    self.selection_end = nil
    self:invalidate()
end

function Input:get_cursor_position()
    return self.cursor_position
end

function Input:move_cursor(offset)
    self:set_cursor_position(self.cursor_position + offset)
end

function Input:move_cursor_to_start()
    self:set_cursor_position(0)
end

function Input:move_cursor_to_end()
    self:set_cursor_position(#self.value)
end

-- 选中文本
function Input:select(start_pos, end_pos)
    self.selection_start = start_pos
    self.selection_end = end_pos
    self:invalidate()
end

function Input:select_all()
    if #self.value > 0 then
        self.selection_start = 1
        self.selection_end = #self.value
        self:invalidate()
    end
end

function Input:clear_selection()
    self.selection_start = nil
    self.selection_end = nil
    self:invalidate()
end

function Input:get_selection()
    if self.selection_start and self.selection_end then
        local start = math.min(self.selection_start, self.selection_end)
        local end_pos = math.max(self.selection_start, self.selection_end)
        return self.value:sub(start, end_pos)
    end
    return ""
end

-- 验证
function Input:validate()
    if self.pattern then
        local match = self.value:match(self.pattern)
        if not match then
            self:emit("validation_error", "Invalid format")
            return false
        end
    end

    if self.validator then
        local ok, err = self.validator(self.value)
        if not ok then
            self:emit("validation_error", err)
            return false
        end
    end

    if self.on_validate_callback then
        local ok, err = self.on_validate_callback(self.value)
        if not ok then
            self:emit("validation_error", err)
            return false
        end
    end

    return true
end

-- 获得焦点
function Input:on_focus()
    Widget.on_focus(self)
    self.cursor_blink = true
    self.cursor_visible = true
end

-- 失去焦点
function Input:on_blur()
    Widget.on_blur(self)
    self.cursor_visible = false
    self:validate()
end

-- 文本输入
function Input:on_text_input(text)
    if not self:is_enabled() then
        return false
    end

    -- 如果有选中文本，先删除
    if self.selection_start and self.selection_end then
        self:_delete_selection()
    end

    -- 插入文本
    local pos = self.cursor_position
    self.value = self.value:sub(1, pos) .. text .. self.value:sub(pos + 1)
    self.cursor_position = pos + #text

    -- 限制长度
    if self.max_length and #self.value > self.max_length then
        self.value = self.value:sub(1, self.max_length)
        self.cursor_position = math.min(self.cursor_position, self.max_length)
    end

    self:emit("change", self.value)
    self:invalidate()
    return true
end

-- 键盘按下
function Input:on_key_down(key, modifiers)
    if not self:is_enabled() then
        return false
    end

    local handled = true

    if key == "left" then
        if modifiers.ctrl then
            -- 移动到单词开头
            self:move_cursor_to_word_start()
        else
            self:move_cursor(-1)
        end
    elseif key == "right" then
        if modifiers.ctrl then
            -- 移动到单词结尾
            self:move_cursor_to_word_end()
        else
            self:move_cursor(1)
        end
    elseif key == "home" then
        self:move_cursor_to_start()
    elseif key == "end" then
        self:move_cursor_to_end()
    elseif key == "backspace" then
        self:_handle_backspace()
    elseif key == "delete" then
        self:_handle_delete()
    elseif key == "a" and modifiers.ctrl then
        self:select_all()
    elseif key == "x" and modifiers.ctrl then
        -- 复制到剪贴板
        self:emit("copy", self:get_selection())
        self:_delete_selection()
    elseif key == "v" and modifiers.ctrl then
        -- 从剪贴板粘贴
        self:emit("paste")
    elseif key == "enter" then
        self:emit("submit", self.value)
    else
        handled = false
    end

    if handled then
        return true
    end

    return Widget.on_key_down(self, key, modifiers)
end

-- 移动光标到单词开头
function Input:move_cursor_to_word_start()
    local pos = self.cursor_position
    while pos > 1 and self.value:sub(pos - 1, pos - 1):match("%s") do
        pos = pos - 1
    end
    while pos > 1 and not self.value:sub(pos - 1, pos - 1):match("%s") do
        pos = pos - 1
    end
    self:set_cursor_position(pos)
end

-- 移动光标到单词结尾
function Input:move_cursor_to_word_end()
    local pos = self.cursor_position
    while pos < #self.value and not self.value:sub(pos + 1, pos + 1):match("%s") do
        pos = pos + 1
    end
    while pos < #self.value and self.value:sub(pos + 1, pos + 1):match("%s") do
        pos = pos + 1
    end
    self:set_cursor_position(pos)
end

-- 处理退格
function Input:_handle_backspace()
    if self.selection_start and self.selection_end then
        self:_delete_selection()
    elseif self.cursor_position > 0 then
        local pos = self.cursor_position
        self.value = self.value:sub(1, pos - 1) .. self.value:sub(pos + 1)
        self.cursor_position = pos - 1
        self:emit("change", self.value)
        self:invalidate()
    end
end

-- 处理删除
function Input:_handle_delete()
    if self.selection_start and self.selection_end then
        self:_delete_selection()
    elseif self.cursor_position < #self.value then
        local pos = self.cursor_position
        self.value = self.value:sub(1, pos) .. self.value:sub(pos + 2)
        self:emit("change", self.value)
        self:invalidate()
    end
end

-- 删除选中文本
function Input:_delete_selection()
    if not (self.selection_start and self.selection_end) then
        return
    end

    local start = math.min(self.selection_start, self.selection_end)
    local end_pos = math.max(self.selection_start, self.selection_end)

    self.value = self.value:sub(1, start - 1) .. self.value:sub(end_pos + 1)
    self.cursor_position = start - 1
    self.selection_start = nil
    self.selection_end = nil

    self:emit("change", self.value)
    self:invalidate()
end

-- 鼠标点击
function Input:on_single_click(x, y, button)
    if button == 1 then
        -- 计算点击位置对应的字符位置
        local text_x = x - self.x - self.padding.left
        local char_width = math.floor(self.font_size or 14 * 0.6)
        local char_pos = math.floor(text_x / char_width) + 1

        self:set_cursor_position(math.min(char_pos, #self.value))
        self:emit("click", x, y)
        return true
    end
    return false
end

-- 鼠标移动 (选择文本)
function Input:on_mouse_move(x, y, button)
    if button == 1 and self.state == Widget.STATE.PRESSED then
        local text_x = x - self.x - self.padding.left
        local char_width = math.floor(self.font_size or 14 * 0.6)
        local char_pos = math.floor(text_x / char_width) + 1
        char_pos = math.max(0, math.min(#self.value, char_pos))

        if not self.selection_start then
            self.selection_start = self.cursor_position
        end
        self.selection_end = char_pos
        self:invalidate()
        return true
    end
    return false
end

-- 鼠标按下
function Input:on_mouse_down(x, y, button)
    if button == 1 and self:is_enabled() then
        self.state = Widget.STATE.PRESSED
        self:on_single_click(x, y, button)
        return true
    end
    return false
end

-- 鼠标释放
function Input:on_mouse_up(x, y, button)
    if self.state == Widget.STATE.PRESSED then
        self.state = Widget.STATE.NORMAL
    end
    return false
end

-- 获取首选尺寸
function Input:get_preferred_size()
    local height = 30
    local width = math.max(#self.value, #self.placeholder) * 10 + 20

    return {
        width = width,
        height = height,
    }
end

-- 渲染自身
function Input:_render_self(context)
    local display_text = self:get_display_text()

    -- 绘制背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 绘制边框
    local border_color = self:is_focused() and "#194d7e" or "#a0a0a0"
    context:draw_rect(0, 0, self.width, self.height, border_color)

    -- 绘制文本
    local text_x = self.padding.left
    local text_y = math.floor((self.height - (self.font_size or 14)) / 2)

    if #display_text == 0 and #self.placeholder > 0 then
        -- 绘制占位符
        context:draw_text(text_x, text_y, self.placeholder, self.colors.placeholder)
    else
        context:draw_text(text_x, text_y, display_text, self.colors.foreground)
    end

    -- 绘制光标
    if self.cursor_visible and self:is_focused() then
        local cursor_x = text_x + self.cursor_position * math.floor((self.font_size or 14) * 0.6)
        context:draw_line(cursor_x, text_y, cursor_x, text_y + (self.font_size or 14), self.colors.cursor)
    end

    -- 绘制选中
    if self.selection_start and self.selection_end then
        local start = math.min(self.selection_start, self.selection_end)
        local end_pos = math.max(self.selection_start, self.selection_end)

        local sel_x = text_x + (start - 1) * math.floor((self.font_size or 14) * 0.6)
        local sel_width = (end_pos - start + 1) * math.floor((self.font_size or 14) * 0.6)
        local sel_height = self.font_size or 14

        context:fill_rect(sel_x, text_y, sel_width, sel_height, self.colors.selection)
    end
end

-- 获取组件类型
function Input:get_type()
    return "input"
end

return Input
