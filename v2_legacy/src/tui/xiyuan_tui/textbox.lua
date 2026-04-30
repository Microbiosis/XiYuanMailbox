---
--- 汐源邮箱 TUI 组件 - 文本框
---

local xiyuan_tui_textbox = {}
local _M = xiyuan_tui_textbox

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_tui_style = require("tui.xiyuan_tui.style")
local xiyuan_tui_widget = require("tui.xiyuan_tui.widget")

-- ============================================
-- 文本框
-- ============================================

local TextBox = {}
TextBox.__index = TextBox

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, TextBox)

    self.text = options.text or ""
    self.placeholder = options.placeholder or ""
    self.password = options.password or false
    self.max_length = options.max_length or nil
    self.readonly = options.readonly or false
    self.multiline = options.multiline or false
    self.height = options.height or 1
    self.scroll_x = 0
    self.scroll_y = 0
    self.cursor_x = 1
    self.cursor_y = 1

    self:focusable(true)

    return self
end

function TextBox:on_draw()
    local width = self.content_width or 10
    local height = self.height or 1

    local display_text
    if self.password then
        display_text = string.rep("*", #self.text)
    else
        display_text = self.text
    end

    if display_text == "" and self.placeholder then
        local ph = xiyuan_tui_style.Attribute.INVERT
        self:_draw_text(self.placeholder, 0, 0, width, ph)
    else
        self:_draw_text(display_text, self.scroll_x, 0, width, 0)
    end

    -- 光标
    if self.focused and not self.readonly then
        local cx = self.cursor_x - self.scroll_x
        if cx >= 0 and cx < width then
            self:_draw_cursor(cx, 0)
        end
    end
end

function TextBox:on_input(ch, key)
    if self.readonly then
        return false
    end

    if key == "backspace" then
        if self.cursor_x > 1 then
            local before = self.text:sub(1, self.cursor_x - 1)
            local after = self.text:sub(self.cursor_x + 1)
            self.text = before .. after
            self.cursor_x = self.cursor_x - 1
            return true
        end
    elseif key == "delete" then
        if self.cursor_x <= #self.text then
            local before = self.text:sub(1, self.cursor_x - 1)
            local after = self.text:sub(self.cursor_x + 1)
            self.text = before .. after
            return true
        end
    elseif key == "left" then
        if self.cursor_x > 1 then
            self.cursor_x = self.cursor_x - 1
            self:_ensure_cursor_visible()
            return true
        end
    elseif key == "right" then
        if self.cursor_x < #self.text + 1 then
            self.cursor_x = self.cursor_x + 1
            self:_ensure_cursor_visible()
            return true
        end
    elseif key == "home" then
        self.cursor_x = 1
        self.scroll_x = 0
        return true
    elseif key == "end" then
        self.cursor_x = #self.text + 1
        self.scroll_x = math.max(0, self.cursor_x - (self.content_width or 10))
        return true
    elseif ch then
        local char = string.char(ch)
        if #char == 1 and char:match("%S") then
            if not self.max_length or #self.text < self.max_length then
                local before = self.text:sub(1, self.cursor_x - 1)
                local after = self.text:sub(self.cursor_x)
                self.text = before .. char .. after
                self.cursor_x = self.cursor_x + 1
                self:_ensure_cursor_visible()
                return true
            end
        end
    end

    return false
end

function TextBox:_ensure_cursor_visible()
    local width = self.content_width or 10
    if self.cursor_x <= self.scroll_x then
        self.scroll_x = math.max(0, self.cursor_x - 1)
    elseif self.cursor_x > self.scroll_x + width then
        self.scroll_x = self.cursor_x - width
    end
end

function TextBox:get_value()
    return self.text
end

function TextBox:set_value(text)
    self.text = text or ""
    self.cursor_x = #self.text + 1
    self.scroll_x = 0
end

return _M
