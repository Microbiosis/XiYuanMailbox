--[[
  theme/manager.lua - 主题管理器

  管理应用主题的加载、切换和缓存
]]

local ThemeManager = {}
ThemeManager.__index = ThemeManager

-- 内置主题
local BUILTIN_THEMES = {
    light = "src.tui.desktop.xiyuan_desktop.theme.light",
    dark = "src.tui.desktop.xiyuan_desktop.theme.dark",
}

-- 创建 ThemeManager 实例
function ThemeManager.new(options)
    local self = setmetatable({}, ThemeManager)

    options = options or {}

    -- 当前主题
    self.current_theme = nil
    self.current_theme_name = "light"

    -- 主题路径
    self.theme_dir = options.theme_dir or "themes"

    -- 缓存
    self.theme_cache = {}

    -- 加载主题
    self:load_theme(self.current_theme_name)

    return self
end

-- 加载主题
function ThemeManager:load_theme(theme_name)
    -- 检查缓存
    if self.theme_cache[theme_name] then
        self.current_theme = self.theme_cache[theme_name]
        self.current_theme_name = theme_name
        return self.current_theme
    end

    -- 尝试加载内置主题
    local theme_path = BUILTIN_THEMES[theme_name]

    if theme_path then
        local ok, theme = pcall(require, theme_path)
        if ok and theme then
            self.theme_cache[theme_name] = theme
            self.current_theme = theme
            self.current_theme_name = theme_name
            return theme
        end
    end

    -- 尝试加载自定义主题
    local custom_path = self.theme_dir .. "/" .. theme_name .. ".lua"
    local ok, theme = pcall(dofile, custom_path)

    if ok and theme then
        self.theme_cache[theme_name] = theme
        self.current_theme = theme
        self.current_theme_name = theme_name
        return theme
    end

    -- 回退到默认主题
    if theme_name ~= "light" then
        return self:load_theme("light")
    end

    error("Failed to load theme: " .. theme_name)
end

-- 获取当前主题
function ThemeManager:get_theme()
    return self.current_theme
end

-- 获取主题名称
function ThemeManager:get_theme_name()
    return self.current_theme_name
end

-- 设置主题
function ThemeManager:set_theme(theme_name)
    if theme_name ~= self.current_theme_name then
        self:load_theme(theme_name)
        self:emit("theme_changed", self.current_theme, theme_name)
    end
end

-- 获取颜色
function ThemeManager:get_color(path, fallback)
    if not self.current_theme then
        return fallback
    end

    local colors = self.current_theme.colors
    if not colors then
        return fallback
    end

    local parts = {}
    for part in path:gmatch("[^.]+") do
        table.insert(parts, part)
    end

    local value = colors
    for _, part in ipairs(parts) do
        if type(value) == "table" then
            value = value[part]
        else
            return fallback
        end
    end

    return value or fallback
end

-- 获取字体
function ThemeManager:get_font(font_type)
    if not self.current_theme then
        return { family = "sans-serif", size = 14 }
    end

    return self.current_theme.fonts[font_type] or self.current_theme.fonts.default
end

-- 获取尺寸
function ThemeManager:get_size(size_type, fallback)
    if not self.current_theme then
        return fallback
    end

    return self.current_theme.sizes[size_type] or fallback
end

-- 获取阴影
function ThemeManager:get_shadow(shadow_type)
    if not self.current_theme then
        return { x = 0, y = 0, blur = 0, spread = 0, color = "transparent" }
    end

    return self.current_theme.shadows[shadow_type] or self.current_theme.shadows.none
end

-- 获取组件样式
function ThemeManager:get_component_style(component, variant)
    if not self.current_theme then
        return {}
    end

    local components = self.current_theme.components
    if not components then
        return {}
    end

    local comp = components[component]
    if not comp then
        return {}
    end

    if variant then
        return comp[variant] or {}
    end

    return comp
end

-- 获取光标样式
function ThemeManager:get_cursor(cursor_type)
    if not self.current_theme then
        return "default"
    end

    return self.current_theme.cursors[cursor_type] or "default"
end

-- 获取动画配置
function ThemeManager:get_animation(animation_type)
    if not self.current_theme then
        return { duration = 200, easing = "ease-out" }
    end

    local animations = self.current_theme.animations
    if not animations then
        return { duration = 200, easing = "ease-out" }
    end

    if animation_type then
        return animations[animation_type] or animations.duration_normal
    end

    return animations
end

-- 检查是否为深色主题
function ThemeManager:is_dark()
    if not self.current_theme then
        return false
    end

    local bg = self.current_theme.colors.background
    if not bg or bg == "transparent" then
        return false
    end

    -- 简单检测：深色背景通常是暗色调
    if bg:match("^#") then
        local hex = bg:sub(2)
        if #hex == 6 then
            local r = tonumber(hex:sub(1, 2), 16) or 0
            local g = tonumber(hex:sub(3, 4), 16) or 0
            local b = tonumber(hex:sub(5, 6), 16) or 0
            local luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255
            return luminance < 0.5
        end
    end

    return false
end

-- 获取对比色
function ThemeManager:get_contrast_color(background_color)
    if not background_color or background_color == "transparent" then
        return "#000000"
    end

    if background_color:match("^#") then
        local hex = background_color:sub(2)
        if #hex == 6 then
            local r = tonumber(hex:sub(1, 2), 16) or 0
            local g = tonumber(hex:sub(3, 4), 16) or 0
            local b = tonumber(hex:sub(5, 6), 16) or 0
            local luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255

            if luminance > 0.5 then
                return "#000000"
            else
                return "#FFFFFF"
            end
        end
    end

    return "#000000"
end

-- 混合颜色
function ThemeManager:mix_colors(color1, color2, ratio)
    ratio = ratio or 0.5

    local function hex_to_rgb(hex)
        if hex:match("^#") then
            hex = hex:sub(2)
        end
        if #hex == 6 then
            return {
                r = tonumber(hex:sub(1, 2), 16),
                g = tonumber(hex:sub(3, 4), 16),
                b = tonumber(hex:sub(5, 6), 16),
            }
        end
        return { r = 0, g = 0, b = 0 }
    end

    local function rgb_to_hex(r, g, b)
        return string.format("#%02X%02X%02X",
            math.floor(r + 0.5),
            math.floor(g + 0.5),
            math.floor(b + 0.5))
    end

    local c1 = hex_to_rgb(color1)
    local c2 = hex_to_rgb(color2)

    return rgb_to_hex(
        c1.r * (1 - ratio) + c2.r * ratio,
        c1.g * (1 - ratio) + c2.g * ratio,
        c1.b * (1 - ratio) + c2.b * ratio
    )
end

-- 调整颜色亮度
function ThemeManager:adjust_brightness(color, amount)
    if not color or color:sub(1, 1) ~= "#" or #color ~= 7 then
        return color
    end

    local hex = color:sub(2)
    local r = tonumber(hex:sub(1, 2), 16) or 0
    local g = tonumber(hex:sub(3, 4), 16) or 0
    local b = tonumber(hex:sub(5, 6), 16) or 0

    r = math.max(0, math.min(255, r + amount))
    g = math.max(0, math.min(255, g + amount))
    b = math.max(0, math.min(255, b + amount))

    return string.format("#%02X%02X%02X", r, g, b)
end

-- 事件支持
ThemeManager.callbacks = {}

function ThemeManager:on(event, callback)
    if not self.callbacks[event] then
        self.callbacks[event] = {}
    end
    table.insert(self.callbacks[event], callback)
    return self
end

function ThemeManager:off(event, callback)
    if self.callbacks[event] then
        for i, cb in ipairs(self.callbacks[event]) do
            if cb == callback then
                table.remove(self.callbacks[event], i)
                break
            end
        end
    end
    return self
end

function ThemeManager:emit(event, ...)
    if self.callbacks[event] then
        for _, callback in ipairs(self.callbacks[event]) do
            callback(self, ...)
        end
    end
end

-- 列出可用主题
function ThemeManager:list_themes()
    local themes = {}

    -- 内置主题
    for name, _ in pairs(BUILTIN_THEMES) do
        table.insert(themes, {
            name = name,
            builtin = true,
            display_name = self:_get_display_name(name),
        })
    end

    return themes
end

function ThemeManager:_get_display_name(name)
    if name == "light" then
        return "汐光 (Light)"
    elseif name == "dark" then
        return "汐夜 (Dark)"
    end
    return name
end

-- 清除缓存
function ThemeManager:clear_cache()
    self.theme_cache = {}
end

return ThemeManager
