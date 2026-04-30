--[[
  xiyuan_widget/panel.lua - 面板组件

  提供带标题和边框的容器面板
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local Panel = setmetatable({}, { __index = Widget })
Panel.__index = Panel

-- 创建 Panel 实例
function Panel.new(options)
    local self = setmetatable(Widget.new(options), Panel)

    options = options or {}

    -- 标题
    self.title = options.title or ""
    self.title_align = options.title_align or "left"

    -- 边框
    self.show_border = options.show_border ~= false
    self.border_style = options.border_style or "solid"
    self.corner_radius = options.corner_radius or 0

    -- 颜色
    self.colors = {
        background = options.background or "#ffffff",
        border = options.border_color or "#a0a0a0",
        title_bg = options.title_bg or "#e0e0e0",
        title_text = options.title_text_color or "#000000",
    }

    -- 标题栏高度
    self.title_height = options.title_height or 30

    return self
end

-- 设置标题
function Panel:set_title(title)
    self.title = title
    self:invalidate()
end

-- 获取标题
function Panel:get_title()
    return self.title
end

-- 获取内容区域
function Panel:get_content_area()
    return {
        x = self.show_border and 1 or 0,
        y = self.show_border and (self.title and self.title_height or 0) or 0,
        width = self.width - (self.show_border and 2 or 0),
        height = self.height - (self.title and self.title_height or 0) - (self.show_border and 2 or 0),
    }
end

-- 获取首选尺寸
function Panel:get_preferred_size()
    local content_height = 0
    local content_width = 0

    for _, child in ipairs(self.children) do
        if child:is_visible() then
            local size = child:get_preferred_size()
            content_width = math.max(content_width, size.width)
            content_height = math.max(content_height, size.height)
        end
    end

    local width = content_width + (self.show_border and 2 or 0)
    local height = content_height + (self.title and self.title_height or 0) + (self.show_border and 2 or 0)

    return {
        width = math.max(width, self.min_width or 0),
        height = math.max(height, self.min_height or 0),
    }
end

-- 布局
function Panel:layout()
    local content = self:get_content_area()

    for _, child in ipairs(self.children) do
        if child:is_visible() then
            child:set_bounds(content)
        end
    end
end

-- 渲染自身
function Panel:_render_self(context)
    -- 背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 标题栏
    if self.title then
        context:fill_rect(0, 0, self.width, self.title_height, self.colors.title_bg)

        -- 标题文本
        local text_x = 8
        if self.title_align == "center" then
            text_x = math.floor((self.width - #self.title * 8) / 2)
        elseif self.title_align == "right" then
            text_x = self.width - #self.title * 8 - 8
        end

        context:draw_text(text_x, 7, self.title, self.colors.title_text)
    end

    -- 边框
    if self.show_border then
        context:draw_rect(0, 0, self.width, self.height, self.colors.border)
    end

    -- 内容分隔线
    if self.title and self.show_border then
        context:draw_line(0, self.title_height, self.width, self.title_height, self.colors.border)
    end
end

-- 工厂函数
function Panel.panel(options)
    return Panel.new(options)
end

return Panel
