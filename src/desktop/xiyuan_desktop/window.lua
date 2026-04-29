---
--- 汐源邮箱桌面应用 - 窗口
---

local xiyuan_desktop_window = {}
local _M = xiyuan_desktop_window

_M._VERSION = "2.0.0"

-- ============================================
-- 窗口类型
-- ============================================

_M.WINDOW_TYPES = {
    NORMAL = "normal",       -- 普通窗口
    DIALOG = "dialog",       -- 对话框
    MODAL = "modal",         -- 模态窗口
    TOOL = "tool",           -- 工具窗口
    POPUP = "popup",         -- 弹出窗口
}

-- ============================================
-- 窗口状态
-- ============================================

_M.WINDOW_STATE = {
    NORMAL = "normal",
    MINIMIZED = "minimized",
    MAXIMIZED = "maximized",
    FULLSCREEN = "fullscreen",
}

-- ============================================
-- 窗口类
-- ============================================

local Window = {}
Window.__index = Window

-- 窗口 ID 计数器
local _window_id_counter = 0

function _M.create(options)
    options = options or {}

    _window_id_counter = _window_id_counter + 1

    local self = setmetatable({}, Window)

    -- 基本属性
    self.id = options.id or string.format("window_%d", _window_id_counter)
    self.type = options.type or _M.WINDOW_TYPES.NORMAL
    self.title = options.title or "汐源邮箱"
    self.icon = options.icon or nil

    -- 尺寸
    self.width = options.width or 800
    self.height = options.height or 600
    self.min_width = options.min_width or 400
    self.min_height = options.min_height or 300

    -- 位置
    self.x = options.x or 100
    self.y = options.y or 100
    self.position = options.position or "default"  -- default, center, mouse

    -- 状态
    self.state = _M.WINDOW_STATE.NORMAL
    self.visible = options.visible ~= false
    self.enabled = options.enabled ~= false
    self.resizable = options.resizable ~= false
    self.movable = options.movable ~= false
    self.closable = options.closable ~= false
    self.minimizable = options.minimizable ~= false
    self.maximizable = options.maximizable ~= false

    -- 样式
    self.decoration = options.decoration ~= false  -- 是否显示标题栏
    self.borderless = options.borderless or false
    self.transparent = options.transparent or false

    -- 透明度
    self.opacity = options.opacity or 1.0

    -- 内容
    self.content = options.content or nil  -- 主容器 widget

    -- 菜单栏和工具栏
    self.menu_bar = nil
    self.tool_bar = nil
    self.status_bar = nil

    -- 焦点
    self._focused = false
    self._focused_widget = nil
    self._modal_widget = nil

    -- 子窗口
    self.child_windows = {}

    -- 布局
    self.layout = nil

    -- 主题
    self.theme = nil

    -- 回调
    self.on_close = options.on_close
    self.on_resize = options.on_resize
    self.on_move = options.on_move
    self.on_focus = options.on_focus
    self.on_blur = options.on_blur
    self.on_show = options.on_show
    self.on_hide = options.on_hide

    -- 事件
    local xiyuan_event = require("xiyuan.xiyuan_event")
    self._event = xiyuan_event

    -- 父窗口
    self.parent = options.parent or nil
    self.app = nil

    return self
end

-- ============================================
-- 生命周期
-- ============================================

function Window:show()
    if not self.visible then
        self.visible = true
        self:_on_show()
        self._event.emit("window:show", {window = self})
    end
    return self
end

function Window:hide()
    if self.visible then
        self.visible = false
        self:_on_blur()
        self:_on_hide()
        self._event.emit("window:hide", {window = self})
    end
    return self
end

function Window:close()
    -- 关闭事件
    if self.on_close then
        local result = self.on_close(self)
        if result == false then
            return false  -- 阻止关闭
        end
    end

    self._event.emit("window:close", {window = self})

    -- 隐藏
    self:hide()

    -- 从父应用移除
    if self.app then
        self.app:remove_window(self)
    end

    return true
end

function Window:destroy()
    self:close()

    -- 销毁子窗口
    for _, child in ipairs(self.child_windows) do
        child:destroy()
    end
    self.child_windows = {}

    self.content = nil
    self.layout = nil

    self._event.emit("window:destroy", {window = self})
end

-- ============================================
-- 焦点
-- ============================================

function Window:focus()
    if not self._focused then
        self._focused = true
        self:_on_focus()
        self._event.emit("window:focus", {window = self})
    end
    return self
end

function Window:blur()
    if self._focused then
        self._focused = false
        self:_on_blur()
        self._event.emit("window:blur", {window = self})
    end
    return self
end

function Window:focused()
    return self._focused
end

function Window:set_focused_widget(widget)
    if self._focused_widget and self._focused_widget ~= widget then
        self._focused_widget:blur()
    end

    self._focused_widget = widget

    if widget then
        widget:focus()
    end
end

function Window:get_focused_widget()
    return self._focused_widget
end

-- ============================================
-- 状态
-- ============================================

function Window:minimize()
    if self.minimizable then
        self.state = _M.WINDOW_STATE.MINIMIZED
        self._event.emit("window:minimize", {window = self})
    end
end

function Window:maximize()
    if self.maximizable then
        if self.state == _M.WINDOW_STATE.MAXIMIZED then
            self.state = _M.WINDOW_STATE.NORMAL
        else
            self.state = _M.WINDOW_STATE.MAXIMIZED
        end
        self._event.emit("window:maximize", {window = self})
    end
end

function Window:restore()
    self.state = _M.WINDOW_STATE.NORMAL
    self._event.emit("window:restore", {window = self})
end

function Window:toggle_fullscreen()
    if self.state == _M.WINDOW_STATE.FULLSCREEN then
        self:restore()
    else
        self.state = _M.WINDOW_STATE.FULLSCREEN
        self._event.emit("window:fullscreen", {window = self})
    end
end

-- ============================================
-- 尺寸和位置
-- ============================================

function Window:set_size(width, height)
    self.width = math.max(self.min_width, width)
    self.height = math.max(self.min_height, height)
    self._event.emit("window:resize", {window = self, width = self.width, height = self.height})
    return self
end

function Window:set_position(x, y)
    self.x = x
    self.y = y
    self._event.emit("window:move", {window = self, x = x, y = y})
    return self
end

function Window:center()
    -- 在父窗口或屏幕中央居中
    -- 子类实现
    return self
end

function Window:get_bounds()
    return {
        x = self.x,
        y = self.y,
        width = self.width,
        height = self.height,
    }
end

function Window:set_bounds(bounds)
    self:set_position(bounds.x, bounds.y)
    self:set_size(bounds.width, bounds.height)
    return self
end

-- ============================================
-- 内容
-- ============================================

function Window:set_content(widget)
    self.content = widget
    if widget then
        widget.parent = self
    end
    return self
end

function Window:get_content()
    return self.content
end

function Window:set_layout(layout)
    self.layout = layout
    if layout then
        layout.parent = self
    end
    return self
end

function Window:get_layout()
    return self.layout
end

-- ============================================
-- 菜单和工具栏
-- ============================================

function Window:set_menu_bar(menu_bar)
    self.menu_bar = menu_bar
    if menu_bar then
        menu_bar.parent = self
    end
    return self
end

function Window:set_tool_bar(tool_bar)
    self.tool_bar = tool_bar
    if tool_bar then
        tool_bar.parent = self
    end
    return self
end

function Window:set_status_bar(status_bar)
    self.status_bar = status_bar
    if status_bar then
        status_bar.parent = self
    end
    return self
end

-- ============================================
-- 子窗口
-- ============================================

function Window:add_child_window(window)
    if window then
        window.parent = self
        table.insert(self.child_windows, window)
    end
    return self
end

function Window:remove_child_window(window)
    for i, w in ipairs(self.child_windows) do
        if w == window then
            table.remove(self.child_windows, i)
            window.parent = nil
            return true
        end
    end
    return false
end

function Window:get_child_windows()
    return self.child_windows
end

-- ============================================
-- 模态
-- ============================================

function Window:set_modal(modal)
    if modal then
        self._modal_widget = modal
        -- 禁用其他窗口
    else
        self._modal_widget = nil
    end
end

function Window:get_modal_widget()
    return self._modal_widget
end

-- ============================================
-- 更新和渲染
-- ============================================

function Window:update()
    -- 更新布局
    if self.layout then
        self.layout:update()
    end

    -- 更新内容
    if self.content then
        self.content:update()
    end
end

function Window:render()
    if not self.visible then
        return
    end

    -- 渲染背景
    self:_render_background()

    -- 渲染布局/内容
    if self.layout then
        self.layout:render()
    elseif self.content then
        self.content:render()
    end
end

function Window:_render_background()
    -- 使用主题颜色
    local bg = self.theme and self.theme.colors.window_bg or 0x1E
    -- 原生渲染绑定
end

-- ============================================
-- 主题
-- ============================================

function Window:set_theme(theme)
    self.theme = theme

    if self.content then
        self.content:set_theme(theme)
    end

    if self.layout then
        self.layout:set_theme(theme)
    end

    for _, child in ipairs(self.child_windows) do
        child:set_theme(theme)
    end
end

-- ============================================
-- 事件回调
-- ============================================

function Window:_on_show()
    if self.on_show then
        self.on_show(self)
    end
end

function Window:_on_hide()
    if self.on_hide then
        self.on_hide(self)
    end
end

function Window:_on_focus()
    if self.on_focus then
        self.on_focus(self)
    end
end

function Window:_on_blur()
    if self.on_blur then
        self.on_blur(self)
    end
end

-- ============================================
-- 事件处理（由原生绑定调用）
-- ============================================

function Window:handle_event(event)
    -- 处理原生事件
    if event.type == "close" then
        return self:close()
    elseif event.type == "resize" then
        self:set_size(event.width, event.height)
    elseif event.type == "move" then
        self:set_position(event.x, event.y)
    elseif event.type == "focus" then
        self:focus()
    elseif event.type == "blur" then
        self:blur()
    end

    -- 分发给 widget
    if self.content then
        self.content:handle_event(event)
    end

    return true
end

return _M
