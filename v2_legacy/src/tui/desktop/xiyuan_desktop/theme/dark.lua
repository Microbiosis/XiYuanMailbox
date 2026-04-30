--[[
  theme/dark.lua - 深色主题

  汐源邮箱深色主题配置
]]

local Theme = {}

-- 主题信息
Theme.name = "汐夜"
Theme.display_name = "汐夜 (Dark)"
Theme.description = "深邃优雅的深色主题"
Theme.author = "XiYuan Team"
Theme.version = "1.0.0"

-- 基础颜色 (深色主题)
Theme.colors = {
    -- 汐源品牌色 (深色模式下更亮)
    primary = "#4A90D9",       -- 汐蓝 (亮色)
    primary_light = "#6AA8E8",
    primary_dark = "#2A6CB8",
    secondary = "#5DC0C0",     -- 汐青 (亮色)
    accent = "#FF9A70",        -- 汐橙 (亮色)

    -- 背景色
    background = "#1E1E1E",
    background_alt = "#252526",
    background_hover = "#2D2D2D",
    background_active = "#3C3C3C",
    background_disabled = "#2A2A2A",

    -- 前景色
    foreground = "#E0E0E0",
    foreground_alt = "#A0A0A0",
    foreground_hover = "#FFFFFF",
    foreground_disabled = "#606060",

    -- 边框色
    border = "#3D3D3D",
    border_focus = "#4A90D9",
    border_hover = "#505050",
    border_disabled = "#333333",

    -- 状态色
    success = "#4CAF50",
    warning = "#FFC107",
    error = "#F44336",
    info = "#2196F3",

    -- 文本颜色
    text = "#E0E0E0",
    text_alt = "#A0A0A0",
    text_disabled = "#606060",
    text_inverse = "#1E1E1E",
    text_link = "#6AA8E8",
    text_link_hover = "#8AC4F0",

    -- 滚动条
    scrollbar = "#404040",
    scrollbar_hover = "#505050",
    scrollbar_active = "#606060",

    -- 选择
    selection = "#264F78",
    selection_text = "#FFFFFF",

    -- 表格
    table_header = "#2D2D2D",
    table_row_alt = "#252526",
    table_row_hover = "#2D2D2D",
    table_grid = "#3D3D3D",

    -- 对话框
    overlay = "rgba(0, 0, 0, 0.6)",

    -- 输入框
    input_background = "#2D2D2D",
    input_border = "#3D3D3D",
    input_focus = "#4A90D9",
    input_placeholder = "#606060",

    -- 按钮
    button_primary_bg = "#4A90D9",
    button_primary_fg = "#FFFFFF",
    button_primary_hover = "#6AA8E8",
    button_primary_pressed = "#2A6CB8",

    button_secondary_bg = "#3D3D3D",
    button_secondary_fg = "#E0E0E0",
    button_secondary_hover = "#4D4D4D",
    button_secondary_pressed = "#2D2D2D",

    -- 菜单
    menu_background = "#252526",
    menu_hover = "#3D3D3D",
    menu_separator = "#3D3D3D",

    -- 工具提示
    tooltip_background = "#3D3D3D",
    tooltip_border = "#505050",
    tooltip_text = "#E0E0E0",

    -- 窗口
    window_title_bg = "#2D2D2D",
    window_title_fg = "#E0E0E0",
    window_border = "#3D3D3D",

    -- 选项卡
    tab_bg = "#2D2D2D",
    tab_bg_selected = "#1E1E1E",
    tab_bg_hover = "#353535",
    tab_fg = "#A0A0A0",
    tab_fg_selected = "#E0E0E0",

    -- 分隔符
    separator = "#3D3D3D",

    -- 图标
    icon = "#A0A0A0",
    icon_hover = "#E0E0E0",
    icon_active = "#6AA8E8",
    icon_disabled = "#505050",
}

-- 字体 (保持与浅色主题一致)
Theme.fonts = {
    default = {
        family = "Segoe UI, -apple-system, sans-serif",
        size = 14,
    },
    heading = {
        family = "Segoe UI, -apple-system, sans-serif",
        size = 18,
        weight = "bold",
    },
    subheading = {
        family = "Segoe UI, -apple-system, sans-serif",
        size = 16,
        weight = "semibold",
    },
    caption = {
        family = "Segoe UI, -apple-system, sans-serif",
        size = 12,
    },
    code = {
        family = "Consolas, Monaco, monospace",
        size = 13,
    },
    emoji = {
        family = "Segoe UI Emoji, Apple Color Emoji, Noto Color Emoji, sans-serif",
        size = 14,
    },
}

-- 尺寸 (与浅色主题一致)
Theme.sizes = {
    border_width = 1,
    border_radius = 4,
    border_radius_small = 2,

    padding_tiny = 4,
    padding_small = 8,
    padding_medium = 12,
    padding_large = 16,

    spacing_tiny = 4,
    spacing_small = 8,
    spacing_medium = 12,
    spacing_large = 16,
    spacing_xlarge = 24,

    button_height = 32,
    input_height = 32,
    toolbar_height = 40,
    menubar_height = 28,
    tab_height = 32,
    list_item_height = 28,
    tree_item_height = 24,
    scrollbar_width = 12,

    window_title_height = 32,
    window_border_width = 1,

    font_size_tiny = 10,
    font_size_small = 12,
    font_size_medium = 14,
    font_size_large = 16,
    font_size_xlarge = 18,
}

-- 阴影 (深色主题阴影更暗)
Theme.shadows = {
    none = {
        x = 0,
        y = 0,
        blur = 0,
        spread = 0,
        color = "transparent",
    },
    small = {
        x = 0,
        y = 1,
        blur = 3,
        spread = 0,
        color = "rgba(0, 0, 0, 0.3)",
    },
    medium = {
        x = 0,
        y = 2,
        blur = 6,
        spread = 0,
        color = "rgba(0, 0, 0, 0.4)",
    },
    large = {
        x = 0,
        y = 4,
        blur = 12,
        spread = 0,
        color = "rgba(0, 0, 0, 0.5)",
    },
    modal = {
        x = 0,
        y = 8,
        blur = 24,
        spread = 0,
        color = "rgba(0, 0, 0, 0.7)",
    },
}

-- 动画 (与浅色主题一致)
Theme.animations = {
    duration_fast = 100,
    duration_normal = 200,
    duration_slow = 300,

    easing_default = "ease-out",
    easing_bounce = "cubic-bezier(0.68, -0.55, 0.265, 1.55)",
    easing_smooth = "cubic-bezier(0.4, 0, 0.2, 1)",
}

-- 光标 (与浅色主题一致)
Theme.cursors = {
    default = "default",
    pointer = "pointer",
    hand = "hand",
    crosshair = "crosshair",
    text = "text",
    wait = "wait",
    help = "help",
    move = "move",
    resize_nwse = "nwse-resize",
    resize_nesw = "nesw-resize",
    resize_ns = "ns-resize",
    resize_ew = "ew-resize",
}

-- 图标主题
Theme.icons = {
    style = "system",
    size = {
        small = 16,
        medium = 20,
        large = 24,
    },
}

-- 特定组件样式 (深色主题适配)
Theme.components = {
    button = {
        primary = {
            background = Theme.colors.button_primary_bg,
            foreground = Theme.colors.button_primary_fg,
            border = "transparent",
            hover_background = Theme.colors.button_primary_hover,
            pressed_background = Theme.colors.button_primary_pressed,
        },
        secondary = {
            background = Theme.colors.button_secondary_bg,
            foreground = Theme.colors.button_secondary_fg,
            border = Theme.colors.border,
            hover_background = Theme.colors.button_secondary_hover,
            pressed_background = Theme.colors.button_secondary_pressed,
        },
        disabled = {
            background = Theme.colors.background_disabled,
            foreground = Theme.colors.foreground_disabled,
            border = Theme.colors.border_disabled,
        },
    },

    input = {
        background = Theme.colors.input_background,
        foreground = Theme.colors.foreground,
        border = Theme.colors.input_border,
        focus_border = Theme.colors.input_focus,
        placeholder = Theme.colors.input_placeholder,
        disabled_background = Theme.colors.background_disabled,
    },

    checkbox = {
        unchecked_border = Theme.colors.border,
        checked_fill = Theme.colors.primary,
        checked_mark = "#FFFFFF",
        indeterminate_fill = Theme.colors.secondary,
    },

    list = {
        background = Theme.colors.background,
        alternate_row = Theme.colors.table_row_alt,
        hover_row = Theme.colors.table_row_hover,
        selected_row = Theme.colors.selection,
        selected_text = Theme.colors.selection_text,
    },

    tree = {
        background = Theme.colors.background,
        hover_node = Theme.colors.background_hover,
        selected_node = Theme.colors.selection,
        selected_text = Theme.colors.selection_text,
        connector = Theme.colors.border,
        expander_hover = Theme.colors.foreground_hover,
    },

    dialog = {
        background = Theme.colors.background,
        title_bar = Theme.colors.window_title_bg,
        overlay = Theme.colors.overlay,
    },
}

-- 邮件列表特定颜色 (深色主题)
Theme.mail = {
    unread = {
        background = Theme.colors.background,
        foreground = Theme.colors.foreground,
        font_weight = "bold",
    },
    read = {
        background = Theme.colors.background_alt,
        foreground = Theme.colors.foreground_alt,
        font_weight = "normal",
    },
    starred = {
        star_color = "#FFD700",
    },
    attachment = {
        icon_color = Theme.colors.secondary,
    },
    sender_me = {
        background = "#1E3A1E",
    },
    thread_expanded = {
        background = Theme.colors.background_alt,
    },
    thread_collapsed = {
        background = Theme.colors.background,
    },
}

-- 侧边栏
Theme.sidebar = {
    background = "#191919",
    width = 240,
    min_width = 180,
    max_width = 400,
    divider = Theme.colors.separator,
}

-- 主内容区
Theme.content = {
    background = Theme.colors.background,
}

-- 状态栏
Theme.statusbar = {
    background = "#191919",
    foreground = Theme.colors.foreground_alt,
    height = 24,
    border = Theme.colors.border,
}

-- 工具栏
Theme.toolbar = {
    background = "#252526",
    foreground = Theme.colors.foreground,
    height = 40,
    border = Theme.colors.border,
    button_spacing = 4,
}

-- 邮件内容查看器
Theme.mailviewer = {
    header_background = Theme.colors.background_alt,
    header_border = Theme.colors.border,
    body_background = Theme.colors.background,
    body_text = Theme.colors.foreground,
    link_color = Theme.colors.text_link,
    quote_background = "#2D2A1E",
    quote_border = "#5C4D32",
    code_background = "#2D2D2D",
    code_border = Theme.colors.border,
    signature_background = "#191919",
}

-- 搜索
Theme.search = {
    background = Theme.colors.input_background,
    border = Theme.colors.input_border,
    focus_border = Theme.colors.input_focus,
    placeholder = Theme.colors.input_placeholder,
    icon = Theme.colors.icon,
    results_background = Theme.colors.background,
    results_hover = Theme.colors.background_hover,
    results_selected = Theme.colors.selection,
    results_selected_text = Theme.colors.selection_text,
}

-- 高级配置
Theme.advanced = {
    smooth_scroll = true,
    animations_enabled = true,
    use_icon_font = true,

    focus_ring = {
        style = "outline",
        width = 2,
        color = Theme.colors.border_focus,
        offset = 2,
    },

    selection_style = "background",

    scrollbar_style = "normal",
}

return Theme
