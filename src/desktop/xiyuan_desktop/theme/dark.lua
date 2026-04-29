--[[
  xiyuan_desktop/theme/dark.lua - Dark 主题

  护眼舒适的深色主题
]]

return {
    name = "Dark",
    description = "护眼舒适的深色主题",

    -- 颜色
    colors = {
        -- 主色 - 深色主题用更亮的蓝色
        primary = "#4A9EFF",
        primary_light = "#6BB3FF",
        primary_dark = "#2B7DE9",

        -- 辅助色
        secondary = "#3DD9C4",
        secondary_light = "#5EE4D1",
        secondary_dark = "#2AB3A6",

        -- 强调色
        accent = "#FF8C66",
        accent_light = "#FFAA88",
        accent_dark = "#E67355",

        -- 背景色
        background = "#1A1A2E",
        background_secondary = "#252540",
        background_tertiary = "#303050",

        -- 文字色
        text_primary = "#E4E4E7",
        text_secondary = "#A1A1AA",
        text_tertiary = "#71717A",
        text_inverse = "#1A1A2E",

        -- 边框色
        border = "#3F3F50",
        border_light = "#303040",
        border_focus = "#4A9EFF",

        -- 状态色
        success = "#4ADE80",
        warning = "#FACC15",
        error = "#F87171",
        info = "#60A5FA",

        -- 功能色
        unread = "#4A9EFF",
        starred = "#FFD700",
        draft = "#A1A1AA",
        spam = "#F87171",
        trash = "#71717A",

        -- 窗口色
        title_bar = "#252540",
        title_bar_text = "#E4E4E7",
        sidebar = "#1F1F35",
        sidebar_hover = "#2A2A45",
        sidebar_active = "#3B3B60",

        -- 列表色
        list_hover = "#252540",
        list_selected = "#303050",
        list_striped = "#1E1E35",
    },

    -- 字体
    fonts = {
        family = {
            primary = "Segoe UI, SF Pro, -apple-system, BlinkMacSystemFont, sans-serif",
            monospace = "Consolas, Monaco, Courier New, monospace",
            emoji = "Noto Color Emoji, Apple Color Emoji, sans-serif",
        },
        size = {
            xs = "11px",
            sm = "12px",
            base = "14px",
            lg = "16px",
            xl = "18px",
            "2xl" = "24px",
            "3xl" = "30px",
        },
        weight = {
            normal = "400",
            medium = "500",
            semibold = "600",
            bold = "700",
        },
        line_height = {
            tight = "1.25",
            normal = "1.5",
            relaxed = "1.75",
        },
    },

    -- 间距
    spacing = {
        xs = "2px",
        sm = "4px",
        md = "8px",
        lg = "16px",
        xl = "24px",
        "2xl" = "32px",
        "3xl" = "48px",
    },

    -- 圆角
    border_radius = {
        none = "0px",
        sm = "2px",
        md = "4px",
        lg = "8px",
        xl = "12px",
        full = "9999px",
    },

    -- 阴影 - 深色主题使用更柔和的阴影
    shadows = {
        none = "none",
        sm = "0 1px 2px rgba(0, 0, 0, 0.3)",
        md = "0 4px 6px rgba(0, 0, 0, 0.4)",
        lg = "0 10px 15px rgba(0, 0, 0, 0.5)",
        xl = "0 20px 25px rgba(0, 0, 0, 0.6)",
        inner = "inset 0 2px 4px rgba(0, 0, 0, 0.2)",
    },

    -- 过渡
    transitions = {
        fast = "0.1s ease",
        normal = "0.2s ease",
        slow = "0.3s ease",
    },

    -- 图标尺寸
    icons = {
        xs = "12px",
        sm = "16px",
        md = "20px",
        lg = "24px",
        xl = "32px",
        "2xl" = "48px",
    },

    -- 组件样式
    components = {
        button = {
            padding = "8px 16px",
            font_size = "14px",
            border_radius = "4px",
            font_weight = "500",
        },
        input = {
            padding = "8px 12px",
            font_size = "14px",
            border_radius = "4px",
        },
        card = {
            padding = "16px",
            border_radius = "8px",
            shadow = "sm",
        },
        modal = {
            overlay = "rgba(0, 0, 0, 0.7)",
            border_radius = "12px",
            shadow = "lg",
        },
        list = {
            item_height = "44px",
            item_padding = "12px 16px",
        },
        toolbar = {
            height = "48px",
            padding = "8px 16px",
        },
        sidebar = {
            width = "240px",
            width_collapsed = "56px",
        },
    },
}
