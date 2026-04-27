--[[
    Color Utilities
    颜色工具模块

    @version 1.1.0
]]
local _M = {}
--============================================
-- 颜色工具
--============================================
--[[
    创建颜色对象
    @param r number 红色 (0-255)
    @param g number 绿色 (0-255)
    @param b number 蓝色 (0-255)
    @param a number 透明度 (0-1, 可选)
    @return table 颜色对象
]]
function _M.color(r, g, b, a)
    return {
        r = r or 0,
        g = g or 0,
        b = b or 0,
        a = a or 1,
        -- 用于比较的键
        key = string.format("#%02X%02X%02X", r or 0, g or 0, b or 0)
    }
end
--[[
    从十六进制创建颜色
    @param hex string 十六进制颜色 (如 "#FF0000")
    @return table 颜色对象
]]
function _M.colorFromHex(hex)
    hex = hex:gsub("#", "")
    local r = tonumber(hex:sub(1, 2), 16)
    local g = tonumber(hex:sub(3, 4), 16)
    local b = tonumber(hex:sub(5, 6), 16)
    return _M.color(r, g, b)
end
--[[
    颜色叠加 (混合)
    @param fg table 前景色
    @param bg table 背景色
    @param alpha number 前景色透明度
    @return table 混合后的颜色
]]
function _M.blendColors(fg, bg, alpha)
    alpha = alpha or fg.a or 1
    return _M.color(
        math.floor(fg.r * alpha + bg.r * (1 - alpha)),
        math.floor(fg.g * alpha + bg.g * (1 - alpha)),
        math.floor(fg.b * alpha + bg.b * (1 - alpha))
    )
end
--============================================
-- 预定义颜色
--============================================
_M.Colors = {
    -- 基础颜色
    BLACK = _M.color(0, 0, 0),
    WHITE = _M.color(255, 255, 255),
    RED = _M.color(255, 0, 0),
    GREEN = _M.color(0, 255, 0),
    BLUE = _M.color(0, 0, 255),
    YELLOW = _M.color(255, 255, 0),
    CYAN = _M.color(0, 255, 255),
    MAGENTA = _M.color(255, 0, 255),

    -- 灰度
    GRAY = _M.color(128, 128, 128),
    DARK_GRAY = _M.color(64, 64, 64),
    LIGHT_GRAY = _M.color(192, 192, 192),

    -- 语义颜色
    PRIMARY = _M.color(66, 133, 244),      -- 蓝色
    SECONDARY = _M.color(0, 186, 188),    -- 青色
    SUCCESS = _M.color(52, 168, 83),      -- 绿色
    WARNING = _M.color(251, 188, 4),      -- 黄色
    ERROR = _M.color(234, 67, 53),        -- 红色
    INFO = _M.color(66, 133, 244),        -- 蓝色

    -- TUI 常用
    DARK_BG = _M.color(30, 30, 30),
    LIGHT_BG = _M.color(240, 240, 240),
    DARK_FG = _M.color(255, 255, 255),
    LIGHT_FG = _M.color(0, 0, 0),

    -- 透明色
    TRANSPARENT = _M.color(0, 0, 0, 0),
}
--============================================
-- 颜色解析辅助函数
--============================================
-- 解析颜色值
local function resolveColor(colorValue)
    if type(colorValue) ~= "string" then return colorValue end

    -- 尝试从命名颜色解析
    local colorName = colorValue:upper()
    if _M.Colors[colorName] then
        return _M.Colors[colorName]
    end

    -- 尝试从十六进制解析
    if colorName:match("^#") then
        return _M.colorFromHex(colorName)
    end

    return colorValue
end
-- 解析边框颜色
local function resolveBorderColor(border)
    if type(border) ~= "table" then return border end
    if type(border.color) ~= "string" then return border end

    local resolved = resolveColor(border.color)
    if resolved ~= border.color then
        border.color = resolved
    end
    return border
end
_M.resolveColor = resolveColor
_M.resolveBorderColor = resolveBorderColor
return _M
