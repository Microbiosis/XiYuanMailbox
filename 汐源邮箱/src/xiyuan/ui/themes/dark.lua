--[[
    GUI Dark Theme
    GUI 暗色主题
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Dark theme configuration, inspired by GTK CSS theme
    暗色主题配置，借鉴 GTK CSS 主题
]]
local _M = {}
-- 引入样式模块
local Style = require("xiyuan.ui.core.style")
--[[
    创建暗色主题
    @return table 主题对象
]]
function _M.new()
    return setmetatable({
        name = "dark",
        display_name = "暗色主题",

        -- 颜色定义
        colors = {
            -- 基础颜色
            background = Style.color(30, 30, 30),
            foreground = Style.color(220, 220, 220),
            primary = Style.color(0, 150, 255),
            secondary = Style.color(120, 120, 120),
            success = Style.color(50, 180, 50),
            warning = Style.color(255, 180, 0),
            error = Style.color(255, 60, 60),
            info = Style.color(0, 180, 255),

            -- 边框和分割线
            border = Style.color(60, 60, 60),
            divider = Style.color(45, 45, 45),

            -- 文本颜色
            text_primary = Style.color(220, 220, 220),
            text_secondary = Style.color(150, 150, 150),
            text_disabled = Style.color(80, 80, 80),
            text_placeholder = Style.color(100, 100, 100),
            text_link = Style.color(0, 180, 255),

            -- 窗口颜色
            window_bg = Style.color(25, 25, 25),
            window_border = Style.color(50, 50, 50),
            title_bar_bg = Style.color(35, 35, 35),
            title_bar_fg = Style.color(200, 200, 200),

            -- 按钮颜色
            button_bg = Style.color(50, 50, 50),
            button_bg_hover = Style.color(60, 60, 60),
            button_bg_pressed = Style.color(40, 40, 40),
            button_bg_disabled = Style.color(35, 35, 35),
            button_fg = Style.color(220, 220, 220),
            button_fg_disabled = Style.color(100, 100, 100),

            -- 输入框颜色
            input_bg = Style.color(20, 20, 20),
            input_bg_disabled = Style.color(30, 30, 30),
            input_border = Style.color(60, 60, 60),
            input_border_focused = Style.color(0, 150, 255),
            input_fg = Style.color(220, 220, 220),
            input_placeholder = Style.color(100, 100, 100),

            -- 列表颜色
            list_bg = Style.color(25, 25, 25),
            list_item_bg = Style.color(30, 30, 30),
            list_item_hover = Style.color(40, 40, 40),
            list_item_selected = Style.color(0, 80, 150),
            list_item_selected_text = Style.color(255, 255, 255),
            list_header_bg = Style.color(35, 35, 35),

            -- 滚动条颜色
            scrollbar_bg = Style.color(45, 45, 45),
            scrollbar_thumb = Style.color(80, 80, 80),
            scrollbar_thumb_hover = Style.color(100, 100, 100),

            -- 邮件列表特定
            mail_unread = Style.color(255, 255, 255),
            mail_read = Style.color(150, 150, 150),
            mail_starred = Style.color(255, 215, 0),
            mail_attachment = Style.color(100, 180, 255),
        },

        -- 字体定义
        fonts = {
            default = { family = "monospace", size = 14 },
            title = { family = "monospace", size = 16, bold = true },
            small = { family = "monospace", size = 12 },
            large = { family = "monospace", size = 18 },
        },

        -- 间距定义
        spacing = {
            xs = 2,
            sm = 4,
            md = 8,
            lg = 16,
            xl = 24,
        },

        -- 圆角定义
        border_radius = {
            none = 0,
            sm = 2,
            md = 4,
            lg = 8,
            full = 9999,
        },

        -- 阴影定义
        shadows = {
            none = nil,
            sm = { blur = 2, offset_x = 0, offset_y = 1 },
            md = { blur = 4, offset_x = 0, offset_y = 2 },
            lg = { blur = 8, offset_x = 0, offset_y = 4 },
        },
    }, { __index = _M })
end
--[[
    获取颜色
    @param name string 颜色名称
    @return table 颜色对象
]]
function _M:get_color(name)
    return self.colors[name] or Style.color(220, 220, 220)
end
--[[
    获取字体
    @param name string 字体名称
    @return table 字体对象
]]
function _M:get_font(name)
    return self.fonts[name] or self.fonts.default
end
--[[
    获取间距
    @param name string 间距名称
    @return number 间距值
]]
function _M:get_spacing(name)
    return self.spacing[name] or 8
end
return _M
