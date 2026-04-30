--[[
  xiyuan_desktop/window.lua - Desktop 窗口组件

  提供桌面窗口的创建、管理和渲染
]]

local Window = {}
Window.__index = Window

-- 窗口状态
local WINDOW_STATE = {
    NORMAL = "normal",
    MINIMIZED = "minimized",
    MAXIMIZED = "maximized",
    FULLSCREEN = "fullscreen",
    MODAL = "modal",
}

-- 窗口样式
local WINDOW_STYLE = {
    NORMAL = "normal",
    DIALOG = "dialog",
    TOOL = "tool",
    POPUP = "popup",
}

-- 创建窗口
function Window.new(config)
    local self = setmetatable({}, Window)

    -- 基本属性
    self.id = config.id or "window_" .. os.time()
    self.title = config.title or "Untitled"
    self.x = config.x or 100
    self.y = config.y or 100
    self.width = config.width or 800
    self.height = config.height or 600
    self.min_width = config.min_width or 400
    self.min_height = config.min_height or 300
    self.max_width = config.max_width or 4096
    self.max_height = config.max_height or 4096

    -- 状态
    self.state = WINDOW_STATE.NORMAL
    self.style = config.style or WINDOW_STYLE.NORMAL
    self.visible = config.visible ~= false
    self.enabled = config.enabled ~= false
    self.focusable = config.focusable ~= false
    self.modal = config.modal or false
    self.resizable = config.resizable ~= false
    self.movable = config.movable ~= false

    -- 外观
    self.bg = config.bg or " "
    self.fg = config.fg or "│"
    self.borderless = config.borderless or false
    self.title_bar = config.title_bar ~= false
    self.show_maximize = config.show_maximize ~= false
    self.show_minimize = config.show_minimize ~= false
    self.show_close = config.show_close ~= false

    -- 内容
    self.content = config.content
    self.layout = config.layout

    -- 回调
    self.on_close = config.on_close
    self.on_minimize = config.on_minimize
    self.on_maximize = config.on_maximize
    self.on_restore = config.on_restore
    self.on_focus = config.on_focus
    self.on_blur = config.on_blur
    self.on_resize = config.on_resize
    self.on_move = config.on_move

    -- 父窗口
    self.parent = config.parent
    self.application = nil

    -- 子组件
    self.widgets = {}
    self.focused_widget = nil

    -- Z-Order
    self.z_index = 0

    -- 最大化前的尺寸
    self.prev_bounds = nil

    return self
end

-- 显示窗口
function Window:show()
    self.visible = true
    self:render()
end

-- 隐藏窗口
function Window:hide()
    self.visible = false
end

-- 聚焦窗口
function Window:focus()
    if not self.enabled then
        return
    end

    if self.application then
        self.application:set_active_window(self)
    end

    if self.on_focus then
        self.on_focus(self)
    end
end

-- 失焦窗口
function Window:blur()
    if self.on_blur then
        self.on_blur(self)
    end
end

-- 关闭窗口
function Window:close()
    if self.on_close then
        local prevent = self.on_close(self)
        if prevent == false then
            return false
        end
    end

    self:hide()
    self.visible = false

    return true
end

-- 最小化
function Window:minimize()
    self.state = WINDOW_STATE.MINIMIZED
    self.visible = false

    if self.on_minimize then
        self.on_minimize(self)
    end
end

-- 最大化
function Window:maximize()
    if self.state == WINDOW_STATE.MAXIMIZED then
        return self:restore()
    end

    -- 保存当前尺寸
    self.prev_bounds = {
        x = self.x,
        y = self.y,
        width = self.width,
        height = self.height,
    }

    self.state = WINDOW_STATE.MAXIMIZED

    -- 设为屏幕大小
    local screen = self:_get_screen_size()
    self.x = 0
    self.y = 0
    self.width = screen.width
    self.height = screen.height

    if self.on_maximize then
        self.on_maximize(self)
    end
end

-- 还原
function Window:restore()
    if self.state ~= WINDOW_STATE.MAXIMIZED and
       self.state ~= WINDOW_STATE.MINIMIZED then
        return
    end

    if self.prev_bounds then
        self.x = self.prev_bounds.x
        self.y = self.prev_bounds.y
        self.width = self.prev_bounds.width
        self.height = self.prev_bounds.height
    end

    self.state = WINDOW_STATE.NORMAL
    self.visible = true

    if self.on_restore then
        self.on_restore(self)
    end
end

-- 全屏
function Window:toggle_fullscreen()
    if self.state == WINDOW_STATE.FULLSCREEN then
        self.state = WINDOW_STATE.NORMAL
    else
        self.prev_bounds = {
            x = self.x,
            y = self.y,
            width = self.width,
            height = self.height,
        }
        self.state = WINDOW_STATE.FULLSCREEN

        local screen = self:_get_screen_size()
        self.x = 0
        self.y = 0
        self.width = screen.width
        self.height = screen.height
    end
end

-- 设置位置
function Window:set_position(x, y)
    if not self.movable then
        return
    end

    self.x = x
    self.y = y

    if self.on_move then
        self.on_move(self, x, y)
    end
end

-- 设置大小
function Window:set_size(width, height)
    if not self.resizable then
        return
    end

    -- 限制大小
    width = math.max(self.min_width, math.min(self.max_width, width))
    height = math.max(self.min_height, math.min(self.max_height, height))

    self.width = width
    self.height = height

    if self.on_resize then
        self.on_resize(self, width, height)
    end
end

-- 设置标题
function Window:set_title(title)
    self.title = title
end

-- 获取标题
function Window:get_title()
    return self.title
end

-- 添加组件
function Window:add_widget(widget)
    widget.parent = self
    table.insert(self.widgets, widget)
    return self
end

-- 移除组件
function Window:remove_widget(widget)
    for i, w in ipairs(self.widgets) do
        if w == widget then
            widget.parent = nil
            table.remove(self.widgets, i)
            return true
        end
    end
    return false
end

-- 获取组件
function Window:get_widget(id)
    for _, widget in ipairs(self.widgets) do
        if widget.id == id then
            return widget
        end
    end
    return nil
end

-- 设置焦点组件
function Window:set_focused_widget(widget)
    local old = self.focused_widget
    self.focused_widget = widget

    if old and old ~= widget then
        old:on_blur()
    end

    if widget then
        widget:on_focus()
    end
end

-- 获取焦点组件
function Window:get_focused_widget()
    return self.focused_widget
end

-- 更新
function Window:update()
    -- 更新子组件
    for _, widget in ipairs(self.widgets) do
        if widget.update then
            widget:update()
        end
    end
end

-- 渲染
function Window:render()
    if not self.visible then
        return
    end

    -- 在实际 GUI 模式下，这里会调用原生渲染
    -- 这里提供占位实现

    -- 触发渲染事件
    self:_emit("render")
end

-- 获取屏幕大小
function Window:_get_screen_size()
    return {
        width = 1920,
        height = 1080,
    }
end

-- 触发事件
function Window:_emit(event, ...)
    if self.events and self.events[event] then
        for _, callback in ipairs(self.events[event]) do
            callback(self, ...)
        end
    end
end

-- 获取边界
function Window:get_bounds()
    return {
        x = self.x,
        y = self.y,
        width = self.width,
        height = self.height,
    }
end

-- 设置边界
function Window:set_bounds(bounds)
    self:set_position(bounds.x, bounds.y)
    self:set_size(bounds.width, bounds.height)
end

-- 获取信息
function Window:get_info()
    return {
        id = self.id,
        title = self.title,
        bounds = self:get_bounds(),
        state = self.state,
        style = self.style,
        visible = self.visible,
        enabled = self.enabled,
        modal = self.modal,
    }
end

Window.STATE = WINDOW_STATE
Window.STYLE = WINDOW_STYLE

return Window
