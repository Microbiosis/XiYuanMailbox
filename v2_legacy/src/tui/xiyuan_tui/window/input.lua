--[[
  xiyuan_tui/window/input.lua - TUI 输入窗口

  提供文本输入、搜索框等输入组件
]]

local xiyuan_tui_input = {
    version = "2.0.0",
}

-- 输入框类型
local INPUT_TYPES = {
    TEXT = "text",
    PASSWORD = "password",
    SEARCH = "search",
    NUMBER = "number",
    EMAIL = "email",
}

local Input = {}
Input.__index = Input

-- 创建输入框
function xiyuan_tui_input.new(config)
    local self = setmetatable({}, Input)

    self.type = config.type or INPUT_TYPES.TEXT
    self.placeholder = config.placeholder or ""
    self.value = config.value or ""
    self.max_length = config.max_length or 255
    self.width = config.width or 20
    self.height = 1
    self.x = config.x or 0
    self.y = config.y or 0
    self.enabled = config.enabled ~= false
    self.focused = config.focused or false
    self.readonly = config.readonly or false
    self.on_change = config.on_change
    self.on_submit = config.on_submit
    self.on_validate = config.on_validate
    self.cursor_pos = #self.value + 1
    self.scroll_offset = 0

    return self
end

-- 渲染输入框
function Input:render(screen, offset_x, offset_y)
    offset_x = offset_x or 0
    offset_y = offset_y or 0
    local x, y = self.x + offset_x, self.y + offset_y

    -- 计算可见区域
    local visible_width = self.width - 2
    local display_value = self:_get_display_value()
    local visible_text = display_value:sub(self.scroll_offset + 1, self.scroll_offset + visible_width)

    -- 背景
    local bg_char = self.enabled and (self.focused and "█" or "░") or "▒"
    local bg = string.rep(bg_char, visible_width)
    screen:set(x, y, "[" .. bg .. "]")

    -- 占位符
    if #visible_text == 0 and #self.value == 0 and #self.placeholder > 0 then
        screen:set(x + 1, y, self.placeholder:sub(1, visible_width))
    else
        screen:set(x + 1, y, visible_text)
    end

    -- 光标
    if self.focused and self.enabled then
        local cursor_x = self.cursor_pos - self.scroll_offset
        if cursor_x >= 1 and cursor_x <= visible_width then
            screen:set(x + cursor_x, y, "|")
        end
    end

    -- 类型指示器
    if self.type == INPUT_TYPES.SEARCH then
        screen:set(x + 1, y, "🔍")
    elseif self.type == INPUT_TYPES.PASSWORD then
        screen:set(x + 1, y, string.rep("*", math.min(#visible_text, visible_width)))
    end

    -- 状态
    if not self.enabled then
        screen:set(x + self.width - 1, y, "⊘")
    elseif self.focused then
        screen:set(x + self.width - 1, y, "⊙")
    end
end

-- 处理按键
function Input:handle_keypress(key)
    if not self.enabled or self.readonly then
        return false
    end

    -- 光标移动
    if key == "Left" or key == "Ctrl-b" then
        self.cursor_pos = math.max(1, self.cursor_pos - 1)
        self:_adjust_scroll()
        return true
    elseif key == "Right" or key == "Ctrl-f" then
        self.cursor_pos = math.min(#self.value + 1, self.cursor_pos + 1)
        self:_adjust_scroll()
        return true
    elseif key == "Home" or key == "Ctrl-a" then
        self.cursor_pos = 1
        self.scroll_offset = 0
        return true
    elseif key == "End" or key == "Ctrl-e" then
        self.cursor_pos = #self.value + 1
        self:_adjust_scroll()
        return true
    end

    -- 删除
    if key == "Backspace" then
        if self.cursor_pos > 1 then
            self.value = self.value:sub(1, self.cursor_pos - 2) .. self.value:sub(self.cursor_pos)
            self.cursor_pos = self.cursor_pos - 1
            self:_adjust_scroll()
            self:_trigger_change()
        end
        return true
    elseif key == "Delete" or key == "Ctrl-d" then
        if self.cursor_pos <= #self.value then
            self.value = self.value:sub(1, self.cursor_pos - 1) .. self.value:sub(self.cursor_pos + 1)
            self:_trigger_change()
        end
        return true
    elseif key == "Ctrl-k" then
        -- 删除到行尾
        if self.cursor_pos <= #self.value then
            self.value = self.value:sub(1, self.cursor_pos - 1)
            self:_trigger_change()
        end
        return true
    elseif key == "Ctrl-u" then
        -- 删除整行
        self.value = ""
        self.cursor_pos = 1
        self.scroll_offset = 0
        self:_trigger_change()
        return true
    end

    -- 输入字符
    if #key == 1 then
        -- 类型验证
        if self.type == INPUT_TYPES.NUMBER and not key:match("%d") then
            return false
        elseif self.type == INPUT_TYPES.EMAIL and not (key:match("[%w@%._%-]") or key == "@") then
            return false
        end

        if #self.value < self.max_length then
            self.value = self.value:sub(1, self.cursor_pos - 1) .. key .. self.value:sub(self.cursor_pos)
            self.cursor_pos = self.cursor_pos + 1
            self:_adjust_scroll()
            self:_trigger_change()
            return true
        end
    elseif key == "Enter" then
        if self:validate() then
            if self.on_submit then
                self.on_submit(self.value)
            end
            return true, self.value
        end
    end

    return false
end

-- 获取显示值
function Input:_get_display_value()
    if self.type == INPUT_TYPES.PASSWORD then
        return string.rep("*", #self.value)
    end
    return self.value
end

-- 调整滚动
function Input:_adjust_scroll()
    local visible_width = self.width - 4
    if self.cursor_pos - self.scroll_offset > visible_width then
        self.scroll_offset = self.cursor_pos - visible_width
    elseif self.cursor_pos <= self.scroll_offset then
        self.scroll_offset = self.cursor_pos - 1
    end
end

-- 触发变更事件
function Input:_trigger_change()
    if self.on_change then
        self.on_change(self.value)
    end
end

-- 验证输入
function Input:validate()
    if self.on_validate then
        return self.on_validate(self.value)
    end

    if self.type == INPUT_TYPES.EMAIL then
        return self.value:match("^[%w%._%-]+@[%w%._%-]+%.[%w]+$") ~= nil
    elseif self.type == INPUT_TYPES.NUMBER then
        return tonumber(self.value) ~= nil
    end

    return true
end

-- 设置焦点
function Input:set_focus(focused)
    self.focused = focused
end

-- 设置值
function Input:set_value(value)
    self.value = value or ""
    self.cursor_pos = math.min(#self.value + 1, self.max_length)
    self.scroll_offset = 0
    self:_adjust_scroll()
end

-- 获取值
function Input:get_value()
    return self.value
end

-- 清空
function Input:clear()
    self:set_value("")
end

xiyuan_tui_input.INPUT_TYPES = INPUT_TYPES

return xiyuan_tui_input
