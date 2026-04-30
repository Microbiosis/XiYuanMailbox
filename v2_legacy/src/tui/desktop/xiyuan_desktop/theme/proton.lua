--[[
  xiyuan_desktop/theme/proton.lua - Proton Mail 主题

  现代简洁的 Proton Mail 风格主题
]]

return {
    name = "Proton Mail",
    description = "现代简洁的 Proton Mail 风格主题",

    -- 颜色
    colors = {
        -- 主色 - 汐蓝
        primary = "#194D7E",
        primary_light = "#2E6BA8",
        primary_dark = "#0F3660",

        -- 辅助色 - 汐青
        secondary = "#2E8B8B",
        secondary_light = "#4BA8A8",
        secondary_dark = "#1F6666",

        -- 强调色 - 汐橙
        accent = "#FF7F50",
        accent_light = "#FFA07A",
        accent_dark = "#E06644",

        -- 背景色
        background = "#FFFFFF",
        background_secondary = "#F5F7FA",
        background_tertiary = "#E8ECF0",

        -- 文字色
        text_primary = "#1A1A2E",
        text_secondary = "#4A5568",
        text_tertiary = "#718096",
        text_inverse = "#FFFFFF",

        -- 边框色
        border = "#E2E8F0",
        border_light = "#EDF2F7",
        border_focus = "#194D7E",

        -- 状态色
        success = "#38A169",
        warning = "#D69E2E",
        error = "#E53E3E",
        info = "#3182CE",

        -- 功能色
        unread = "#194D7E",
        starred = "#FFB800",
        draft = "#718096",
        spam = "#E53E3E",
        trash = "#A0AEC0",

        -- 窗口色
        title_bar = "#194D7E",
        title_bar_text = "#FFFFFF",
        sidebar = "#F5F7FA",
        sidebar_hover = "#E8ECF0",
        sidebar_active = "#DBEAFE",

        -- 列表色
        list_hover = "#F7FAFC",
        list_selected = "#EBF8FF",
        list_striped = "#FAFAFA",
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

    -- 阴影
    shadows = {
        none = "none",
        sm = "0 1px 2px rgba(0, 0, 0, 0.05)",
        md = "0 4px 6px rgba(0, 0, 0, 0.1)",
        lg = "0 10px 15px rgba(0, 0, 0, 0.1)",
        xl = "0 20px 25px rgba(0, 0, 0, 0.15)",
        inner = "inset 0 2px 4px rgba(0, 0, 0, 0.06)",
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
            overlay = "rgba(0, 0, 0, 0.5)",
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
