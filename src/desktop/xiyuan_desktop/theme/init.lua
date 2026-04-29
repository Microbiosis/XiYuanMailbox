--[[
  xiyuan_desktop/theme/init.lua - 主题系统入口

  汐源邮箱主题模块，提供统一的主题管理接口
]]

local xiyuan_theme = {
    version = "2.0.0",

    -- 可用主题
    themes = {
        proton = true,
        light = true,
        dark = true,
    },

    -- 当前主题
    current = "proton",
}

-- 加载器
local loader = {}

-- ============================================
-- Proton 主题（默认）
-- ============================================

local proton_theme = {
    name = "Proton Mail",
    description = "现代简洁的 Proton Mail 风格主题",

    -- 颜色
    colors = {
        -- 主色
        primary = "#194D7E",        -- 汐蓝
        primary_light = "#2E6BA8",
        primary_dark = "#0F3660",

        -- 辅助色
        secondary = "#2E8B8B",      -- 汐青
        secondary_light = "#4BA8A8",
        secondary_dark = "#1F6666",

        -- 强调色
        accent = "#FF7F50",       -- 汐橙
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
            primary = "Segoe UI, SF Pro, -apple-system, sans-serif",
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
        },
    },
}

-- ============================================
-- Light 主题
-- ============================================

local light_theme = {
    name = "Light",
    description = "清爽明亮的浅色主题",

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

    -- 字体 - 继承自 proton
    fonts = proton_theme.fonts,

    -- 间距 - 继承自 proton
    spacing = proton_theme.spacing,

    -- 圆角 - 继承自 proton
    border_radius = proton_theme.border_radius,

    -- 阴影 - 继承自 proton
    shadows = proton_theme.shadows,

    -- 过渡 - 继承自 proton
    transitions = proton_theme.transitions,

    -- 图标尺寸 - 继承自 proton
    icons = proton_theme.icons,

    -- 组件样式
    components = proton_theme.components,
}

-- ============================================
-- Dark 主题
-- ============================================

local dark_theme = {
    name = "Dark",
    description = "护眼舒适的深色主题",

    colors = {
        -- 主色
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

    -- 字体 - 继承自 proton
    fonts = proton_theme.fonts,

    -- 间距 - 继承自 proton
    spacing = proton_theme.spacing,

    -- 圆角 - 继承自 proton
    border_radius = proton_theme.border_radius,

    -- 阴影 - 深色主题阴影更柔和
    shadows = {
        none = "none",
        sm = "0 1px 2px rgba(0, 0, 0, 0.3)",
        md = "0 4px 6px rgba(0, 0, 0, 0.4)",
        lg = "0 10px 15px rgba(0, 0, 0, 0.5)",
        xl = "0 20px 25px rgba(0, 0, 0, 0.6)",
        inner = "inset 0 2px 4px rgba(0, 0, 0, 0.2)",
    },

    -- 过渡 - 继承自 proton
    transitions = proton_theme.transitions,

    -- 图标尺寸 - 继承自 proton
    icons = proton_theme.icons,

    -- 组件样式
    components = proton_theme.components,
}

-- ============================================
-- 主题管理器
-- ============================================

local ThemeManager = {}
ThemeManager.__index = ThemeManager

-- 主题映射
local themes = {
    proton = proton_theme,
    light = light_theme,
    dark = dark_theme,
}

-- 创建主题管理器实例
function xiyuan_theme.new()
    local self = setmetatable({}, ThemeManager)
    self.current_theme = proton_theme
    self.current_name = "proton"
    self.listeners = {}
    return self
end

-- 获取主题
function ThemeManager:get()
    return self.current_theme
end

-- 获取主题名称
function ThemeManager:get_name()
    return self.current_name
end

-- 设置主题
function ThemeManager:set(name)
    local theme = themes[name]
    if not theme then
        return false, "Unknown theme: " .. name
    end

    self.current_theme = theme
    self.current_name = name

    -- 触发变更事件
    self:_emit("change", {
        theme = theme,
        name = name,
    })

    return true
end

-- 获取颜色
function ThemeManager:color(key)
    return self.current_theme.colors[key]
end

-- 获取字体
function ThemeManager:font(key)
    if self.current_theme.fonts.family[key] then
        return self.current_theme.fonts.family[key]
    elseif self.current_theme.fonts.size[key] then
        return self.current_theme.fonts.size[key]
    elseif self.current_theme.fonts.weight[key] then
        return self.current_theme.fonts.weight[key]
    end
    return nil
end

-- 生成 CSS 变量
function ThemeManager:to_css_variables(prefix)
    prefix = prefix or ""
    local css = {}

    -- 颜色
    for key, value in pairs(self.current_theme.colors) do
        table.insert(css, string.format("--%scolor-%s: %s;", prefix, key, value))
    end

    -- 字体
    for key, value in pairs(self.current_theme.fonts.family) do
        table.insert(css, string.format("--%sfont-%s: %s;", prefix, key, value))
    end
    for key, value in pairs(self.current_theme.fonts.size) do
        table.insert(css, string.format("--%sfont-size-%s: %s;", prefix, key, value))
    end

    -- 间距
    for key, value in pairs(self.current_theme.spacing) do
        table.insert(css, string.format("--%sspacing-%s: %s;", prefix, key, value))
    end

    -- 圆角
    for key, value in pairs(self.current_theme.border_radius) do
        table.insert(css, string.format("--%sradius-%s: %s;", prefix, key, value))
    end

    -- 阴影
    for key, value in pairs(self.current_theme.shadows) do
        table.insert(css, string.format("--%sshadow-%s: %s;", prefix, key, value))
    end

    return table.concat(css, "\n")
end

-- 生成完整 CSS
function ThemeManager:to_css()
    local vars = self:to_css_variables()

    local css = string.format([[
.xiyuan-theme-%s {
%s
}
]], self.current_name, vars)

    return css
end

-- 监听主题变更
function ThemeManager:on(event, callback)
    if not self.listeners[event] then
        self.listeners[event] = {}
    end
    table.insert(self.listeners[event], callback)
end

-- 触发事件
function ThemeManager:_emit(event, data)
    if self.listeners[event] then
        for _, callback in ipairs(self.listeners[event]) do
            local ok, err = pcall(callback, data)
            if not ok then
                -- 记录错误但不中断
                print("[Theme] Error in listener:", err)
            end
        end
    end
end

-- 获取所有可用主题
function xiyuan_theme.list()
    local list = {}
    for name, theme in pairs(themes) do
        table.insert(list, {
            name = name,
            display_name = theme.name,
            description = theme.description,
        })
    end
    return list
end

-- 获取默认主题
function xiyuan_theme.default()
    return "proton"
end

-- 设置默认主题
function xiyuan_theme.set_default(name)
    if themes[name] then
        xiyuan_theme.default_name = name
        return true
    end
    return false
end

-- 创建主题管理器
xiyuan_theme.manager = xiyuan_theme.new()

return xiyuan_theme
