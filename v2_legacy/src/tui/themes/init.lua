--[[
  xiyuan_tui/themes - 汐源邮箱 TUI 主题模块

  提供终端主题管理
]]

local M = {}

-- 模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_tui_themes"
M._DESCRIPTION = "XiYuan Mailbox TUI Themes"

-- 内置主题
M.Themes = {
    LIGHT = "light",   -- 汐光浅色主题
    DARK = "dark",     -- 汐夜深色主题
    PROTON = "proton", -- Proton 风格主题
}

-- 当前主题
local current_theme = M.Themes.LIGHT

-- 主题定义
local themes = {
    [M.Themes.LIGHT] = {
        name = "汐光",
        colors = {
            background = "white",
            foreground = "black",
            primary = "blue",
            secondary = "cyan",
            success = "green",
            warning = "yellow",
            error = "red",
        },
    },
    [M.Themes.DARK] = {
        name = "汐夜",
        colors = {
            background = "black",
            foreground = "white",
            primary = "cyan",
            secondary = "blue",
            success = "green",
            warning = "yellow",
            error = "red",
        },
    },
    [M.Themes.PROTON] = {
        name = "Proton Mail",
        colors = {
            background = "#1a1a2e",
            foreground = "#eaeaea",
            primary = "#6c5ce7",
            secondary = "#a29bfe",
            success = "#00b894",
            warning = "#fdcb6e",
            error = "#d63031",
        },
    },
}

-- 获取主题
function M.get_theme(name)
    return themes[name or current_theme]
end

-- 设置主题
function M.set_theme(name)
    if themes[name] then
        current_theme = name
        return true
    end
    return false
end

-- 获取当前主题名称
function M.current()
    return current_theme
end

-- 获取可用主题列表
function M.list()
    local list = {}
    for name, theme in pairs(themes) do
        table.insert(list, {
            name = name,
            display_name = theme.name,
        })
    end
    return list
end

return M
