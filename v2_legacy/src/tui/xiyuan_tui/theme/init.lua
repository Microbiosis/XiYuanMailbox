---
--- 汐源邮箱 TUI - 主题系统
---

local xiyuan_tui_theme = {}
local _M = xiyuan_tui_theme

_M._VERSION = "2.0.0"

-- ============================================
-- 内置主题
-- ============================================

--- 默认终端主题（使用 ANSI 转义序列）
_M.themes = {}

--- 深色主题
_M.themes.dark = {
    name = "深色主题",
    description = "适合夜间使用的深色配色",

    -- 基础颜色
    colors = {
        -- 标准 ANSI 颜色（深色背景）
        black = "0;30",
        red = "0;31",
        green = "0;32",
        yellow = "0;33",
        blue = "0;34",
        magenta = "0;35",
        cyan = "0;36",
        white = "0;37",

        -- 亮色变体
        bright_black = "1;30",
        bright_red = "1;31",
        bright_green = "1;32",
        bright_yellow = "1;33",
        bright_blue = "1;34",
        bright_magenta = "1;35",
        bright_cyan = "1;36",
        bright_white = "1;37",

        -- 背景色
        bg_black = "40",
        bg_red = "41",
        bg_green = "42",
        bg_yellow = "43",
        bg_blue = "44",
        bg_magenta = "45",
        bg_cyan = "46",
        bg_white = "47",
    },

    -- 语义颜色
    primary = "0;34",        -- 蓝色
    secondary = "0;36",      -- 青色
    success = "0;32",       -- 绿色
    warning = "0;33",       -- 黄色
    error = "0;31",         -- 红色
    info = "0;36",          -- 青色

    -- 界面颜色
    background = "0",       -- 默认背景
    foreground = "0;37",    -- 默认前景

    -- 组件颜色
    selected_bg = "0;44",   -- 选中背景
    selected_fg = "0;37",    -- 选中前景
    hover_bg = "0;42",       -- 悬停背景
    hover_fg = "0;37",      -- 悬停前景
    disabled_fg = "0;90",    -- 禁用前景

    -- 邮件状态
    unread = "0;37",         -- 未读（白色加粗）
    read = "0;90",           -- 已读（灰色）
    starred = "0;33",       -- 星标（黄色）
    draft = "0;90",         -- 草稿（灰色）
    spam = "0;31",          -- 垃圾（红色）

    -- 边框
    border = "0;90",
    border_focused = "0;37",

    -- 标题栏
    title_bg = "0;44",
    title_fg = "0;37",

    -- 状态栏
    status_bg = "0;40",
    status_fg = "0;37",

    -- 输入框
    input_bg = "0;47",
    input_fg = "0;30",
    input_border = "0;90",
    input_focus = "0;34",
}

--- 浅色主题
_M.themes.light = {
    name = "浅色主题",
    description = "适合白天使用的浅色配色",

    colors = {
        black = "0;30",
        red = "0;31",
        green = "0;32",
        yellow = "0;33",
        blue = "0;34",
        magenta = "0;35",
        cyan = "0;36",
        white = "0;37",

        bright_black = "1;30",
        bright_red = "1;31",
        bright_green = "1;32",
        bright_yellow = "1;33",
        bright_blue = "1;34",
        bright_magenta = "1;35",
        bright_cyan = "1;36",
        bright_white = "1;37",

        bg_black = "47",
        bg_red = "41",
        bg_green = "42",
        bg_yellow = "43",
        bg_blue = "44",
        bg_magenta = "45",
        bg_cyan = "46",
        bg_white = "40",
    },

    primary = "0;34",
    secondary = "0;36",
    success = "0;32",
    warning = "0;33",
    error = "0;31",
    info = "0;34",

    background = "0;47",
    foreground = "0;30",

    selected_bg = "0;44",
    selected_fg = "0;37",
    hover_bg = "0;43",
    hover_fg = "0;30",
    disabled_fg = "0;90",

    unread = "0;34",
    read = "0;90",
    starred = "0;33",
    draft = "0;90",
    spam = "0;31",

    border = "0;90",
    border_focused = "0;30",

    title_bg = "0;44",
    title_fg = "0;37",

    status_bg = "0;47",
    status_fg = "0;30",

    input_bg = "0;47",
    input_fg = "0;30",
    input_border = "0;90",
    input_focus = "0;34",
}

--- 高对比度主题
_M.themes.high_contrast = {
    name = "高对比度主题",
    description = "适合视力障碍用户的高对比度配色",

    colors = {
        black = "0;30",
        red = "0;31",
        green = "0;32",
        yellow = "0;33",
        blue = "0;34",
        magenta = "0;35",
        cyan = "0;36",
        white = "0;37",

        bright_black = "1;30",
        bright_red = "1;31",
        bright_green = "1;32",
        bright_yellow = "1;33",
        bright_blue = "1;34",
        bright_magenta = "1;35",
        bright_cyan = "1;36",
        bright_white = "1;37",

        bg_black = "40",
        bg_red = "41",
        bg_green = "42",
        bg_yellow = "43",
        bg_blue = "44",
        bg_magenta = "45",
        bg_cyan = "46",
        bg_white = "47",
    },

    primary = "1;34",
    secondary = "1;36",
    success = "1;32",
    warning = "1;33",
    error = "1;31",
    info = "1;34",

    background = "0",
    foreground = "1;37",

    selected_bg = "1;37",
    selected_fg = "0",
    hover_bg = "1;43",
    hover_fg = "0",
    disabled_fg = "0;90",

    unread = "1;37",
    read = "0;37",
    starred = "1;33",
    draft = "1;37",
    spam = "1;31",

    border = "1;37",
    border_focused = "1;37",

    title_bg = "1;37",
    title_fg = "0",

    status_bg = "0;47",
    status_fg = "0;30",

    input_bg = "0;47",
    input_fg = "0;30",
    input_border = "1;37",
    input_focus = "1;34",
}

--- Solarized 主题
_M.themes.solarized = {
    name = "Solarized 主题",
    description = "基于 Ethan Schoonover 的 Solarized 配色方案",

    colors = {
        -- Solarized 基础色
        base03 = "0;32",    -- #002b36
        base02 = "0;32",    -- #073642
        base01 = "0;90",    -- #586e75
        base00 = "0;33",    -- #657b83
        base0 = "0;33",      -- #839496
        base1 = "0;33",     -- #93a1a1
        base2 = "0;97",     -- #eee8d5
        base3 = "0;97",     -- #fdf6e3

        -- Solarized 强调色
        yellow = "0;33",    -- #b58900
        orange = "0;33",     -- #cb4b16
        red = "0;31",       -- #dc322f
        magenta = "0;35",   -- #d33682
        violet = "0;35",    -- #6c71c4
        blue = "0;34",      -- #268bd2
        cyan = "0;36",      -- #2aa198
        green = "0;32",     -- #859900

        black = "0;32",
        white = "0;97",
    },

    primary = "0;34",
    secondary = "0;36",
    success = "0;32",
    warning = "0;33",
    error = "0;31",
    info = "0;36",

    -- 深色模式
    background = "0;32",    -- base02
    foreground = "0;90",    -- base1

    selected_bg = "0;34",
    selected_fg = "0;97",
    hover_bg = "0;33",
    hover_fg = "0;32",
    disabled_fg = "0;90",

    unread = "0;34",
    read = "0;90",
    starred = "0;33",
    draft = "0;90",
    spam = "0;31",

    border = "0;32",
    border_focused = "0;90",

    title_bg = "0;34",
    title_fg = "0;97",

    status_bg = "0;32",
    status_fg = "0;90",

    input_bg = "0;32",
    input_fg = "0;90",
    input_border = "0;90",
    input_focus = "0;34",
}

--- Nord 主题
_M.themes.nord = {
    name = "Nord 主题",
    description = "基于 Arctic Ice Studio 的 Nord 配色方案",

    colors = {
        -- Nord 极光色
        nord0 = "0;38;5;0",     -- #2e3440
        nord1 = "0;38;5;1",     -- #3b4252
        nord2 = "0;38;5;2",     -- #434c5e
        nord3 = "0;38;5;3",     -- #4c566a
        nord4 = "0;38;5;4",     -- #d8dee9
        nord5 = "0;38;5;5",     -- #e5e9f0
        nord6 = "0;38;5;6",     -- #eceff4
        nord7 = "0;38;5;7",     -- #8fbcbb
        nord8 = "0;38;5;8",     -- #88c0d0
        nord9 = "0;38;5;9",     -- #81a1c1
        nord10 = "0;38;5;10",   -- #5e81ac
        nord11 = "0;38;5;11",   -- #bf616a
        nord12 = "0;38;5;12",   -- #d08770
        nord13 = "0;38;5;13",   -- #ebcb8b
        nord14 = "0;38;5;14",   -- #a3be8c
        nord15 = "0;38;5;15",   -- #b48ead

        black = "0;38;5;0",
        red = "0;38;5;11",
        green = "0;38;5;14",
        yellow = "0;38;5;13",
        blue = "0;38;5;10",
        magenta = "0;38;5;15",
        cyan = "0;38;5;8",
        white = "0;38;5;6",
    },

    primary = "0;38;5;10",
    secondary = "0;38;5;8",
    success = "0;38;5;14",
    warning = "0;38;5;13",
    error = "0;38;5;11",
    info = "0;38;5;8",

    background = "0;38;5;0",
    foreground = "0;38;5;4",

    selected_bg = "0;38;5;10",
    selected_fg = "0;38;5;6",
    hover_bg = "0;38;5;9",
    hover_fg = "0;38;5;6",
    disabled_fg = "0;38;5;3",

    unread = "0;38;5;8",
    read = "0;38;5;3",
    starred = "0;38;5;13",
    draft = "0;38;5;3",
    spam = "0;38;5;11",

    border = "0;38;5;1",
    border_focused = "0;38;5;4",

    title_bg = "0;38;5;10",
    title_fg = "0;38;5;6",

    status_bg = "0;38;5;0",
    status_fg = "0;38;5;4",

    input_bg = "0;38;5;1",
    input_fg = "0;38;5;4",
    input_border = "0;38;5;3",
    input_focus = "0;38;5;10",
}

-- ============================================
-- 主题管理器
-- ============================================

local ThemeManager = {}
ThemeManager.__index = ThemeManager

--- 创建主题管理器
function _M.create_manager()
    local self = setmetatable({}, ThemeManager)

    self.current_theme = _M.themes.dark
    self.themes = _M.themes

    return self
end

--- 获取当前主题
function ThemeManager:get_theme()
    return self.current_theme
end

--- 设置主题
function ThemeManager:set_theme(theme_name)
    local theme = self.themes[theme_name]
    if theme then
        self.current_theme = theme
        return true
    end
    return false
end

--- 获取主题列表
function ThemeManager:get_theme_list()
    local list = {}
    for name, theme in pairs(self.themes) do
        table.insert(list, {
            name = name,
            display_name = theme.name,
            description = theme.description,
        })
    end
    return list
end

--- 获取颜色代码
function ThemeManager:get_color(color_name)
    local theme = self.current_theme
    return theme.colors[color_name] or theme[color_name] or "0"
end

--- 生成 ANSI 转义序列
function ThemeManager:ansi(color_code, text)
    if not color_code then
        return text or ""
    end
    return "\027[" .. color_code .. "m" .. (text or "") .. "\027[0m"
end

--- 生成带颜色的文本
function ThemeManager:color(color_name, text)
    local code = self:get_color(color_name)
    return self:ansi(code, text)
end

--- 组合多个样式
function ThemeManager:combine(...)
    local codes = {...}
    if #codes == 0 then
        return "0"
    end
    return table.concat(codes, ";")
end

--- 带样式的文本
function ThemeManager:styled(text, ...)
    local code = self:combine(...)
    return self:ansi(code, text)
end

return _M
