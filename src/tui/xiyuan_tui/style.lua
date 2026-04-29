---
--- 汐源邮箱 TUI 样式系统
---

local _M = {}

_M._VERSION = "2.0.0"

-- ============================================
-- 颜色定义
-- ============================================

_M.colors = {
    -- 基础颜色
    black = 0,
    red = 1,
    green = 2,
    yellow = 3,
    blue = 4,
    magenta = 5,
    cyan = 6,
    white = 7,

    -- 扩展颜色（256色）
    bright_black = 8,
    bright_red = 9,
    bright_green = 10,
    bright_yellow = 11,
    bright_blue = 12,
    bright_magenta = 13,
    bright_cyan = 14,
    bright_white = 15,

    -- 16色调色板
    gray0 = 232,
    gray1 = 233,
    gray2 = 234,
    gray3 = 235,
    gray4 = 236,
    gray5 = 237,
    gray6 = 238,
    gray7 = 239,
    gray8 = 240,
    gray9 = 241,
    gray10 = 242,
    gray11 = 243,
    gray12 = 244,
    gray13 = 245,
    gray14 = 246,
    gray15 = 247,
    gray16 = 248,
    gray17 = 249,
    gray18 = 250,
    gray19 = 251,
    gray20 = 252,
    gray21 = 253,
    gray22 = 254,
    gray23 = 255,

    -- 汐源品牌色
    xiyuan_primary = 39,   -- 汐蓝
    xiyuan_secondary = 45, -- 汐青
    xiyuan_accent = 208,   -- 汐橙
    xiyuan_success = 82,   -- 汐绿
    xiyuan_warning = 226,  -- 汐黄
    xiyuan_danger = 196,  -- 汐红
}

-- ============================================
-- 属性定义
-- ============================================

_M.Attribute = {
    NORMAL = 0,
    BOLD = 1,
    DIM = 2,
    ITALIC = 3,
    UNDERLINE = 4,
    BLINK = 5,
    REVERSE = 7,
    INVISIBLE = 8,
    STRIKETHROUGH = 9,
}

-- ============================================
-- 样式预设
-- ============================================

_M.presets = {
    -- 按钮
    button = {
        normal = {bg = _M.colors.gray1, fg = _M.colors.white},
        hover = {bg = _M.colors.gray2, fg = _M.colors.white},
        active = {bg = _M.colors.xiyuan_primary, fg = _M.colors.white},
        disabled = {bg = _M.colors.gray0, fg = _M.colors.gray5},
    },

    -- 标签
    label = {
        normal = {bg = nil, fg = _M.colors.white},
        title = {bg = nil, fg = _M.colors.xiyuan_primary, attr = _M.Attribute.BOLD},
        muted = {bg = nil, fg = _M.colors.gray8},
    },

    -- 输入框
    input = {
        normal = {bg = _M.colors.gray0, fg = _M.colors.white, border = _M.colors.gray5},
        focused = {bg = _M.colors.gray0, fg = _M.colors.white, border = _M.colors.xiyuan_primary},
        error = {bg = _M.colors.gray0, fg = _M.colors.white, border = _M.colors.xiyuan_danger},
    },

    -- 列表
    list = {
        normal = {bg = nil, fg = _M.colors.white},
        selected = {bg = _M.colors.gray1, fg = _M.colors.white},
        hover = {bg = _M.colors.gray2, fg = _M.colors.white},
    },

    -- 窗口
    window = {
        title = {bg = _M.colors.xiyuan_primary, fg = _M.colors.white},
        border = {bg = _M.colors.gray5, fg = _M.colors.gray1},
        body = {bg = _M.colors.gray0, fg = _M.colors.white},
    },

    -- 状态栏
    statusbar = {
        bg = _M.colors.gray1,
        fg = _M.colors.gray12,
    },
}

-- ============================================
-- 样式工具函数
-- ============================================

function _M.color(fg, bg)
    if fg and bg then
        return string.format("\027[38;5;%dm\027[48;5;%dm", fg, bg)
    elseif fg then
        return string.format("\027[38;5;%dm", fg)
    elseif bg then
        return string.format("\027[48;5;%dm", bg)
    end
    return ""
end

function _M.attribute(attr)
    if attr then
        return string.format("\027[%dm", attr)
    end
    return ""
end

function _M.reset()
    return "\027[0m"
end

function _M.bold()
    return _M.attribute(_M.Attribute.BOLD)
end

function _M.dim()
    return _M.attribute(_M.Attribute.DIM)
end

function _M.underline()
    return _M.attribute(_M.Attribute.UNDERLINE)
end

function _M.reverse()
    return _M.attribute(_M.Attribute.REVERSE)
end

-- ============================================
-- 格式化和解析
-- ============================================

function _M.format(text, style)
    if not style then return text end

    local result = ""

    -- 前景色
    if style.fg then
        result = result .. _M.color(style.fg, nil)
    end

    -- 背景色
    if style.bg then
        -- 如果已经有前景色，需要重新设置
        if style.fg then
            result = result .. _M.color(style.fg, style.bg)
        else
            result = result .. _M.color(nil, style.bg)
        end
    end

    -- 属性
    if style.attr then
        result = result .. _M.attribute(style.attr)
    end

    result = result .. text .. _M.reset()
    return result
end

function _M.parse_color_name(name)
    if type(name) == "number" then
        return name
    end
    return _M.colors[name]
end

function _M.parse_style(style_str)
    local style = {}

    if style_str:match("bold") then
        style.attr = _M.Attribute.BOLD
    end
    if style_str:match("dim") then
        style.attr = _M.Attribute.DIM
    end
    if style_str:match("underline") then
        style.attr = _M.Attribute.UNDERLINE
    end

    return style
end

return _M
