--[[
    GUI Window Widget
    GUI 窗口控件

    Top-level window component, supports maximize, minimize, close operations
    顶层窗口组件，支持最大化、最小化、关闭等操作
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
--[[
    窗口样式
]]
_M.WindowStyle = {
    NORMAL = "normal",
    DIALOG = "dialog",
    POPUP = "popup",
}
--[[
    创建窗口
    @param options table 配置选项
    @return Window
]]
function _M.new(options)
    options = options or {}

    local window = Base.new()
    setmetatable(window, { __index = _M.Window })

    -- 窗口属性
    window.type = "Window"
    window.title = options.title or "窗口"
    window.style = _M.WindowStyle.NORMAL

    -- 尺寸和位置
    window.x = options.x or 0
    window.y = options.y or 0
    window.width = options.width or 80
    window.height = options.height or 24

    -- 窗口标志
    window.flags = {
        visible = true,
        enabled = true,
        focused = true,
        modal = false,
        closable = true,
        resizable = true,
        movable = true,
    }

    -- 窗口装饰
    window.show_title_bar = options.show_title_bar ~= false
    window.show_border = options.show_border ~= false

    -- 背景和前景色
    window.bg_color = options.bg_color or Style.color(30, 30, 30)
    window.fg_color = options.fg_color or Style.color(255, 255, 255)
    window.border_color = options.border_color or Style.color(100, 100, 100)

    -- 状态栏
    window.status_text = ""

    -- 内容区域（去除装饰后的区域）
    window.content_rect = {
        x = 0,
        y = 0,
        width = window.width,
        height = window.height
    }

    -- 计算内容区域
    _M._update_content_rect(window)

    -- 启用事件
    Event.enable_events(window)

    -- 绑定事件
    Event.on(window, Event.EventType.CLOSE, function(event)
        if window.on_close then
            return window:on_close(event)
        end
        return true
    end)

    Event.on(window, Event.EventType.RESIZE, function(_)
        _M._update_content_rect(window)
    end)

    return window
end
--[[
    更新内容区域
    @param window Window
]]
function _M._update_content_rect(window)
    local offset_x = 0
    local offset_y = 0
    local offset_w = 0
    local offset_h = 0

    if window.show_title_bar then
        offset_y = 1
        offset_h = offset_h + 1
    end

    if window.show_border then
        offset_x = 1
        offset_y = offset_y + 1
        offset_w = 2
        offset_h = offset_h + 2
    end

    window.content_rect = {
        x = offset_x,
        y = offset_y,
        width = window.width - offset_w,
        height = window.height - offset_h
    }
end
--[[
    设置标题
    @param title string 标题
]]
function _M.Window:set_title(title)
    self.title = title
    self:mark_dirty()
end
--[[
    获取标题
    @return string 标题
]]
function _M.Window:get_title()
    return self.title
end
--[[
    设置模态
    @param modal boolean 是否模态
]]
function _M.Window:set_modal(modal)
    self.flags.modal = modal
end
--[[
    关闭窗口
    @return boolean 是否成功
]]
function _M.Window:close()
    local event = Event.new_event(Event.EventType.CLOSE, self)
    Event.emit(self, event, true)

    if event.stopped then
        return false
    end

    self:hide()
    return true
end
--[[
    渲染窗口
    @param renderer Renderer 渲染器
]]
function _M.Window:render(renderer)
    if not self.flags.visible then return end

    -- 渲染边框和标题栏
    if self.show_border then
        renderer:draw_box(self.x, self.y, self.width, self.height, self.title, {
            bg = self.bg_color,
            color = self.fg_color,
            border_color = self.border_color,
            border_bg = self.border_color,
        })
    elseif self.show_title_bar then
        -- 仅渲染标题栏
        local title_bar_bg = Style.color(self.border_color.r - 20, self.border_color.g - 20, self.border_color.b - 20)
        renderer:fill_rect(self.x, self.y, self.width, 1, title_bar_bg)
        renderer:draw_text(self.title, self.x + 1, self.y, {
            max_width = self.width - 2,
            align = "left",
            color = self.fg_color,
        })
    else
        -- 无装饰，渲染背景
        renderer:fill_rect(self.x, self.y, self.width, self.height, self.bg_color)
    end

    -- 渲染状态栏
    if self.status_text and self.status_text ~= "" then
        renderer:fill_rect(self.x, self.y + self.height - 1, self.width, 1, self.border_color)
        renderer:draw_text(self.status_text, self.x + 1, self.y + self.height - 1, {
            max_width = self.width - 2,
            align = "left",
            color = self.fg_color,
        })
    end
end
--[[
    渲染内容区域
    @param renderer Renderer 渲染器
]]
function _M.Window:render_content(renderer)
    if not self.flags.visible then return end

    local rect = self.content_rect
    renderer:fill_rect(rect.x, rect.y, rect.width, rect.height, self.bg_color)
end
--[[
    命中测试
    @param x number X坐标（相对于窗口）
    @param y number Y坐标（相对于窗口）
    @return Widget|nil 命中的组件
]]
function _M.Window:hit_test(x, y)
    if not self.flags.visible then return nil end
    if not self:Base_hit_test(x, y) then return nil end

    -- 从后向前检查子组件
    for i = #self.children, 1, -1 do
        local child = self.children[i]
        local local_x = x - child.x
        local local_y = y - child.y

        if child:hit_test(local_x, local_y) then
            return child
        end
    end

    return self
end
-- 保存基类的hit_test方法
_M.Window.Base_hit_test = Base.Widget.hit_test
--[[
    移动窗口
    @param dx number X方向位移
    @param dy number Y方向位移
]]
function _M.Window:move(dx, dy)
    self.x = self.x + dx
    self.y = self.y + dy
    self:mark_dirty()
end
--[[
    调整窗口大小
    @param dw number 宽度变化
    @param dh number 高度变化
]]
function _M.Window:resize(dw, dh)
    local new_width = math.max(20, self.width + dw)
    local new_height = math.max(10, self.height + dh)

    self.width = new_width
    self.height = new_height
    _M._update_content_rect(self)

    local event = Event.new_event(Event.EventType.RESIZE, self)
    Event.emit(self, event, true)

    self:mark_dirty()
end
--[[
    设置状态文本
    @param text string 状态文本
]]
function _M.Window:set_status(text)
    self.status_text = text
    self:mark_dirty()
end
--[[
    获取内容区域
    @return table { x, y, width, height }
]]
function _M.Window:get_content_rect()
    return self.content_rect
end
--============================================
-- 多窗口支持扩展 / Multi-window Support Extension
--============================================
-- 窗口层级 / Window levels
_M.WindowLevel = {
    DESKTOP = 0,
    NORMAL = 100,
    FLOAT = 200,
    DIALOG = 300,
    POPUP = 400,
    TOOLTIP = 500,
}
-- 窗口状态 / Window states
_M.WindowState = {
    NORMAL = "normal",
    MINIMIZED = "minimized",
    MAXIMIZED = "maximized",
    FULLSCREEN = "fullscreen",
}
--[[
    设置窗口层级 / Set window level
    @param level number 层级值 / Level value
]]
function _M.Window:setLevel(level)
    self.level = level or _M.WindowLevel.NORMAL
end
--[[
    获取窗口层级 / Get window level
    @return number
]]
function _M.Window:getLevel()
    return self.level or _M.WindowLevel.NORMAL
end
--[[
    设置窗口状态 / Set window state
    @param state string 窗口状态 / Window state
    @param prevBounds table 之前的大小（用于恢复）/ Previous bounds (for restore)
]]
function _M.Window:setState(state, prevBounds)
    local oldState = self.state
    self.state = state
    self.prevState = oldState

    -- 保存最大化前的状态
    if state == _M.WindowState.MAXIMIZED and oldState == _M.WindowState.NORMAL then
        self.prevBounds = prevBounds or {
            x = self.x, y = self.y, width = self.width, height = self.height
        }
    end

    -- 触发状态变更事件 / Emit state change event
    Event.emit(self, Event.EventType.CUSTOM .. "_state_changed", {
        oldState = oldState,
        newState = state,
    })
end
--[[
    获取窗口状态 / Get window state
    @return string
]]
function _M.Window:getState()
    return self.state or _M.WindowState.NORMAL
end
--[[
    最小化窗口 / Minimize window
]]
function _M.Window:minimize()
    self:setState(_M.WindowState.MINIMIZED)
    Event.emit(self, Event.EventType.CUSTOM .. "_minimize", {})
end
--[[
    最大化窗口 / Maximize window
]]
function _M.Window:maximize()
    self:setState(_M.WindowState.MAXIMIZED)
    Event.emit(self, Event.EventType.CUSTOM .. "_maximize", {})
end
--[[
    还原窗口 / Restore window
]]
function _M.Window:restore()
    if self.prevBounds then
        self.x = self.prevBounds.x
        self.y = self.prevBounds.y
        self.width = self.prevBounds.width
        self.height = self.prevBounds.height
        _M._update_content_rect(self)
    end
    self:setState(_M.WindowState.NORMAL)
    Event.emit(self, Event.EventType.CUSTOM .. "_restore", {})
end
--[[
    切换最大化状态 / Toggle maximized state
]]
function _M.Window:toggleMaximize()
    if self.state == _M.WindowState.MAXIMIZED then
        self:restore()
    else
        self:maximize()
    end
end
--[[
    设置窗口ID / Set window ID
    @param id string 窗口ID / Window ID
]]
function _M.Window:setId(id)
    self.id = id
end
--[[
    获取窗口ID / Get window ID
    @return string
]]
function _M.Window:getId()
    return self.id
end
--[[
    设置Z轴顺序 / Set Z-order
    @param order string "front" or "back"
]]
function _M.Window:setZOrder(order)
    Event.emit(self, Event.EventType.CUSTOM .. "_zorder_change", {
        order = order,
    })
end
--[[
    置顶窗口 / Bring to front
]]
function _M.Window:bringToFront()
    self:setZOrder("front")
end
--[[
    置底窗口 / Send to back
]]
function _M.Window:sendToBack()
    self:setZOrder("back")
end
--[[
    激活窗口 / Activate window
]]
function _M.Window:activate()
    Event.emit(self, Event.EventType.CUSTOM .. "_activate", {})
end
--[[
    获取窗口是否活动 / Check if window is active
    @return boolean
]]
function _M.Window:isActive()
    return self.isActiveWindow or false
end
--[[
    获取窗口边界 / Get window bounds
    @return table
]]
function _M.Window:getBounds()
    return {
        x = self.x,
        y = self.y,
        width = self.width,
        height = self.height,
    }
end
--[[
    设置窗口边界 / Set window bounds
    @param x number X坐标 / X coordinate
    @param y number Y坐标 / Y coordinate
    @param width number 宽度 / Width
    @param height number 高度 / Height
]]
function _M.Window:setBounds(x, y, width, height)
    self.x = x
    self.y = y
    self.width = width
    self.height = height
    _M._update_content_rect(self)
    Event.emit(self, Event.EventType.RESIZE, {})
end
--[[
    居中显示 / Center on screen
    @param screenWidth number 屏幕宽度 / Screen width
    @param screenHeight number 屏幕高度 / Screen height
]]
function _M.Window:centerOnScreen(screenWidth, screenHeight)
    screenWidth = screenWidth or 80
    screenHeight = screenHeight or 24
    self.x = math.max(0, (screenWidth - self.width) // 2)
    self.y = math.max(0, (screenHeight - self.height) // 2)
end
--[[
    添加控件到内容区域 / Add widget to content area
    @param widget Widget 控件
    @param index number 位置（可选）/ Position (optional)
]]
function _M.Window:add_content(widget, index)
    local rect = self.content_rect
    widget.x = widget.x + rect.x
    widget.y = widget.y + rect.y
    self:add_child(widget, index)
end
return _M
