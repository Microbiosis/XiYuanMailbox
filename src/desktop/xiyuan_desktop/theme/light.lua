--[[
  theme/light.lua - 浅色主题

  汐源邮箱浅色主题配置
]]

local Theme = {}

-- 主题信息
Theme.name = "汐光"
Theme.display_name = "汐光 (Light)"
Theme.description = "清澈明亮的浅色主题"
Theme.author = "XiYuan Team"
Theme.version = "1.0.0"

-- 基础颜色
Theme.colors = {
    -- 汐源品牌色
    primary = "#194D7E",       -- 汐蓝
    primary_light = "#2E6DA4",
    primary_dark = "#123B5C",
    secondary = "#2E8B8B",     -- 汐青
    accent = "#FF7F50",        -- 汐橙

    -- 背景色
    background = "#FFFFFF",
    background_alt = "#F5F5F5",
    background_hover = "#EBEBEB",
    background_active = "#E0E0E0",
    background_disabled = "#F0F0F0",

    -- 前景色
    foreground = "#1A1A1A",
    foreground_alt = "#666666",
    foreground_hover = "#000000",
    foreground_disabled = "#A0A0A0",

    -- 边框色
    border = "#D0D0D0",
    border_focus = "#194D7E",
    border_hover = "#A0A0A0",
    border_disabled = "#E0E0E0",

    -- 状态色
    success = "#28A745",
    warning = "#FFC107",
    error = "#DC3545",
    info = "#17A2B8",

    -- 文本颜色
    text = "#1A1A1A",
    text_alt = "#666666",
    text_disabled = "#A0A0A0",
    text_inverse = "#FFFFFF",
    text_link = "#194D7E",
    text_link_hover = "#2E8B8B",

    -- 滚动条
    scrollbar = "#C0C0C0",
    scrollbar_hover = "#A0A0A0",
    scrollbar_active = "#808080",

    -- 选择
    selection = "#194D7E",
    selection_text = "#FFFFFF",

    -- 表格
    table_header = "#F5F5F5",
    table_row_alt = "#FAFAFA",
    table_row_hover = "#F0F0F0",
    table_grid = "#E0E0E0",

    -- 对话框
    overlay = "rgba(0, 0, 0, 0.4)",

    -- 输入框
    input_background = "#FFFFFF",
    input_border = "#D0D0D0",
    input_focus = "#194D7E",
    input_placeholder = "#A0A0A0",

    -- 按钮
    button_primary_bg = "#194D7E",
    button_primary_fg = "#FFFFFF",
    button_primary_hover = "#2E6DA4",
    button_primary_pressed = "#123B5C",

    button_secondary_bg = "#E0E0E0",
    button_secondary_fg = "#1A1A1A",
    button_secondary_hover = "#D0D0D0",
    button_secondary_pressed = "#C0C0C0",

    -- 菜单
    menu_background = "#FFFFFF",
    menu_hover = "#E0E0E0",
    menu_separator = "#D0D0D0",

    -- 工具提示
    tooltip_background = "#FFFFE0",
    tooltip_border = "#808080",
    tooltip_text = "#000000",

    -- 窗口
    window_title_bg = "#F0F0F0",
    window_title_fg = "#1A1A1A",
    window_border = "#A0A0A0",

    -- 选项卡
    tab_bg = "#E0E0E0",
    tab_bg_selected = "#FFFFFF",
    tab_bg_hover = "#D0D0D0",
    tab_fg = "#666666",
    tab_fg_selected = "#1A1A1A",

    -- 分隔符
    separator = "#D0D0D0",

    -- 图标
    icon = "#666666",
    icon_hover = "#333333",
    icon_active = "#194D7E",
    icon_disabled = "#C0C0C0",
}

-- 字体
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

-- 尺寸
Theme.sizes = {
    -- 边框
    border_width = 1,
    border_radius = 4,
    border_radius_small = 2,

    -- 内边距
    padding_tiny = 4,
    padding_small = 8,
    padding_medium = 12,
    padding_large = 16,

    -- 间距
    spacing_tiny = 4,
    spacing_small = 8,
    spacing_medium = 12,
    spacing_large = 16,
    spacing_xlarge = 24,

    -- 组件尺寸
    button_height = 32,
    input_height = 32,
    toolbar_height = 40,
    menubar_height = 28,
    tab_height = 32,
    list_item_height = 28,
    tree_item_height = 24,
    scrollbar_width = 12,

    -- 窗口
    window_title_height = 32,
    window_border_width = 1,

    -- 字体大小
    font_size_tiny = 10,
    font_size_small = 12,
    font_size_medium = 14,
    font_size_large = 16,
    font_size_xlarge = 18,
}

-- 阴影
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
        color = "rgba(0, 0, 0, 0.1)",
    },
    medium = {
        x = 0,
        y = 2,
        blur = 6,
        spread = 0,
        color = "rgba(0, 0, 0, 0.15)",
    },
    large = {
        x = 0,
        y = 4,
        blur = 12,
        spread = 0,
        color = "rgba(0, 0, 0, 0.2)",
    },
    modal = {
        x = 0,
        y = 8,
        blur = 24,
        spread = 0,
        color = "rgba(0, 0, 0, 0.3)",
    },
}

-- 动画
Theme.animations = {
    duration_fast = 100,
    duration_normal = 200,
    duration_slow = 300,

    easing_default = "ease-out",
    easing_bounce = "cubic-bezier(0.68, -0.55, 0.265, 1.55)",
    easing_smooth = "cubic-bezier(0.4, 0, 0.2, 1)",
}

-- 光标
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

-- 图标主题 (使用系统图标)
Theme.icons = {
    style = "system",  -- system, material, feather
    size = {
        small = 16,
        medium = 20,
        large = 24,
    },
}

-- 特定组件样式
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

-- 邮件列表特定颜色
Theme.mail = {
    unread = {
        background = "#FFFFFF",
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
        background = "#E8F4E8",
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
    background = "#F8F8F8",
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
    background = "#F0F0F0",
    foreground = Theme.colors.foreground_alt,
    height = 24,
    border = Theme.colors.border,
}

-- 工具栏
Theme.toolbar = {
    background = "#F5F5F5",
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
    quote_background = "#FFFDE7",
    quote_border = "#FFE082",
    code_background = "#F5F5F5",
    code_border = Theme.colors.border,
    signature_background = "#F8F8F8",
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
    -- 是否使用平滑滚动
    smooth_scroll = true,

    -- 是否使用动画
    animations_enabled = true,

    -- 是否使用图标字体
    use_icon_font = true,

    -- 焦点指示器样式
    focus_ring = {
        style = "outline",
        width = 2,
        color = Theme.colors.border_focus,
        offset = 2,
    },

    -- 选中效果
    selection_style = "background",  -- background, outline, both

    -- 滚动条样式
    scrollbar_style = "normal",  -- normal, overlay, none
}

return Theme
