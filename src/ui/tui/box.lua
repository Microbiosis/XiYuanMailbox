--[[
  xiyuan_tui.box - TUI 布局盒子

  提供 Flexbox 风格的布局系统
]]

local M = {}

-- 方向
M.DIRECTION = {
    ROW = "row",
    COLUMN = "column",
}

-- 对齐方式
M.ALIGN = {
    START = "start",
    CENTER = "center",
    END = "end",
    STRETCH = "stretch",
    SPACE_BETWEEN = "space_between",
    SPACE_AROUND = "space_around",
}

-- 溢出处理
M.OVERFLOW = {
    VISIBLE = "visible",
    HIDDEN = "hidden",
    SCROLL = "scroll",
    AUTO = "auto",
}

-- 盒子类
local Box = {}
Box.__index = Box

function Box.new(options)
    local self = setmetatable({}, Box)

    options = options or {}

    -- 布局属性
    self.direction = options.direction or M.DIRECTION.ROW
    self.main_align = options.main_align or M.ALIGN.START
    self.cross_align = options.cross_align or M.ALIGN.STRETCH
    self.gap = options.gap or 0
    self.padding = options.padding or 0

    -- 尺寸
    self.width = options.width or "auto"
    self.height = options.height or "auto"
    self.min_width = options.min_width or 0
    self.max_width = options.max_width or math.huge
    self.min_height = options.min_height or 0
    self.max_height = options.max_height or math.huge

    -- 溢出
    self.overflow_x = options.overflow_x or M.OVERFLOW.VISIBLE
    self.overflow_y = options.overflow_y or M.OVERFLOW.VISIBLE

    -- 边框
    self.border = options.border or false
    self.border_width = options.border_width or 1

    -- 背景
    self.bg = options.bg or nil

    -- 子元素
    self.items = {}

    -- 实际计算的尺寸
    self.actual_width = 0
    self.actual_height = 0

    return self
end

-- 添加子元素
function Box:add(child, options)
    options = options or {}

    table.insert(self.items, {
        child = child,
        flex = options.flex or 1,
        width = options.width,
        height = options.height,
        align_self = options.align_self,
        grow = options.grow ~= false,
        shrink = options.shrink ~= false,
    })
end

-- 移除子元素
function Box:remove(child)
    for i, item in ipairs(self.items) do
        if item.child == child then
            table.remove(self.items, i)
            return true
        end
    end
    return false
end

-- 清空
function Box:clear()
    self.items = {}
end

-- 计算主轴方向
function Box:main_axis_size()
    return self.direction == M.DIRECTION.ROW and "width" or "height"
end

function Box:cross_axis_size()
    return self.direction == M.DIRECTION.ROW and "height" or "width"
end

-- 布局
function Box:layout(x, y, available_width, available_height)
    -- 应用 padding
    local content_x = x + self.padding
    local content_y = y + self.padding
    local content_width = available_width - 2 * self.padding
    local content_height = available_height - 2 * self.padding

    -- 计算固定尺寸的子元素
    local fixed_items = {}
    local flex_items = {}
    local total_fixed_main = 0
    local total_fixed_cross = 0

    for _, item in ipairs(self.items) do
        if item.width and item.height then
            table.insert(fixed_items, item)
            if self.direction == M.DIRECTION.ROW then
                total_fixed_main = total_fixed_main + item.width
                total_fixed_cross = math.max(total_fixed_cross, item.height)
            else
                total_fixed_main = total_fixed_main + item.height
                total_fixed_cross = math.max(total_fixed_cross, item.width)
            end
        else
            table.insert(flex_items, item)
        end
    end

    -- 计算剩余空间
    local main_size = self.direction == M.DIRECTION.ROW and content_width or content_height
    local cross_size = self.direction == M.DIRECTION.ROW and content_height or content_width

    local remaining_main = main_size - total_fixed_main - #self.items * self.gap
    if remaining_main < 0 then remaining_main = 0 end

    -- 计算 flex 因子总和
    local total_flex = 0
    for _, item in ipairs(flex_items) do
        total_flex = total_flex + item.flex
    end

    -- 布局子元素
    local current_main = content_x
    local current_cross = content_y

    for _, item in ipairs(self.items) do
        local item_x, item_y
        local item_width, item_height

        if self.direction == M.DIRECTION.ROW then
            item_x = current_main
            item_y = current_cross

            if item.width then
                item_width = item.width
            elseif total_flex > 0 then
                item_width = math.floor(remaining_main * item.flex / total_flex)
            else
                item_width = 0
            end

            if item.height then
                item_height = item.height
            else
                item_height = cross_size
            end

            current_main = current_main + item_width + self.gap
        else
            item_x = current_cross
            item_y = current_main

            if item.width then
                item_width = item.width
            else
                item_width = cross_size
            end

            if item.height then
                item_height = item.height
            elseif total_flex > 0 then
                item_height = math.floor(remaining_main * item.flex / total_flex)
            else
                item_height = 0
            end

            current_main = current_main + item_height + self.gap
        end

        -- 布局子元素
        if item.child.layout then
            item.child:layout(item_x, item_y, item_width, item_height)
        end

        item.x = item_x
        item.y = item_y
        item.width = item_width
        item.height = item_height
    end

    -- 更新实际尺寸
    if self.direction == M.DIRECTION.ROW then
        self.actual_width = content_width
        self.actual_height = total_fixed_cross
    else
        self.actual_width = total_fixed_cross
        self.actual_height = content_height
    end
end

-- 渲染
function Box:render()
    -- 渲染背景
    if self.bg then
        local Color = require("xiyuan_tui.color")
        Color.bg(self.bg)

        for i = 0, self.actual_height - 1 do
            local line = string.rep(" ", self.actual_width)
            io.write(string.format("\027[%d;%dH%s", self.y + i, self.x, line))
        end

        Color.reset()
    end

    -- 渲染边框
    if self.border then
        local Draw = require("xiyuan_tui.draw")
        Draw.box(self.x, self.y, self.actual_width, self.actual_height)
    end

    -- 渲染子元素
    for _, item in ipairs(self.items) do
        if item.child.render then
            item.child:render()
        end
    end
end

M.Box = Box

-- HBox 横向盒子
function M.hbox(options)
    options = options or {}
    options.direction = M.DIRECTION.ROW
    return Box.new(options)
end

-- VBox 纵向盒子
function M.vbox(options)
    options = options or {}
    options.direction = M.DIRECTION.COLUMN
    return Box.new(options)
end

-- Frame 框架
local Frame = setmetatable({}, {__index = Box})
Frame.__index = Frame

function Frame.new(options)
    local self = Box.new(options)

    self.title = options.title or ""
    self.title_position = options.title_position or "top"

    return setmetatable(self, Frame)
end

function Frame:render()
    -- 渲染边框
    local Draw = require("xiyuan_tui.draw")
    local Color = require("xiyuan_tui.color")

    if self.border then
        if self.title ~= "" and self.title_position == "top" then
            -- 顶部标题边框
            Color.bg(self.bg or "black")
            Color.fg(self.fg or "white")

            io.write(string.format("\027[%d;%dH┌", self.y, self.x))
            io.write(string.rep("─", self.actual_width - 2))
            io.write("┐")

            local title_x = self.x + math.floor((self.actual_width - #self.title - 2) / 2)
            io.write(string.format("\027[%d;%dH %s ", self.y, title_x, self.title))

            for i = 1, self.actual_height - 2 do
                io.write(string.format("\027[%d;%dH│", self.y + i, self.x))
                io.write(string.format("\027[%d;%dH│", self.y + i, self.x + self.actual_width - 1))
            end

            io.write(string.format("\027[%d;%dH└", self.y + self.actual_height - 1, self.x))
            io.write(string.rep("─", self.actual_width - 2))
            io.write("┘")
        else
            Draw.box(self.x, self.y, self.actual_width, self.actual_height)
        end
    end

    -- 渲染子元素
    for _, item in ipairs(self.items) do
        if item.child.render then
            item.child:render()
        end
    end
end

M.Frame = Frame

-- Panel 面板
function M.panel(options)
    options = options or {}
    options.border = options.border ~= false
    return Frame.new(options)
end

-- ScrollView 滚动视图
local ScrollView = setmetatable({}, {__index = Box})
ScrollView.__index = ScrollView

function ScrollView.new(options)
    local self = Box.new(options)

    self.scroll_x = 0
    self.scroll_y = 0
    self.content_width = options.content_width or 100
    self.content_height = options.content_height or 100
    self.show_scrollbar_x = options.show_scrollbar_x ~= false
    self.show_scrollbar_y = options.show_scrollbar_y ~= false

    return setmetatable(self, ScrollView)
end

function ScrollView:scroll(dx, dy)
    self.scroll_x = math.max(0, math.min(self.scroll_x + dx, self.content_width - self.actual_width))
    self.scroll_y = math.max(0, math.min(self.scroll_y + dy, self.content_height - self.actual_height))
end

function ScrollView:scroll_to(x, y)
    self.scroll_x = math.max(0, math.min(x, self.content_width - self.actual_width))
    self.scroll_y = math.max(0, math.min(y, self.content_height - self.actual_height))
end

function ScrollView:render()
    -- 使用裁剪区域
    -- ESC[?-clipboard; Ps; Ps; Ps; Ps; Ps; Ps; Ps; Ps T
    -- 这里简化处理，实际需要使用正确的序列

    -- 渲染子元素
    for _, item in ipairs(self.items) do
        if item.child.render then
            item.child:render()
        end
    end

    -- 渲染滚动条
    if self.show_scrollbar_y and self.content_height > self.actual_height then
        self:render_scrollbar_y()
    end

    if self.show_scrollbar_x and self.content_width > self.actual_width then
        self:render_scrollbar_x()
    end
end

function ScrollView:render_scrollbar_y()
    local Color = require("xiyuan_tui.color")

    local scrollbar_x = self.x + self.actual_width - 1
    local scrollbar_height = self.actual_height
    local thumb_size = math.max(1, math.floor(scrollbar_height * self.actual_height / self.content_height))
    local thumb_pos = math.floor(scrollbar_height * self.scroll_y / self.content_height)

    Color.bg("bright_black")

    for i = 0, scrollbar_height - 1 do
        local char = " "
        if i >= thumb_pos and i < thumb_pos + thumb_size then
            char = "█"
        end
        io.write(string.format("\027[%d;%dH%s", self.y + i, scrollbar_x, char))
    end

    Color.reset()
end

function ScrollView:render_scrollbar_x()
    local Color = require("xiyuan_tui.color")

    local scrollbar_y = self.y + self.actual_height - 1
    local scrollbar_width = self.actual_width
    local thumb_size = math.max(1, math.floor(scrollbar_width * self.actual_width / self.content_width))
    local thumb_pos = math.floor(scrollbar_width * self.scroll_x / self.content_width)

    Color.bg("bright_black")

    for i = 0, scrollbar_width - 1 do
        local char = " "
        if i >= thumb_pos and i < thumb_pos + thumb_size then
            char = "█"
        end
        io.write(string.format("\027[%d;%dH%s", scrollbar_y, self.x + i, char))
    end

    Color.reset()
end

M.ScrollView = ScrollView

return M
