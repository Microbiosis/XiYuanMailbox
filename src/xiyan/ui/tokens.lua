--[[
XiYuan Design Tokens — 设计令牌系统
灵感来源：Proton Mail 视觉语言
用于统一管理所有颜色、间距、字体、阴影等视觉属性
]]

local tokens = {}

------------------------------------------------------------------------------
-- 色彩
------------------------------------------------------------------------------

tokens.color = {
    -- 品牌紫
    purple = {
        primary    = "109 74 255",   -- #6D4AFF 主色
        hover      = "139 111 255",  -- #8B6FFF hover
        active     = "90 58 219",    -- #5A3ADB active
        light      = "243 240 255",  -- #F3F0FF 淡背景
        bg         = "237 233 255",  -- #EDE9FF 选中背景
    },

    -- 侧边栏（深色）
    sidebar = {
        bg          = "28 27 36",    -- #1C1B24 背景
        fg          = "217 217 227", -- #D9D9E3 前景文字
        selected    = "42 41 51",    -- #2A2933 选中项
        icon        = "142 142 160", -- #8E8EA0 图标
        separator   = "45 44 55",    -- #2D2C37 分隔线
        hover       = "50 49 60",    -- #32313C hover
    },

    -- 内容区（亮色）
    content = {
        bg          = "245 245 247", -- #F5F5F7 页面背景
        card        = "255 255 255", -- #FFFFFF 卡片
        separator   = "229 229 234", -- #E5E5EA 分隔线
        text        = "28 28 30",    -- #1C1C1E 主文字
        secondary   = "142 142 147", -- #8E8E93 次要文字
        title       = "0 0 0",       -- #000000 标题
        placeholder = "174 174 178", -- #AEAEB2 占位符
    },

    -- 暗色内容区
    dark_content = {
        bg          = "22 20 26",    -- #16141A 页面背景
        card        = "28 27 36",    -- #1C1B24 卡片
        separator   = "45 44 55",    -- #2D2C37 分隔线
        text        = "217 217 227", -- #D9D9E3 主文字
        secondary   = "142 142 160", -- #8E8EA0 次要文字
        title       = "255 255 255", -- #FFFFFF 标题
        placeholder = "99 98 110",   -- #63626E 占位符
    },

    -- 功能色
    functional = {
        warning     = "255 107 53",  -- #FF6B35
        success     = "52 199 89",   -- #34C759
        error       = "255 59 48",   -- #FF3B30
        info        = "0 122 255",   -- #007AFF
        star        = "255 184 0",   -- #FFB800
        attachment  = "255 184 0",   -- #FFB800
    },

    -- 邮件状态色
    mail = {
        unread      = "109 74 255",  -- 未读圆点
        read        = "142 142 160", -- 已读
        replied     = "52 199 89",   -- 已回复箭头
        forwarded   = "0 122 255",   -- 已转发箭头
        encrypted   = "52 199 89",   -- 加密锁
        draft       = "255 184 0",   -- 草稿
    },
}

------------------------------------------------------------------------------
-- 间距（4px 基准）
------------------------------------------------------------------------------

tokens.space = {
    unit = 4,

    xs   = 4,    -- 图标内边距
    sm   = 8,    -- 列表项垂直内边距
    md   = 12,   -- 水平内边距
    lg   = 16,   -- 面板内边距
    xl   = 24,   -- 区域间距
    xxl  = 32,   -- 大区域间距
    xxxl = 48,   -- 顶部留白
}

------------------------------------------------------------------------------
-- 圆角
------------------------------------------------------------------------------

tokens.radius = {
    sm   = 6,    -- 按钮、输入框、标签
    md   = 8,    -- 卡片、面板
    lg   = 12,   -- 弹窗
    full = 999,  -- 头像、胶囊
}

------------------------------------------------------------------------------
-- 阴影
------------------------------------------------------------------------------

tokens.shadow = {
    card     = "0 1 3 rgba(0,0,0,.08)",
    hover    = "0 4 12 rgba(0,0,0,.12)",
    dialog   = "0 8 32 rgba(0,0,0,.18)",
}

------------------------------------------------------------------------------
-- 组件尺寸
------------------------------------------------------------------------------

tokens.size = {
    sidebar_width       = 240,
    mail_list_min_width = 360,
    mail_row_height     = 56,
    mail_row_compact    = 40,
    compose_btn_height  = 44,
    toolbar_height      = 48,
    searchbox_height    = 36,
    icon_sm             = 16,
    icon_md             = 20,
    icon_lg             = 24,
    icon_xl             = 32,
    avatar_list         = 40,
    avatar_detail       = 48,
}

------------------------------------------------------------------------------
-- 字体
------------------------------------------------------------------------------

tokens.font = {
    -- 跨平台系统字体栈
    ui       = [[-apple-system, "Segoe UI", "Noto Sans SC", "Microsoft YaHei", sans-serif]],
    mono     = [["Cascadia Code", "JetBrains Mono", "SF Mono", "Consolas", monospace]],

    -- 字号
    size = {
        xs   = 11,
        sm   = 12,
        base = 13,
        md   = 15,
        lg   = 17,
        xl   = 20,
        xxl  = 24,
    },

    -- 行高
    line_height = {
        tight   = 1.3,
        normal  = 1.5,
    },

    -- 字重（IUP 用字符串）
    weight = {
        regular = "400",
        medium  = "500",
        semibold = "600",
        bold    = "700",
    },
}

------------------------------------------------------------------------------
-- 自适应断点
------------------------------------------------------------------------------

tokens.breakpoint = {
    desktop_large = 1200,   -- 完整三栏
    desktop       = 960,    -- 两栏（收起阅读面板）
    tablet        = 720,    -- 单栏（收起侧边栏）
}

------------------------------------------------------------------------------
-- 动画
------------------------------------------------------------------------------

tokens.animation = {
    duration = {
        fast    = 150,   -- ms
        normal  = 250,
        slow    = 350,
    },
    easing = {
        default  = "ease-out",
        smooth   = "cubic-bezier(0.4, 0, 0.2, 1)",
    },
}

------------------------------------------------------------------------------
-- 辅助函数
------------------------------------------------------------------------------

--- 将 RGB 字符串转为十六进制
function tokens.color_to_hex(rgb_str)
    local r, g, b = rgb_str:match("(%d+)%s+(%d+)%s+(%d+)")
    if r and g and b then
        return string.format("#%02X%02X%02X", tonumber(r), tonumber(g), tonumber(b))
    end
    return rgb_str
end

--- 将 RGB 字符串转为 0-255 的三个数值
function tokens.color_to_rgb(rgb_str)
    local r, g, b = rgb_str:match("(%d+)%s+(%d+)%s+(%d+)")
    if r and g and b then
        return tonumber(r), tonumber(g), tonumber(b)
    end
    return 0, 0, 0
end

--- 获取主题配置
function tokens.get_theme(mode)
    mode = mode or "light"
    if mode == "dark" then
        return {
            content   = tokens.color.dark_content,
            sidebar   = tokens.color.sidebar,
            accent    = tokens.color.purple,
        }
    else
        return {
            content   = tokens.color.content,
            sidebar   = tokens.color.sidebar,
            accent    = tokens.color.purple,
        }
    end
end

return tokens
