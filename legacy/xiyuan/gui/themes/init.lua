--[[
    xiyuan.gui.themes
    主题系统 - 深色/浅色主题管理

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {
    _VERSION = "v1.0.0"
}

-- ============================================================================
-- Theme Definitions / 主题定义
-- ============================================================================
local themes = {
    -- 浅色主题 (ProtonMail 风格)
    light = {
        name = "浅色",
        -- 背景色
        bg_primary = "#FFFFFF",
        bg_secondary = "#F5F5F5",
        bg_tertiary = "#EBEBEB",
        bg_hover = "#E8E8E8",
        bg_active = "#DDDDDD",
        bg_selected = "#E3EFF9",

        -- 文本色
        text_primary = "#1A1A1A",
        text_secondary = "#6B6B6B",
        text_tertiary = "#999999",
        text_disabled = "#CCCCCC",
        text_link = "#2563EB",

        -- 边框色
        border = "#DADADA",
        border_focus = "#2563EB",

        -- 强调色
        accent_primary = "#2563EB",
        accent_secondary = "#3B82F6",
        accent_success = "#10B981",
        accent_warning = "#F59E0B",
        accent_danger = "#EF4444",
        accent_info = "#6366F1",

        -- 侧边栏
        sidebar_bg = "#F8F9FA",
        sidebar_text = "#1A1A1A",
        sidebar_active = "#E3EFF9",
        sidebar_icon = "#6B6B6B",

        -- 邮件状态
        unread_bg = "#FFFFFF",
        unread_text = "#1A1A1A",
        read_bg = "#F5F5F5",
        read_text = "#6B6B6B",
        starred = "#F59E0B",

        -- 加密指示
        encrypted_bg = "#ECFDF5",
        encrypted_border = "#10B981",
        encrypted_text = "#059669",

        -- 滚动条
        scrollbar_bg = "#E5E5E5",
        scrollbar_thumb = "#C0C0C0",

        -- 标题栏
        titlebar_bg = "#FFFFFF",
        titlebar_text = "#1A1A1A",

        -- 按钮
        button_primary_bg = "#2563EB",
        button_primary_text = "#FFFFFF",
        button_secondary_bg = "#F5F5F5",
        button_secondary_text = "#1A1A1A",

        -- 输入框
        input_bg = "#FFFFFF",
        input_border = "#DADADA",
        input_focus_border = "#2563EB",
        input_text = "#1A1A1A",
        input_placeholder = "#999999"
    },

    -- 深色主题
    dark = {
        name = "深色",
        -- 背景色
        bg_primary = "#1A1A1A",
        bg_secondary = "#242424",
        bg_tertiary = "#2E2E2E",
        bg_hover = "#383838",
        bg_active = "#424242",
        bg_selected = "#1E3A5F",

        -- 文本色
        text_primary = "#FFFFFF",
        text_secondary = "#A0A0A0",
        text_tertiary = "#6B6B6B",
        text_disabled = "#4A4A4A",
        text_link = "#60A5FA",

        -- 边框色
        border = "#3A3A3A",
        border_focus = "#60A5FA",

        -- 强调色
        accent_primary = "#3B82F6",
        accent_secondary = "#60A5FA",
        accent_success = "#34D399",
        accent_warning = "#FBBF24",
        accent_danger = "#F87171",
        accent_info = "#818CF8",

        -- 侧边栏
        sidebar_bg = "#1E1E1E",
        sidebar_text = "#FFFFFF",
        sidebar_active = "#1E3A5F",
        sidebar_icon = "#A0A0A0",

        -- 邮件状态
        unread_bg = "#242424",
        unread_text = "#FFFFFF",
        read_bg = "#1A1A1A",
        read_text = "#A0A0A0",
        starred = "#FBBF24",

        -- 加密指示
        encrypted_bg = "#1A2E2A",
        encrypted_border = "#34D399",
        encrypted_text = "#34D399",

        -- 滚动条
        scrollbar_bg = "#2E2E2E",
        scrollbar_thumb = "#4A4A4A",

        -- 标题栏
        titlebar_bg = "#1A1A1A",
        titlebar_text = "#FFFFFF",

        -- 按钮
        button_primary_bg = "#3B82F6",
        button_primary_text = "#FFFFFF",
        button_secondary_bg = "#2E2E2E",
        button_secondary_text = "#FFFFFF",

        -- 输入框
        input_bg = "#242424",
        input_border = "#3A3A3A",
        input_focus_border = "#60A5FA",
        input_text = "#FFFFFF",
        input_placeholder = "#6B6B6B"
    }
}

-- ============================================================================
-- Current Theme State / 当前主题状态
-- ============================================================================
local current_theme_name = "light"
local current_theme = themes.light
local listeners = {}

-- ============================================================================
-- Theme Management / 主题管理
-- ============================================================================
--- 获取当前主题
function _M.get_current()
    return current_theme
end

--- 获取主题名称
function _M.get_name()
    return current_theme_name
end

--- 设置主题
function _M.set(name)
    if not themes[name] then
        return false, "未知主题: " .. name
    end

    current_theme_name = name
    current_theme = themes[name]

    -- 通知所有监听器
    for _, callback in ipairs(listeners) do
        callback(current_theme)
    end

    return true
end

--- 获取所有主题列表
function _M.list()
    local list = {}
    for name, theme in pairs(themes) do
        table.insert(list, {
            name = name,
            display_name = theme.name
        })
    end
    return list
end

--- 检查主题是否存在
function _M.exists(name)
    return themes[name] ~= nil
end

-- ============================================================================
-- Color Utilities / 颜色工具
-- ============================================================================
--- 颜色是否深色（用于判断文字颜色）
function _M.is_dark_color(hex_color)
    if not hex_color then
        return true
    end

    -- 移除 # 前缀
    hex_color = hex_color:gsub("#", "")

    -- 解析 RGB
    local r = tonumber(hex_color:sub(1, 2), 16) or 0
    local g = tonumber(hex_color:sub(3, 4), 16) or 0
    local b = tonumber(hex_color:sub(5, 6), 16) or 0

    -- 计算亮度
    local luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255

    return luminance < 0.5
end

--- 获取对比色（用于文字）
function _M.get_contrast_color(bg_color)
    if _M.is_dark_color(bg_color) then
        return "#FFFFFF"
    else
        return "#1A1A1A"
    end
end

--- 混合两个颜色
function _M.mix(color1, color2, ratio)
    ratio = ratio or 0.5

    -- 移除 # 前缀
    color1 = color1:gsub("#", "")
    color2 = color2:gsub("#", "")

    -- 解析 RGB
    local r1 = tonumber(color1:sub(1, 2), 16) or 0
    local g1 = tonumber(color1:sub(3, 4), 16) or 0
    local b1 = tonumber(color1:sub(5, 6), 16) or 0

    local r2 = tonumber(color2:sub(1, 2), 16) or 0
    local g2 = tonumber(color2:sub(3, 4), 16) or 0
    local b2 = tonumber(color2:sub(5, 6), 16) or 0

    -- 混合
    local r = math.floor(r1 * (1 - ratio) + r2 * ratio)
    local g = math.floor(g1 * (1 - ratio) + g2 * ratio)
    local b = math.floor(b1 * (1 - ratio) + b2 * ratio)

    return string.format("#%02X%02X%02X", r, g, b)
end

--- 获取 hover 颜色
function _M.hover(color)
    return _M.mix(color, "#000000", 0.1)
end

--- 获取 active 颜色
function _M.active(color)
    return _M.mix(color, "#000000", 0.2)
end

-- ============================================================================
-- Event Handling / 事件处理
-- ============================================================================
--- 添加主题变更监听器
function _M.on_change(callback)
    table.insert(listeners, callback)
end

--- 移除主题变更监听器
function _M.off_change(callback)
    for i, cb in ipairs(listeners) do
        if cb == callback then
            table.remove(listeners, i)
            return
        end
    end
end

-- ============================================================================
-- CSS Generation / CSS 生成
-- ============================================================================
--- 生成内联样式字符串
function _M.to_css(style_table)
    local parts = {}
    for key, value in pairs(style_table) do
        -- 转换下划线为连字符
        local css_key = key:gsub("_", "-")
        table.insert(parts, css_key .. ": " .. value)
    end
    return table.concat(parts, "; ")
end

--- 生成完整主题 CSS
function _M.generate_css()
    local css = {}
    local t = current_theme

    -- 全局变量
    table.insert(css, ":root {")
    for key, value in pairs(t) do
        local css_key = key:gsub("_", "-")
        table.insert(css, "  --" .. css_key .. ": " .. value .. ";")
    end
    table.insert(css, "}")

    -- 暗色主题
    table.insert(css, "@media (prefers-color-scheme: dark) {")
    table.insert(css, "  :root.auto-theme {")
    local dark = themes.dark
    for key, value in pairs(dark) do
        local css_key = key:gsub("_", "-")
        table.insert(css, "    --" .. css_key .. ": " .. value .. ";")
    end
    table.insert(css, "  }")
    table.insert(css, "}")

    return table.concat(css, "\n")
end

-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M
