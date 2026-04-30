--[[
  xiyuan_tui.window - TUI 窗口管理

  提供窗口和面板的管理
]]

local M = {}

-- 窗口类
local Window = {}
Window.__index = Window

function Window.new(options)
    local self = setmetatable({}, Window)

    options = options or {}

    -- 位置和尺寸
    self.x = options.x or 1
    self.y = options.y or 1
    self.width = options.width or 80
    self.height = options.height or 24

    -- 标题
    self.title = options.title or ""
    self.title_align = options.title_align or "center"

    -- 样式
    self.border = options.border ~= false
    self.border_style = options.border_style or "single"
    self.fg = options.fg or "white"
    self.bg = options.bg or "black"

    -- 组件
    self.widgets = {}
    self.focused_widget = nil

    -- 状态
    self.visible = true
    self.dragging = false
    self.resizing = false

    -- 回调
    self.on_close = options.on_close
    self.on_resize = options.on_resize

    return self
end

-- 设置标题
function Window:set_title(title)
    self.title = title
end

-- 添加组件
function Window:add_widget(widget, layout)
    widget.parent = self
    table.insert(self.widgets, {widget = widget, layout = layout})
end

-- 移除组件
function Window:remove_widget(widget)
    for i, item in ipairs(self.widgets) do
        if item.widget == widget then
            table.remove(self.widgets, i)
            widget.parent = nil
            return true
        end
    end
    return false
end

-- 获取焦点组件
function Window:get_focused_widget()
    return self.focused_widget
end

-- 设置焦点
function Window:set_focused_widget(widget)
    if self.focused_widget then
        self.focused_widget:blur()
    end

    self.focused_widget = widget

    if widget then
        widget:focus()
    end
end

-- 下一个焦点
function Window:next_focus()
    local current = 0

    if self.focused_widget then
        for i, item in ipairs(self.widgets) do
            if item.widget == self.focused_widget then
                current = i
                break
            end
        end
    end

    local next = (current % #self.widgets) + 1
    if #self.widgets > 0 then
        self:set_focused_widget(self.widgets[next].widget)
    end
end

-- 上一个焦点
function Window:prev_focus()
    local current = 0

    if self.focused_widget then
        for i, item in ipairs(self.widgets) do
            if item.widget == self.focused_widget then
                current = i
                break
            end
        end
    end

    local prev = current - 1
    if prev <= 0 then
        prev = #self.widgets
    end

    if #self.widgets > 0 then
        self:set_focused_widget(self.widgets[prev].widget)
    end
end

-- 渲染标题栏
function Window:render_title()
    if self.title == "" then
        return
    end

    local Draw = require("xiyuan_tui.draw")
    local Color = require("xiyuan_tui.color")

    local title_width = #self.title + 4

    -- 设置标题栏颜色
    Color.bg("blue")
    Color.fg("white")

    -- 计算标题位置
    local title_x = self.x + 2
    if self.title_align == "center" then
        title_x = self.x + math.floor((self.width - #self.title) / 2)
    elseif self.title_align == "left" then
        title_x = self.x + 2
    end

    -- 绘制标题
    io.write(string.format("\027[%d;%dH  %s  ", self.y, title_x, self.title))

    Color.reset()
end

-- 渲染边框
function Window:render_border()
    if not self.border then
        return
    end

    local Draw = require("xiyuan_tui.draw")

    if self.border_style == "single" then
        Draw.box(self.x, self.y, self.width, self.height)
    elseif self.border_style == "double" then
        Draw.double_box(self.x, self.y, self.width, self.height)
    elseif self.border_style == "rounded" then
        Draw.rounded_box(self.x, self.y, self.width, self.height)
    end
end

-- 渲染
function Window:render()
    if not self.visible then
        return
    end

    local Color = require("xiyuan_tui.color")

    -- 绘制边框
    self:render_border()

    -- 绘制标题
    self:render_title()

    -- 绘制背景
    Color.bg(self.bg)
    for i = 2, self.height - 1 do
        local content_y = self.y + i - 1
        local content_width = self.width - 2
        local content = string.rep(" ", content_width)
        io.write(string.format("\027[%d;%dH%s", content_y, self.x + 1, content))
    end

    -- 渲染子组件
    for _, item in ipairs(self.widgets) do
        item.widget:render()
    end

    Color.reset()
end

-- 处理键盘输入
function Window:handle_key(key)
    if self.focused_widget then
        if self.focused_widget:handle_key(key) then
            return true
        end
    end

    -- Tab 切换焦点
    if key == "tab" then
        self:next_focus()
        return true
    elseif key == "shift_tab" then
        self:prev_focus()
        return true
    end

    return false
end

-- 处理鼠标输入
function Window:handle_mouse(event)
    local x, y = event.x, event.y

    -- 检查是否点击在窗口内
    if x < self.x or x >= self.x + self.width or
       y < self.y or y >= self.y + self.height then
        return false
    end

    -- 检查是否点击在关闭按钮
    if self.on_close and x == self.x + self.width - 1 and y == self.y then
        self.on_close(self)
        return true
    end

    -- 传递给子组件
    for i = #self.widgets, 1, -1 do
        local widget = self.widgets[i].widget
        if widget:contains(x, y) then
            self:set_focused_widget(widget)
            return widget:handle_mouse(event)
        end
    end

    return false
end

-- 移动窗口
function Window:move(dx, dy)
    self.x = self.x + dx
    self.y = self.y + dy
end

-- 调整大小
function Window:resize(width, height)
    if width < 10 then width = 10 end
    if height < 5 then height = 5 end

    self.width = width
    self.height = height

    if self.on_resize then
        self.on_resize(self)
    end
end

-- 最大化
function Window:maximize()
    local Screen = require("xiyuan_tui.screen")
    self.x = 1
    self.y = 1
    self.width, self.height = Screen.get_dimensions()
end

-- 最小化
function Window:minimize()
    self.visible = false
end

-- 还原
function Window:restore()
    self.visible = true
end

-- 关闭
function Window:close()
    if self.on_close then
        self.on_close(self)
    end
end

-- 销毁
function Window:destroy()
    for _, item in ipairs(self.widgets) do
        item.widget:destroy()
    end
    self.widgets = {}
end

M.Window = Window

-- 对话框
local Dialog = setmetatable({}, {__index = Window})
Dialog.__index = Dialog

function Dialog.new(options)
    local self = Window.new(options)

    self.type = options.type or "info"
    self.message = options.message or ""
    self.buttons = options.buttons or {"OK"}
    self.default_button = options.default_button or 1
    self.cancel_button = options.cancel_button or 2

    -- 居中显示
    local Screen = require("xiyuan_tui.screen")
    local width, height = Screen.get_dimensions()

    self.width = math.min(options.width or 50, width - 4)
    self.height = options.height or 8
    self.x = math.floor((width - self.width) / 2)
    self.y = math.floor((height - self.height) / 2)

    -- 添加按钮
    self.button_widgets = {}
    local button_width = 10
    local button_spacing = 2
    local total_buttons_width = #self.buttons * button_width +
                                 (#self.buttons - 1) * button_spacing
    local button_start_x = self.x + math.floor((self.width - total_buttons_width) / 2)
    local button_y = self.y + self.height - 2

    for i, text in ipairs(self.buttons) do
        local Widget = require("xiyuan_tui.widget")
        local btn = Widget.Button.new({
            x = button_start_x + (i - 1) * (button_width + button_spacing),
            y = button_y,
            width = button_width,
            height = 1,
            text = text,
        })

        if i == self.default_button then
            btn:focus()
            self.focused_widget = btn
        end

        self:add_widget(btn)
        table.insert(self.button_widgets, btn)
    end

    return setmetatable(self, Dialog)
end

function Dialog:render()
    if not self.visible then
        return
    end

    -- 绘制遮罩
    local Screen = require("xiyuan_tui.screen")
    local Color = require("xiyuan_tui.color")

    Color.bg("black")
    io.write(string.format("\027[2J"))
    Color.bg(0)
    Color.fg(0)
    io.write(string.rep(" ", 1000))
    Color.reset()

    -- 调用父类渲染
    Window.render(self)

    -- 绘制消息
    local Draw = require("xiyuan_tui.draw")
    local msg_y = self.y + 2
    local msg_x = self.x + 2
    local msg_width = self.width - 4

    Draw.text(msg_x, msg_y, self.message, msg_width)
end

function Dialog:get_result()
    return self.selected_button
end

M.Dialog = Dialog

-- 消息框
function M.message_box(options)
    return Dialog.new(options)
end

-- 确认框
function M.confirm(message, callback)
    return Dialog.new({
        type = "question",
        title = "确认",
        message = message,
        buttons = {"是", "否"},
        default_button = 1,
        cancel_button = 2,
        on_close = function(dialog)
            dialog.selected_button = dialog.cancel_button
            callback(dialog.selected_button == 1)
        end
    })
end

-- 输入框
function M.prompt(message, default_value, callback)
    local Dialog = require("xiyuan_tui.dialog")
    local Widget = require("xiyuan_tui.widget")

    local dialog = Dialog.new({
        title = "输入",
        message = message,
        buttons = {"确定", "取消"},
        width = 50,
        height = 7,
    })

    local input = Widget.Input.new({
        x = dialog.x + 2,
        y = dialog.y + 4,
        width = dialog.width - 4,
        value = default_value or "",
    })

    dialog:add_widget(input)
    dialog.focused_widget = input
    input:focus()

    return dialog
end

return M
