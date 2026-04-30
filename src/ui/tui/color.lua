--[[
  xiyuan_tui.color - TUI 颜色管理

  支持 ANSI 颜色、256 色模式和 True Color
]]

local M = {}

-- 颜色模式
M.MODES = {
    NONE = 0,
    BASIC = 1,      -- 8 色
    EXTENDED = 2,   -- 16 色
    256 = 3,        -- 256 色
    TRUECOLOR = 4,  -- 24 位真彩色
}

-- 当前颜色模式
local current_mode = M.MODES.BASIC

-- 基础颜色 (ANSI)
M.COLORS = {
    -- 标准前景色
    black = 30,
    red = 31,
    green = 32,
    yellow = 33,
    blue = 34,
    magenta = 35,
    cyan = 36,
    white = 37,

    -- 明亮前景色
    bright_black = 90,
    bright_red = 91,
    bright_green = 92,
    bright_yellow = 93,
    bright_blue = 94,
    bright_magenta = 95,
    bright_cyan = 96,
    bright_white = 97,

    -- 标准背景色
    bg_black = 40,
    bg_red = 41,
    bg_green = 42,
    bg_yellow = 43,
    bg_blue = 44,
    bg_magenta = 45,
    bg_cyan = 46,
    bg_white = 47,

    -- 明亮背景色
    bg_bright_black = 100,
    bg_bright_red = 101,
    bg_bright_green = 102,
    bg_bright_yellow = 103,
    bg_bright_blue = 104,
    bg_bright_magenta = 105,
    bg_bright_cyan = 106,
    bg_bright_white = 107,
}

-- 预定义颜色主题
M.THEMES = {
    -- 默认主题
    default = {
        fg = "white",
        bg = "black",
        error = "red",
        success = "green",
        warning = "yellow",
        info = "cyan",
        highlight = "bright_white",
        muted = "bright_black",
    },

    -- 浅色主题
    light = {
        fg = "black",
        bg = "white",
        error = "red",
        success = "green",
        warning = "yellow",
        info = "blue",
        highlight = "bright_black",
        muted = "bright_black",
    },

    -- Solarized 主题
    solarized = {
        fg = "base1",
        bg = "base03",
        error = "red",
        success = "green",
        warning = "yellow",
        info = "blue",
        highlight = "base0",
        muted = "base01",
    },

    -- Dracula 主题
    dracula = {
        fg = "f8f8f2",
        bg = "282a36",
        error = "ff5555",
        success = "50fa7b",
        warning = "f1fa8c",
        info = "8be9fd",
        highlight = "f8f8f2",
        muted = "6272a4",
    },
}

-- Solarized 颜色
M.SOLARIZED = {
    base03 = {hex = "#002b36", index = 234},
    base02 = {hex = "#073642", index = 235},
    base01 = {hex = "#586e75", index = 240},
    base00 = {hex = "#657b83", index = 241},
    base0 = {hex = "#839496", index = 244},
    base1 = {hex = "#93a1a1", index = 245},
    base2 = {hex = "#eee8d5", index = 230},
    base3 = {hex = "#fdf6e3", index = 229},
    yellow = {hex = "#b58900", index = 136},
    orange = {hex = "#cb4b16", index = 166},
    red = {hex = "#dc322f", index = 160},
    magenta = {hex = "#d33682", index = 161},
    violet = {hex = "#6c71c4", index = 61},
    blue = {hex = "#268bd2", index = 33},
    cyan = {hex = "#2aa198", index = 37},
    green = {hex = "#859900", index = 64},
}

-- Dracula 颜色
M.DRACULA = {
    background = {hex = "#282a36"},
    current_line = {hex = "#44475a"},
    foreground = {hex = "#f8f8f2"},
    comment = {hex = "#6272a4"},
    cyan = {hex = "#8be9fd"},
    green = {hex = "#50fa7b"},
    orange = {hex = "#ffb86c"},
    pink = {hex = "#ff79c6"},
    purple = {hex = "#bd93f9"},
    red = {hex = "#ff5555"},
    yellow = {hex = "#f1fa8c"},
}

-- 颜色堆栈
local color_stack = {}

-- 获取颜色代码
function M.color(fg, bg, attr)
    attr = attr or {}
    local codes = {}

    -- 前景色
    if fg then
        local fg_code = M.COLORS[fg]
        if fg_code then
            table.insert(codes, fg_code)
        end
    end

    -- 背景色
    if bg then
        local bg_code = M.COLORS[bg]
        if bg_code then
            table.insert(codes, bg_code)
        end
    end

    -- 属性
    if attr.bold then
        table.insert(codes, 1)
    end
    if attr.dim then
        table.insert(codes, 2)
    end
    if attr.underline then
        table.insert(codes, 4)
    end
    if attr.blink then
        table.insert(codes, 5)
    end
    if attr.reverse then
        table.insert(codes, 7)
    end
    if attr.hidden then
        table.insert(codes, 8)
    end

    if #codes > 0 then
        return "\027[" .. table.concat(codes, ";") .. "m"
    end

    return ""
end

-- 设置前景色
function M.fg(color_name)
    local code = M.COLORS[color_name]
    if code then
        io.write("\027[" .. code .. "m")
    end
end

-- 设置背景色
function M.bg(color_name)
    local code = M.COLORS[color_name]
    if code then
        local bg_code = code + 10
        io.write("\027[" .. bg_code .. "m")
    end
end

-- 256 色设置
function M.set_fg_256(index)
    io.write(string.format("\027[38;5;%dm", index))
end

function M.set_bg_256(index)
    io.write(string.format("\027[48;5;%dm", index))
end

-- 真彩色设置
function M.set_fg_true(r, g, b)
    io.write(string.format("\027[38;2;%d;%d;%dm", r, g, b))
end

function M.set_bg_true(r, g, b)
    io.write(string.format("\027[48;2;%d;%d;%dm", r, g, b))
end

-- 从十六进制获取 RGB
function M.hex_to_rgb(hex)
    hex = hex:gsub("#", "")

    local r = tonumber(hex:sub(1, 2), 16)
    local g = tonumber(hex:sub(3, 4), 16)
    local b = tonumber(hex:sub(5, 6), 16)

    return r, g, b
end

-- 设置前景色 (十六进制)
function M.fg_hex(hex)
    local r, g, b = M.hex_to_rgb(hex)

    if current_mode == M.MODES.TRUECOLOR then
        M.set_fg_true(r, g, b)
    elseif current_mode >= M.MODES.MODES_256 then
        M.set_fg_256(M.closest_256(r, g, b))
    end
end

-- 设置背景色 (十六进制)
function M.bg_hex(hex)
    local r, g, b = M.hex_to_rgb(hex)

    if current_mode == M.MODES.TRUECOLOR then
        M.set_bg_true(r, g, b)
    elseif current_mode >= M.MODES.MODES_256 then
        M.set_bg_256(M.closest_256(r, g, b))
    end
end

-- 重置颜色
function M.reset()
    io.write("\027[0m")
end

-- 保存当前颜色
function M.push()
    -- 保存当前属性 (简化实现)
    table.insert(color_stack, true)
end

-- 恢复颜色
function M.pop()
    if #color_stack > 0 then
        table.remove(color_stack)
        M.reset()
    end
end

-- 设置颜色模式
function M.set_mode(mode)
    current_mode = mode
end

-- 获取当前颜色模式
function M.get_mode()
    return current_mode
end

-- 自动检测颜色模式
function M.auto_detect()
    local term = os.getenv("TERM") or ""

    -- 检查真彩色支持
    if os.getenv("COLORTERM") == "truecolor" or
       os.getenv("COLORTERM") == "24bit" then
        current_mode = M.MODES.TRUECOLOR
        return
    end

    -- 检查 256 色支持
    if term:find("256") then
        current_mode = M.MODES.MODES_256
        return
    end

    -- 检查基本颜色支持
    if term:find("color") or terms[term] then
        current_mode = M.MODES.EXTENDED
        return
    end

    -- 无颜色支持
    current_mode = M.MODES.NONE
end

-- 将 RGB 转换为最接近的 256 色
function M.closest_256(r, g, b)
    -- 标准 256 色表
    if r == g and g == b then
        if r < 8 then return 16 end
        if r > 248 then return 231 end
        return math.floor((r - 8) / 10) + 232
    end

    return 16 +
        math.floor(r / 51) * 36 +
        math.floor(g / 51) * 6 +
        math.floor(b / 51)
end

-- 使用主题颜色
function M.theme(theme_name, key)
    local theme = M.THEMES[theme_name]
    if not theme then
        theme = M.THEMES.default
    end

    local color_name = theme[key]
    if not color_name then
        return
    end

    -- 检查是否为十六进制
    if color_name:sub(1, 1) == "#" then
        M.fg_hex(color_name)
    else
        M.fg(color_name)
    end
end

-- 带颜色的文本输出
function M.colored_text(fg, bg, text)
    local color_str = M.color(fg, bg)
    return color_str .. text .. "\027[0m"
end

return M
