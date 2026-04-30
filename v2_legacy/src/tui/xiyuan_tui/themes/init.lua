--[[
  xiyuan_tui/themes/init.lua - TUI 主题系统

  提供终端界面的主题管理
]]

local xiyuan_tui_themes = {
    version = "2.0.0",
}

-- 加载主题
local themes = {}

-- 默认主题：Proton Mail 风格
themes.proton = {
    name = "Proton Mail",
    description = "Proton Mail 经典风格",

    -- 颜色
    colors = {
        -- 背景色
        bg_primary = " ",
        bg_secondary = "░",
        bg_tertiary = "▒",
        bg_highlight = "▓",

        -- 前景色
        fg_primary = "│",
        fg_secondary = "│",
        fg_tertiary = "│",
        fg_highlight = "█",

        -- 边框
        border_normal = "│",
        border_active = "█",
        border_title = "─",

        -- 文本
        text_normal = "│",
        text_bold = "█",
        text_italic = "│",
        text_dim = "░",

        -- 状态
        success = "✔",
        warning = "⚠",
        error = "✕",
        info = "ℹ",
    },

    -- 光标样式
    cursor = {
        block = "█",
        underline = "_",
        bar = "│",
    },

    -- 滚动条
    scrollbar = {
        track = "░",
        thumb = "█",
        arrow_up = "▲",
        arrow_down = "▼",
    },

    -- 选择
    selection = {
        bg = "█",
        fg = " ",
    },
}

-- 浅色主题
themes.light = {
    name = "Light",
    description = "浅色主题",

    colors = {
        bg_primary = " ",
        bg_secondary = "░",
        bg_tertiary = "▒",
        bg_highlight = "▓",

        fg_primary = "│",
        fg_secondary = "│",
        fg_tertiary = "│",
        fg_highlight = "█",

        border_normal = "│",
        border_active = "█",
        border_title = "─",

        text_normal = "│",
        text_bold = "█",
        text_italic = "│",
        text_dim = "░",

        success = "✔",
        warning = "⚠",
        error = "✕",
        info = "ℹ",
    },

    cursor = {
        block = "█",
        underline = "_",
        bar = "│",
    },

    scrollbar = {
        track = "░",
        thumb = "█",
        arrow_up = "▲",
        arrow_down = "▼",
    },

    selection = {
        bg = "█",
        fg = " ",
    },
}

-- 深色主题
themes.dark = {
    name = "Dark",
    description = "深色主题",

    colors = {
        bg_primary = " ",
        bg_secondary = "░",
        bg_tertiary = "▒",
        bg_highlight = "▓",

        fg_primary = "│",
        fg_secondary = "│",
        fg_tertiary = "│",
        fg_highlight = "█",

        border_normal = "│",
        border_active = "█",
        border_title = "─",

        text_normal = "│",
        text_bold = "█",
        text_italic = "│",
        text_dim = "░",

        success = "✔",
        warning = "⚠",
        error = "✕",
        info = "ℹ",
    },

    cursor = {
        block = "█",
        underline = "_",
        bar = "│",
    },

    scrollbar = {
        track = "░",
        thumb = "█",
        arrow_up = "▲",
        arrow_down = "▼",
    },

    selection = {
        bg = "█",
        fg = " ",
    },
}

-- 主题管理器
local ThemeManager = {}
ThemeManager.__index = ThemeManager

function ThemeManager.new(config)
    local self = setmetatable({}, ThemeManager)
    self.current_theme = config and config.theme or "proton"
    self.themes = themes
    self.listeners = {}
    return self
end

function ThemeManager:set_theme(name)
    if self.themes[name] then
        self.current_theme = name
        self:_emit("theme_changed", name)
        return true
    end
    return false
end

function ThemeManager:get_theme()
    return self.themes[self.current_theme]
end

function ThemeManager:get_theme_names()
    local names = {}
    for name in pairs(self.themes) do
        table.insert(names, name)
    end
    return names
end

function ThemeManager:add_theme(name, theme)
    self.themes[name] = theme
end

function ThemeManager:on(event, callback)
    if not self.listeners[event] then
        self.listeners[event] = {}
    end
    table.insert(self.listeners[event], callback)
end

function ThemeManager:_emit(event, ...)
    if self.listeners[event] then
        for _, callback in ipairs(self.listeners[event]) do
            callback(...)
        end
    end
end

-- 获取主题
function xiyuan_tui_themes.get(name)
    if name then
        return themes[name]
    end
    return themes.proton
end

-- 获取主题管理器
function xiyuan_tui_themes.create_manager(config)
    return ThemeManager.new(config)
end

-- 获取所有主题
function xiyuan_tui_themes.get_all()
    return themes
end

xiyuan_tui_themes.Manager = ThemeManager

return xiyuan_tui_themes
