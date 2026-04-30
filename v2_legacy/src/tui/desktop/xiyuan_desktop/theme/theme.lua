---
--- 汐源邮箱桌面主题系统
---

local _M = {}

_M._VERSION = "2.0.0"

-- ============================================
-- Proton 主题（汐源默认桌面主题）
-- ============================================

_M.proton = {
    name = "Proton",
    description = "汐源邮箱 Proton 风格主题",

    -- 颜色
    colors = {
        -- 基础
        bg = 0x1A1A1A,
        fg = 0xFFFFFF,

        -- 窗口
        window_bg = 0x1A1A1A,
        window_fg = 0xFFFFFF,
        window_border = 0x3D3D3D,
        window_title_bg = 0x2D2D2D,
        window_title_fg = 0xFFFFFF,

        -- 按钮
        button_bg = 0x2D2D2D,
        button_fg = 0xFFFFFF,
        button_hover_bg = 0x3D3D3D,
        button_hover_fg = 0xFFFFFF,
        button_active_bg = 0x194D7E,
        button_active_fg = 0xFFFFFF,
        button_disabled_bg = 0x1A1A1A,
        button_disabled_fg = 0x666666,

        -- 输入框
        input_bg = 0x1A1A1A,
        input_fg = 0xFFFFFF,
        input_border = 0x3D3D3D,
        input_focus_border = 0x194D7E,
        input_placeholder = 0x666666,

        -- 列表
        list_bg = 0x1A1A1A,
        list_fg = 0xFFFFFF,
        list_alt_bg = 0x1F1F1F,
        list_selected_bg = 0x194D7E,
        list_selected_fg = 0xFFFFFF,
        list_hover_bg = 0x262626,
        list_header_bg = 0x2D2D2D,
        list_header_fg = 0xFFFFFF,

        -- 滚动条
        scrollbar_bg = 0x2D2D2D,
        scrollbar_fg = 0x4D4D4D,

        -- 菜单
        menu_bg = 0x2D2D2D,
        menu_fg = 0xFFFFFF,
        menu_hover_bg = 0x194D7E,
        menu_separator = 0x3D3D3D,

        -- 工具栏
        toolbar_bg = 0x2D2D2D,
        toolbar_fg = 0xFFFFFF,

        -- 状态栏
        statusbar_bg = 0x1A1A1A,
        statusbar_fg = 0x999999,

        -- 边框
        border = 0x3D3D3D,

        -- 汐源品牌色
        primary = 0x194D7E,     -- 汐蓝
        secondary = 0x2E9E8E,    -- 汐青
        accent = 0xD0832A,      -- 汐橙
        success = 0x52A853,      -- 汐绿
        warning = 0xD0A72A,      -- 汐黄
        danger = 0xC43C3C,       -- 汐红
        info = 0x3D8ECE,         -- 汐蓝

        -- 链接
        link = 0x5D9ECE,
        link_hover = 0x7EB8E8,
    },

    -- 字体
    fonts = {
        default = "Segoe UI, SF Pro Display, -apple-system, sans-serif",
        mono = "SF Mono, Menlo, Monaco, Consolas, monospace",
    },

    -- 字体大小
    font_sizes = {
        xs = 10,
        sm = 12,
        md = 14,
        lg = 16,
        xl = 18,
        xxl = 24,
    },

    -- 间距
    spacing = {
        xs = 2,
        sm = 4,
        md = 8,
        lg = 16,
        xl = 24,
    },

    -- 圆角
    border_radius = {
        sm = 2,
        md = 4,
        lg = 8,
        full = 9999,
    },
}

-- ============================================
-- Light 主题
-- ============================================

_M.light = {
    name = "Light",
    description = "汐源邮箱浅色主题",

    colors = {
        -- 基础
        bg = 0xFFFFFF,
        fg = 0x1A1A1A,

        -- 窗口
        window_bg = 0xFFFFFF,
        window_fg = 0x1A1A1A,
        window_border = 0xCCCCCC,
        window_title_bg = 0xF5F5F5,
        window_title_fg = 0x1A1A1A,

        -- 按钮
        button_bg = 0xF0F0F0,
        button_fg = 0x1A1A1A,
        button_hover_bg = 0xE0E0E0,
        button_hover_fg = 0x1A1A1A,
        button_active_bg = 0x194D7E,
        button_active_fg = 0xFFFFFF,
        button_disabled_bg = 0xF5F5F5,
        button_disabled_fg = 0x999999,

        -- 输入框
        input_bg = 0xFFFFFF,
        input_fg = 0x1A1A1A,
        input_border = 0xCCCCCC,
        input_focus_border = 0x194D7E,
        input_placeholder = 0x999999,

        -- 列表
        list_bg = 0xFFFFFF,
        list_fg = 0x1A1A1A,
        list_alt_bg = 0xF8F8F8,
        list_selected_bg = 0x194D7E,
        list_selected_fg = 0xFFFFFF,
        list_hover_bg = 0xF0F0F0,
        list_header_bg = 0xF5F5F5,
        list_header_fg = 0x1A1A1A,

        -- 滚动条
        scrollbar_bg = 0xF0F0F0,
        scrollbar_fg = 0xCCCCCC,

        -- 菜单
        menu_bg = 0xFFFFFF,
        menu_fg = 0x1A1A1A,
        menu_hover_bg = 0xF0F0F0,
        menu_separator = 0xE0E0E0,

        -- 工具栏
        toolbar_bg = 0xF5F5F5,
        toolbar_fg = 0x1A1A1A,

        -- 状态栏
        statusbar_bg = 0xF5F5F5,
        statusbar_fg = 0x666666,

        -- 边框
        border = 0xCCCCCC,

        -- 汐源品牌色
        primary = 0x194D7E,
        secondary = 0x2E9E8E,
        accent = 0xD0832A,
        success = 0x52A853,
        warning = 0xD0A72A,
        danger = 0xC43C3C,
        info = 0x3D8ECE,

        -- 链接
        link = 0x194D7E,
        link_hover = 0x2E6DAE,
    },

    fonts = _M.proton.fonts,
    font_sizes = _M.proton.font_sizes,
    spacing = _M.proton.spacing,
    border_radius = _M.proton.border_radius,
}

-- ============================================
-- Dark 主题
-- ============================================

_M.dark = {
    name = "Dark",
    description = "汐源邮箱深色主题",

    colors = {
        -- 基础
        bg = 0x121212,
        fg = 0xFFFFFF,

        -- 窗口
        window_bg = 0x1E1E1E,
        window_fg = 0xFFFFFF,
        window_border = 0x3D3D3D,
        window_title_bg = 0x2D2D2D,
        window_title_fg = 0xFFFFFF,

        -- 按钮
        button_bg = 0x2D2D2D,
        button_fg = 0xFFFFFF,
        button_hover_bg = 0x3D3D3D,
        button_hover_fg = 0xFFFFFF,
        button_active_bg = 0x194D7E,
        button_active_fg = 0xFFFFFF,
        button_disabled_bg = 0x1E1E1E,
        button_disabled_fg = 0x666666,

        -- 输入框
        input_bg = 0x1E1E1E,
        input_fg = 0xFFFFFF,
        input_border = 0x3D3D3D,
        input_focus_border = 0x194D7E,
        input_placeholder = 0x666666,

        -- 列表
        list_bg = 0x1E1E1E,
        list_fg = 0xFFFFFF,
        list_alt_bg = 0x262626,
        list_selected_bg = 0x194D7E,
        list_selected_fg = 0xFFFFFF,
        list_hover_bg = 0x2D2D2D,
        list_header_bg = 0x2D2D2D,
        list_header_fg = 0xFFFFFF,

        -- 滚动条
        scrollbar_bg = 0x2D2D2D,
        scrollbar_fg = 0x4D4D4D,

        -- 菜单
        menu_bg = 0x2D2D2D,
        menu_fg = 0xFFFFFF,
        menu_hover_bg = 0x194D7E,
        menu_separator = 0x3D3D3D,

        -- 工具栏
        toolbar_bg = 0x2D2D2D,
        toolbar_fg = 0xFFFFFF,

        -- 状态栏
        statusbar_bg = 0x1E1E1E,
        statusbar_fg = 0x999999,

        -- 边框
        border = 0x3D3D3D,

        -- 汐源品牌色
        primary = 0x194D7E,
        secondary = 0x2E9E8E,
        accent = 0xD0832A,
        success = 0x52A853,
        warning = 0xD0A72A,
        danger = 0xC43C3C,
        info = 0x3D8ECE,

        -- 链接
        link = 0x5D9ECE,
        link_hover = 0x7EB8E8,
    },

    fonts = _M.proton.fonts,
    font_sizes = _M.proton.font_sizes,
    spacing = _M.proton.spacing,
    border_radius = _M.proton.border_radius,
}

-- ============================================
-- 获取主题
-- ============================================

_M.themes = {
    proton = _M.proton,
    light = _M.light,
    dark = _M.dark,
}

_M.default_theme = "proton"

function _M.get(name)
    if not name then
        name = _M.default_theme
    end

    return _M.themes[name] or _M.proton
end

function _M.set(name)
    if _M.themes[name] then
        _M.default_theme = name
        return true
    end
    return false
end

function _M.list()
    local themes = {}
    for name, theme in pairs(_M.themes) do
        table.insert(themes, {
            name = name,
            title = theme.name,
            description = theme.description,
        })
    end
    return themes
end

return _M
