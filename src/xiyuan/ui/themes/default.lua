--[[
    GUI Default Theme
    GUI 默认主题
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Light theme configuration
    浅色主题配置
]]
local _M = {}
-- 引入样式模块
local Style = require("xiyuan.ui.core.style")
--[[
    创建默认主题
    @return table 主题对象
]]
function _M.new()
    return setmetatable({
        name = "default",
        display_name = "默认主题",

        -- 颜色定义
        colors = {
            -- 基础颜色
            background = Style.color(240, 240, 240),
            foreground = Style.color(30, 30, 30),
            primary = Style.color(0, 120, 215),
            secondary = Style.color(100, 100, 100),
            success = Style.color(16, 124, 16),
            warning = Style.color(201, 123, 0),
            error = Style.color(201, 23, 23),
            info = Style.color(0, 120, 215),

            -- 边框和分割线
            border = Style.color(180, 180, 180),
            divider = Style.color(220, 220, 220),

            -- 文本颜色
            text_primary = Style.color(30, 30, 30),
            text_secondary = Style.color(100, 100, 100),
            text_disabled = Style.color(160, 160, 160),
            text_placeholder = Style.color(150, 150, 150),
            text_link = Style.color(0, 100, 200),

            -- 窗口颜色
            window_bg = Style.color(255, 255, 255),
            window_border = Style.color(150, 150, 150),
            title_bar_bg = Style.color(240, 240, 240),
            title_bar_fg = Style.color(30, 30, 30),

            -- 按钮颜色
            button_bg = Style.color(230, 230, 230),
            button_bg_hover = Style.color(220, 220, 220),
            button_bg_pressed = Style.color(200, 200, 200),
            button_bg_disabled = Style.color(240, 240, 240),
            button_fg = Style.color(30, 30, 30),
            button_fg_disabled = Style.color(160, 160, 160),

            -- 输入框颜色
            input_bg = Style.color(255, 255, 255),
            input_bg_disabled = Style.color(240, 240, 240),
            input_border = Style.color(180, 180, 180),
            input_border_focused = Style.color(0, 120, 215),
            input_fg = Style.color(30, 30, 30),
            input_placeholder = Style.color(150, 150, 150),

            -- 列表颜色
            list_bg = Style.color(255, 255, 255),
            list_item_bg = Style.color(255, 255, 255),
            list_item_hover = Style.color(240, 240, 240),
            list_item_selected = Style.color(0, 120, 215),
            list_item_selected_text = Style.color(255, 255, 255),
            list_header_bg = Style.color(245, 245, 245),

            -- 滚动条颜色
            scrollbar_bg = Style.color(230, 230, 230),
            scrollbar_thumb = Style.color(180, 180, 180),
            scrollbar_thumb_hover = Style.color(150, 150, 150),

            -- 邮件列表特定
            mail_unread = Style.color(30, 30, 30),
            mail_read = Style.color(100, 100, 100),
            mail_starred = Style.color(255, 180, 0),
            mail_attachment = Style.color(0, 120, 200),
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
    return self.colors[name] or Style.color(0, 0, 0)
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
