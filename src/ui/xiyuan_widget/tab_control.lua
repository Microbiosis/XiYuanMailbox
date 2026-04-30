--[[
  xiyuan_widget/tab_control.lua - Tab 控件

  提供标签页切换容器
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local Button = require("src.ui.xiyuan_widget.button")

local TabControl = setmetatable({}, { __index = Widget })
TabControl.__index = TabControl

-- 创建 TabControl 实例
function TabControl.new(options)
    local self = setmetatable(Widget.new(options), TabControl)

    options = options or {}

    -- 标签
    self.tabs = {}
    self.selected_index = options.selected_index or 0
    self.tab_height = options.tab_height or 30
    self.tab_width = options.tab_width or 100
    self.tab_spacing = options.tab_spacing or 2

    -- 位置
    self.tab_position = options.tab_position or "top"  -- top, bottom, left, right

    -- 颜色
    self.colors = {
        background = options.background or "#ffffff",
        tab_bg = options.tab_bg or "#e0e0e0",
        tab_selected = options.tab_selected or "#ffffff",
        tab_hover = options.tab_hover or "#d0d0d0",
        tab_text = options.tab_text or "#000000",
        tab_text_selected = options.tab_text_selected or "#000000",
        border = options.border_color or "#a0a0a0",
    }

    -- 事件
    self.on_tab_change_callback = options.on_tab_change or nil

    if self.on_tab_change_callback then
        self:on("tab_change", self.on_tab_change_callback)
    end

    return self
end

-- TabPage 类
TabControl.TabPage = setmetatable({}, { __index = Widget })
TabControl.TabPage.__index = TabControl.TabPage

function TabControl.TabPage.new(title, options)
    local self = setmetatable(Widget.new(options), TabControl.TabPage)

    self.title = title
    self.can_close = options and options.can_close or false
    self.enabled = options and options.enabled ~= false

    return self
end

-- 添加标签页
function TabControl:add_tab(title, options)
    options = options or {}

    local tab = TabControl.TabPage.new(title, options)
    table.insert(self.tabs, tab)

    if #self.tabs == 1 then
        self.selected_index = 1
    end

    self:invalidate()
    return tab
end

-- 移除标签页
function TabControl:remove_tab(index)
    if index < 1 or index > #self.tabs then
        return false
    end

    table.remove(self.tabs, index)

    if self.selected_index >= index then
        self.selected_index = math.max(1, self.selected_index - 1)
    end

    self:invalidate()
    return true
end

-- 获取标签页
function TabControl:get_tab(index)
    return self.tabs[index]
end

-- 获取选中的标签页
function TabControl:get_selected_tab()
    return self.tabs[self.selected_index]
end

-- 获取选中索引
function TabControl:get_selected_index()
    return self.selected_index
end

-- 设置选中索引
function TabControl:set_selected_index(index)
    if index >= 1 and index <= #self.tabs then
        self.selected_index = index
        self:invalidate()
        self:emit("tab_change", self.tabs[index], index)
        if self.on_tab_change_callback then
            self.on_tab_change_callback(self.tabs[index], index)
        end
    end
end

-- 获取内容区域
function TabControl:get_content_area()
    local x, y, w, h

    if self.tab_position == "top" then
        x = 0
        y = self.tab_height
        w = self.width
        h = self.height - self.tab_height
    elseif self.tab_position == "bottom" then
        x = 0
        y = 0
        w = self.width
        h = self.height - self.tab_height
    elseif self.tab_position == "left" then
        x = self.tab_height
        y = 0
        w = self.width - self.tab_height
        h = self.height
    else
        x = 0
        y = 0
        w = self.width - self.tab_height
        h = self.height
    end

    return { x = x, y = y, width = w, height = h }
end

-- 获取首选尺寸
function TabControl:get_preferred_size()
    local content_width = 0
    local content_height = 0

    for _, tab in ipairs(self.tabs) do
        if tab:is_visible() then
            local size = tab:get_preferred_size()
            content_width = math.max(content_width, size.width)
            content_height = math.max(content_height, size.height)
        end
    end

    return {
        width = content_width + 50,
        height = content_height + self.tab_height,
    }
end

-- 点击标签
function TabControl:_get_tab_at(x, y)
    local tab_x = 0

    for i, tab in ipairs(self.tabs) do
        local tab_w = tab.width or self.tab_width

        if x >= tab_x and x < tab_x + tab_w then
            return i, tab
        end

        tab_x = tab_x + tab_w + self.tab_spacing
    end

    return 0, nil
end

-- 点击
function TabControl:on_single_click(x, y, button)
    if button == 1 then
        local index, tab = self:_get_tab_at(x, y)

        if index > 0 and tab and tab.enabled then
            self:set_selected_index(index)
            return true
        end
    end

    return false
end

-- 渲染自身
function TabControl:_render_self(context)
    -- 背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 渲染标签
    self:_render_tabs(context)

    -- 渲染边框
    context:draw_rect(0, 0, self.width, self.height, self.colors.border)

    -- 渲染内容区域边框
    local content = self:get_content_area()
    context:draw_rect(content.x, content.y, content.width, content.height, self.colors.border)
end

-- 渲染标签
function TabControl:_render_tabs(context)
    local tab_x = 0
    local tab_y = 0
    local tab_h = self.tab_height

    if self.tab_position == "bottom" then
        tab_y = self.height - self.tab_height
    elseif self.tab_position == "left" then
        tab_x, tab_y = 0, 0
        tab_h = self.tab_height
    elseif self.tab_position == "right" then
        tab_x = self.width - self.tab_height
    end

    for i, tab in ipairs(self.tabs) do
        local is_selected = (i == self.selected_index)
        local tab_w = tab.width or self.tab_width

        -- 标签背景
        local bg_color
        if is_selected then
            bg_color = self.colors.tab_selected
        elseif tab:is_hovered() then
            bg_color = self.colors.tab_hover
        else
            bg_color = self.colors.tab_bg
        end

        context:fill_rect(tab_x, tab_y, tab_w, tab_h, bg_color)

        -- 标签边框
        context:draw_rect(tab_x, tab_y, tab_w, tab_h, self.colors.border)

        -- 标签文本
        local text_color = is_selected and self.colors.tab_text_selected or self.colors.tab_text
        local text_x = tab_x + 8
        local text_y = tab_y + math.floor((tab_h - 16) / 2)

        context:draw_text(text_x, text_y, tab.title, text_color)

        -- 关闭按钮
        if tab.can_close then
            local close_x = tab_x + tab_w - 24
            context:draw_text(close_x, text_y, "×", text_color)
        end

        tab_x = tab_x + tab_w + self.tab_spacing
    end
end

-- 工厂函数
function TabControl.tab_control(options)
    return TabControl.new(options)
end

return TabControl
