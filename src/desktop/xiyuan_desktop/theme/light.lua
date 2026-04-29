--[[
  xiyuan_desktop/theme/light.lua - Light 主题

  清爽明亮的浅色主题
]]

return {
    name = "Light",
    description = "清爽明亮的浅色主题",

    -- 颜色
    colors = {
        -- 主色
        primary = "#0066CC",
        primary_light = "#0088FF",
        primary_dark = "#0052A3",

        -- 辅助色
        secondary = "#00AA88",
        secondary_light = "#00CC99",
        secondary_dark = "#008866",

        -- 强调色
        accent = "#FF6600",
        accent_light = "#FF8833",
        accent_dark = "#CC5500",

        -- 背景色
        background = "#FFFFFF",
        background_secondary = "#F8F9FA",
        background_tertiary = "#E9ECEF",

        -- 文字色
        text_primary = "#212529",
        text_secondary = "#495057",
        text_tertiary = "#868E96",
        text_inverse = "#FFFFFF",

        -- 边框色
        border = "#DEE2E6",
        border_light = "#E9ECEF",
        border_focus = "#0066CC",

        -- 状态色
        success = "#28A745",
        warning = "#FFC107",
        error = "#DC3545",
        info = "#17A2B8",

        -- 功能色
        unread = "#0066CC",
        starred = "#FFD700",
        draft = "#6C757D",
        spam = "#DC3545",
        trash = "#ADB5BD",

        -- 窗口色
        title_bar = "#F8F9FA",
        title_bar_text = "#212529",
        sidebar = "#F8F9FA",
        sidebar_hover = "#E9ECEF",
        sidebar_active = "#CCE5FF",

        -- 列表色
        list_hover = "#F8F9FA",
        list_selected = "#E7F1FF",
        list_striped = "#FDFDFD",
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
        md = "0 4px 6px rgba(0, 0, 0, 0.08)",
        lg = "0 10px 15px rgba(0, 0, 0, 0.1)",
        xl = "0 20px 25px rgba(0, 0, 0, 0.12)",
        inner = "inset 0 2px 4px rgba(0, 0, 0, 0.04)",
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
            overlay = "rgba(0, 0, 0, 0.4)",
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
