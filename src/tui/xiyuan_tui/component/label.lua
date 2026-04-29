---
--- 汐源邮箱 TUI - 标签组件
---

local xiyuan_tui_label = {}
local _M = xiyuan_tui_label

_M._VERSION = "2.0.0"

-- ============================================
-- 文本对齐
-- ============================================

_M.ALIGN = {
    LEFT = "left",
    CENTER = "center",
    RIGHT = "right",
}

-- ============================================
-- 标签组件
-- ============================================

local Label = {}
Label.__index = Label

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Label)

    -- 内容
    self.text = options.text or ""
    self.lines = options.lines or {}  -- 多行文本

    -- 对齐
    self.align = options.align or _M.ALIGN.LEFT

    -- 省略
    self.ellipsis = options.ellipsis ~= false  -- 超长省略

    -- 颜色
    self.fg = options.fg or 250  -- white
    self.bg = options.bg or nil
    self.attr = options.attr or 0

    -- 样式预设
    self.style = options.style or "normal"  -- normal, title, muted, error, success

    -- 尺寸
    self.width = options.width or nil  -- nil = 自动
    self.height = options.height or 1

    -- 位置
    self.x = options.x or 0
    self.y = options.y or 0

    return self
end

-- ============================================
-- 样式预设
-- ============================================

_M.styles = {
    normal = {fg = 250, bg = nil, attr = 0},
    title = {fg = 39, bg = nil, attr = 1},      -- xiyuan_primary + bold
    muted = {fg = 245, bg = nil, attr = 0},     -- gray12
    error = {fg = 196, bg = nil, attr = 0},     -- red
    success = {fg = 82, bg = nil, attr = 0},    -- green
    warning = {fg = 226, bg = nil, attr = 0},   -- yellow
    link = {fg = 39, bg = nil, attr = 4},       -- blue + underline
}

-- ============================================
-- 渲染
-- ============================================

function Label:render()
    local text = self.text or ""
    local width = self.width or #text
    local display_text = text

    -- 应用样式预设
    if _M.styles[self.style] then
        local s = _M.styles[self.style]
        self.fg = s.fg
        self.bg = s.bg
        self.attr = s.attr
    end

    -- 省略
    if self.ellipsis and #text > width then
        display_text = text:sub(1, width - 1) .. "…"
    end

    -- 对齐
    local x = self.x
    if self.align == _M.ALIGN.CENTER then
        x = self.x + math.floor((width - #display_text) / 2)
    elseif self.align == _M.ALIGN.RIGHT then
        x = self.x + width - #display_text
    end

    -- 绘制
    self:_draw_text(display_text, x, self.y, width)
end

-- ============================================
-- 方法
-- ============================================

function Label:set_text(text)
    self.text = text
end

function Label:get_text()
    return self.text
end

function Label:set_style(style)
    self.style = style
end

function Label:set_align(align)
    self.align = align
end

function Label:set_position(x, y)
    self.x = x
    self.y = y
end

function Label:set_size(width, height)
    self.width = width
    self.height = height
end

-- ============================================
-- 绘制工具
-- ============================================

function Label:_draw_text(text, x, y, width, attr)
    print(string.format("Label._draw_text: %s at (%d,%d)", text, x, y))
end

return _M
