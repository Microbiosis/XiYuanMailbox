---
--- 汐源邮箱 TUI - 按钮组件
---

local xiyuan_tui_button = {}
local _M = xiyuan_tui_button

_M._VERSION = "2.0.0"

-- ============================================
-- 按钮状态
-- ============================================

_M.STATE = {
    NORMAL = "normal",
    HOVER = "hover",
    ACTIVE = "active",
    DISABLED = "disabled",
}

-- ============================================
-- 按钮组件
-- ============================================

local Button = {}
Button.__index = Button

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Button)

    -- 内容
    self.text = options.text or "Button"
    self.icon = options.icon or nil
    self.shortcut = options.shortcut or nil

    -- 状态
    self.state = _M.STATE.NORMAL
    self.enabled = options.enabled ~= false

    -- 样式
    self.style = options.style or {}
    self.colors = options.colors or {
        normal = {bg = 239, fg = 250},  -- gray1, white
        hover = {bg = 240, fg = 250},
        active = {bg = 39, fg = 250},   -- xiyuan_primary
        disabled = {bg = 236, fg = 245},
    }

    -- 尺寸
    self.width = options.width or nil  -- nil = 自动
    self.height = options.height or 1

    -- 位置
    self.x = options.x or 0
    self.y = options.y or 0

    -- 焦点
    self.focusable = options.focusable ~= false
    self._focused = false

    -- 回调
    self.on_click = options.on_click

    return self
end

-- ============================================
-- 渲染
-- ============================================

function Button:render()
    if not self.enabled and self.state ~= _M.STATE.DISABLED then
        self.state = _M.STATE.DISABLED
    end

    local text = self:_build_text()
    local width = self.width or (#text + 4)
    local x = self.x
    local y = self.y

    -- 背景
    local bg = self.colors[self.state] and self.colors[self.state].bg or 239
    self:_draw_box(x, y, width, self.height, 0)

    -- 文字
    local fg = self.colors[self.state] and self.colors[self.state].fg or 250
    local display_text = " " .. text .. " "
    local text_x = x + math.floor((width - #display_text) / 2)
    self:_draw_text(display_text, text_x, y, #display_text)
end

function Button:_build_text()
    local parts = {}

    if self.icon then
        table.insert(parts, self.icon)
    end

    table.insert(parts, self.text)

    if self.shortcut and self._focused then
        table.insert(parts, string.format(" [%s]", self.shortcut))
    end

    return table.concat(parts, " ")
end

-- ============================================
-- 输入处理
-- ============================================

function Button:handle_input(ch, key)
    if not self.enabled then
        return false
    end

    if key == "enter" or key == " " then
        if self.on_click then
            self.on_click(self)
        end
        return true
    end

    return false
end

function Button:focus()
    self._focused = true
end

function Button:blur()
    self._focused = false
    self.state = _M.STATE.NORMAL
end

-- ============================================
-- 方法
-- ============================================

function Button:set_text(text)
    self.text = text
end

function Button:get_text()
    return self.text
end

function Button:set_enabled(enabled)
    self.enabled = enabled
    if not enabled then
        self.state = _M.STATE.DISABLED
    end
end

function Button:is_enabled()
    return self.enabled
end

function Button:set_position(x, y)
    self.x = x
    self.y = y
end

function Button:set_size(width, height)
    self.width = width
    self.height = height
end

-- ============================================
-- 绘制工具（需要外部实现）
-- ============================================

function Button:_draw_text(text, x, y, width, attr)
    print(string.format("Button._draw_text: %s at (%d,%d)", text, x, y))
end

function Button:_draw_box(x, y, width, height, attr)
    -- 可被 Screen 重写
end

return _M
