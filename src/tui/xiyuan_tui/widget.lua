--[[
  xiyuan_tui.widget - TUI 组件基类

  提供 TUI 组件的基类实现
]]

local M = {}

-- Widget 状态
M.STATES = {
    NORMAL = 1,
    FOCUSED = 2,
    DISABLED = 3,
    SELECTED = 4,
    HOVERED = 5,
}

-- Widget 类
local Widget = {}
Widget.__index = Widget

function Widget.new(options)
    local self = setmetatable({}, Widget)

    options = options or {}

    -- 位置和尺寸
    self.x = options.x or 1
    self.y = options.y or 1
    self.width = options.width or 10
    self.height = options.height or 1

    -- 状态
    self.state = M.STATES.NORMAL
    self.visible = options.visible ~= false
    self.enabled = options.enabled ~= false

    -- 样式
    self.style = options.style or {}
    self.fg = options.fg or "white"
    self.bg = options.bg or "black"

    -- 子组件
    self.children = {}
    self.parent = nil

    -- 回调
    self.on_click = options.on_click
    self.on_hover = options.on_hover
    self.on_focus = options.on_focus
    self.on_blur = options.on_blur

    return self
end

-- 设置位置
function Widget:set_position(x, y)
    self.x = x
    self.y = y
end

-- 设置尺寸
function Widget:set_size(width, height)
    self.width = width
    self.height = height
end

-- 设置样式
function Widget:set_style(style)
    self.style = style
end

-- 显示
function Widget:show()
    self.visible = true
end

-- 隐藏
function Widget:hide()
    self.visible = false
end

-- 启用
function Widget:enable()
    self.enabled = true
    self.state = M.STATES.NORMAL
end

-- 禁用
function Widget:disable()
    self.enabled = false
    self.state = M.STATES.DISABLED
end

-- 获取焦点
function Widget:focus()
    if self.enabled then
        self.state = M.STATES.FOCUSED
        if self.on_focus then
            self.on_focus(self)
        end
    end
end

-- 失去焦点
function Widget:blur()
    self.state = M.STATES.NORMAL
    if self.on_blur then
        self.on_blur(self)
    end
end

-- 添加子组件
function Widget:add_child(widget)
    widget.parent = self
    table.insert(self.children, widget)
end

-- 移除子组件
function Widget:remove_child(widget)
    for i, child in ipairs(self.children) do
        if child == widget then
            table.remove(self.children, i)
            widget.parent = nil
            return true
        end
    end
    return false
end

-- 获取子组件
function Widget:get_child(index)
    return self.children[index]
end

-- 检查是否包含点
function Widget:contains(x, y)
    return x >= self.x and x < self.x + self.width and
           y >= self.y and y < self.y + self.height
end

-- 渲染 (子类重写)
function Widget:render()
    -- 默认实现：绘制背景
    local Draw = require("xiyuan_tui.draw")
    local Color = require("xiyuan_tui.color")

    if not self.visible then
        return
    end

    -- 设置颜色
    Color.fg(self.fg)
    Color.bg(self.bg)

    -- 绘制背景
    for i = 0, self.height - 1 do
        local line = string.rep(" ", self.width)
        io.write(string.format("\027[%d;%dH%s", self.y + i, self.x, line))
    end

    Color.reset()
end

-- 更新 (子类重写)
function Widget:update()
    -- 子类实现
end

-- 处理输入 (子类重写)
function Widget:handle_key(key)
    -- 子类实现
    return false
end

-- 处理鼠标 (子类重写)
function Widget:handle_mouse(event)
    if not self.visible or not self.enabled then
        return false
    end

    local x, y, button = event.x, event.y, event.button

    if self:contains(x, y) then
        if button == "press" and self.on_click then
            self.on_click(self)
            return true
        elseif button == "hover" and self.on_hover then
            self.on_hover(self)
            return true
        end
    end

    return false
end

-- 销毁
function Widget:destroy()
    self.children = {}
    self.parent = nil
end

M.Widget = Widget

-- Button 组件
local Button = setmetatable({}, {__index = Widget})
Button.__index = Button

function Button.new(options)
    local self = Widget.new(options)
    self.text = options.text or "Button"
    self.align = options.align or "center"
    return setmetatable(self, Button)
end

function Button:render()
    if not self.visible then
        return
    end

    local Draw = require("xiyuan_tui.draw")
    local Color = require("xiyuan_tui.color")

    -- 根据状态设置颜色
    local fg = self.fg
    local bg = self.bg

    if self.state == M.STATES.FOCUSED then
        bg = "blue"
    elseif self.state == M.STATES.DISABLED then
        fg = "bright_black"
    end

    Color.bg(bg)
    Color.fg(fg)

    -- 绘制背景
    local line = string.rep(" ", self.width)
    for i = 0, self.height - 1 do
        io.write(string.format("\027[%d;%dH%s", self.y + i, self.x, line))
    end

    -- 绘制文本
    local text_x = self.x
    if self.align == "center" then
        text_x = self.x + math.floor((self.width - #self.text) / 2)
    elseif self.align == "right" then
        text_x = self.x + self.width - #self.text - 1
    end

    io.write(string.format("\027[%d;%dH%s", self.y, text_x, self.text))

    Color.reset()
end

M.Button = Button

-- Label 组件
local Label = setmetatable({}, {__index = Widget})
Label.__index = Label

function Label.new(options)
    local self = Widget.new(options)
    self.text = options.text or ""
    self.align = options.align or "left"
    self.valign = options.valign or "top"
    self.truncate = options.truncate or false
    self.truncate_char = options.truncate_char or "…"
    return setmetatable(self, Label)
end

function Label:render()
    if not self.visible then
        return
    end

    local Color = require("xiyuan_tui.color")
    Color.bg(self.bg)
    Color.fg(self.fg)

    local text = self.text

    -- 截断
    if self.truncate and #text > self.width then
        text = text:sub(1, self.width - 1) .. self.truncate_char
    end

    -- 计算位置
    local text_x = self.x
    if self.align == "center" then
        text_x = self.x + math.floor((self.width - #text) / 2)
    elseif self.align == "right" then
        text_x = self.x + self.width - #text
    end

    -- 绘制
    local text_y = self.y
    if self.valign == "middle" then
        text_y = self.y + math.floor((self.height - 1) / 2)
    elseif self.valign == "bottom" then
        text_y = self.y + self.height - 1
    end

    io.write(string.format("\027[%d;%dH%s", text_y, text_x, text))

    Color.reset()
end

M.Label = Label

-- Input 组件
local Input = setmetatable({}, {__index = Widget})
Input.__index = Input

function Input.new(options)
    local self = Widget.new(options)
    self.value = options.value or ""
    self.placeholder = options.placeholder or ""
    self.max_length = options.max_length or self.width - 2
    self.cursor_pos = #self.value + 1
    self.password = options.password or false
    return setmetatable(self, Input)
end

function Input:render()
    if not self.visible then
        return
    end

    local Color = require("xiyuan_tui.color")
    local Draw = require("xiyuan_tui.draw")

    -- 绘制边框
    Draw.box(self.x, self.y, self.width, self.height)

    -- 绘制内容
    local content_x = self.x + 1
    local content_y = self.y + math.floor((self.height - 1) / 2)

    local display_text
    if self.password then
        display_text = string.rep("*", #self.value)
    else
        display_text = self.value
    end

    if #display_text == 0 and self.placeholder ~= "" then
        Color.fg("bright_black")
        display_text = self.placeholder
    end

    -- 截断
    local max_display = self.width - 2
    if #display_text > max_display then
        display_text = display_text:sub(-max_display)
    end

    io.write(string.format("\027[%d;%dH%s", content_y, content_x, display_text))

    -- 绘制光标
    if self.state == M.STATES.FOCUSED then
        local cursor_x = content_x + #display_text
        io.write(string.format("\027[%d;%dH\027[?25h", content_y, cursor_x))
    end
end

function Input:handle_key(key)
    if self.state ~= M.STATES.FOCUSED then
        return false
    end

    if key == "backspace" then
        if self.cursor_pos > 1 then
            self.value = self.value:sub(1, self.cursor_pos - 2) ..
                        self.value:sub(self.cursor_pos)
            self.cursor_pos = self.cursor_pos - 1
        end
        return true
    elseif key == "delete" then
        if self.cursor_pos <= #self.value then
            self.value = self.value:sub(1, self.cursor_pos - 1) ..
                        self.value:sub(self.cursor_pos + 1)
        end
        return true
    elseif key == "left" then
        if self.cursor_pos > 1 then
            self.cursor_pos = self.cursor_pos - 1
        end
        return true
    elseif key == "right" then
        if self.cursor_pos <= #self.value then
            self.cursor_pos = self.cursor_pos + 1
        end
        return true
    elseif #key == 1 then
        if #self.value < self.max_length then
            self.value = self.value:sub(1, self.cursor_pos - 1) ..
                        key ..
                        self.value:sub(self.cursor_pos)
            self.cursor_pos = self.cursor_pos + 1
        end
        return true
    end

    return false
end

M.Input = Input

-- List 组件
local List = setmetatable({}, {__index = Widget})
List.__index = List

function List.new(options)
    local self = Widget.new(options)
    self.items = options.items or {}
    self.selected = options.selected or 1
    self.multiselect = options.multiselect or false
    self.show_scrollbar = options.show_scrollbar ~= false
    self.item_height = 1
    return setmetatable(self, List)
end

function List:add_item(item)
    table.insert(self.items, item)
end

function List:remove_item(index)
    if index >= 1 and index <= #self.items then
        table.remove(self.items, index)
        if self.selected > #self.items then
            self.selected = #self.items
        end
    end
end

function List:render()
    if not self.visible then
        return
    end

    local Color = require("xiyuan_tui.color")
    local Draw = require("xiyuan_tui.draw")

    -- 绘制边框
    Draw.box(self.x, self.y, self.width, self.height)

    -- 绘制项目
    local content_x = self.x + 1
    local content_y = self.y + 1
    local max_visible = self.height - 2

    for i = 1, math.min(#self.items, max_visible) do
        local item = self.items[i]
        local item_y = content_y + i - 1

        -- 选中高亮
        if i == self.selected then
            Color.bg("blue")
            Color.fg("white")
        else
            Color.bg(self.bg)
            Color.fg(self.fg)
        end

        -- 绘制项目
        local display_text = item
        if #display_text > self.width - 2 then
            display_text = display_text:sub(1, self.width - 3) .. "…"
        end

        io.write(string.format("\027[%d;%dH%s", item_y, content_x,
            string.format("%-" .. (self.width - 2) .. "s", display_text)))
    end

    -- 绘制滚动条
    if self.show_scrollbar and #self.items > max_visible then
        local scrollbar_x = self.x + self.width - 1
        local scrollbar_height = self.height - 2
        local thumb_pos = math.floor((self.selected - 1) / (#self.items - 1) * (scrollbar_height - 1)) + 1

        for i = 1, scrollbar_height do
            local char = " "
            if i == thumb_pos then
                char = "█"
            end
            io.write(string.format("\027[%d;%dH%s", content_y + i - 1, scrollbar_x, char))
        end
    end

    Color.reset()
end

function List:handle_key(key)
    if self.state ~= M.STATES.FOCUSED then
        return false
    end

    if key == "up" then
        if self.selected > 1 then
            self.selected = self.selected - 1
        end
        return true
    elseif key == "down" then
        if self.selected < #self.items then
            self.selected = self.selected + 1
        end
        return true
    elseif key == "enter" then
        if self.on_select then
            self.on_select(self.items[self.selected], self.selected)
        end
        return true
    end

    return false
end

M.List = List

return M
