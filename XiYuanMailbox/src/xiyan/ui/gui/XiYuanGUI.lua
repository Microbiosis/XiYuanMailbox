--- XiYuanGUI.lua - GUI 主入口
-- GUI 主模块，窗口和视图管理
-- @module XiYuanGUI
-- @release V3.3.0

local XiYuanEvent = require("xiyan.ui.gui.XiYuanEvent")
local XiYuanWidget = require("xiyan.ui.gui.XiYuanWidget")
local XiYuanDialog = require("xiyan.ui.gui.XiYuanDialog")
local XiYuanLayout = require("xiyan.ui.gui.XiYuanLayout")

local XiYuanGUI = {}
XiYuanGUI.__index = XiYuanGUI

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 平台类型
XiYuanGUI.PLATFORM = {
    GTK = "gtk",
    QT = "qt",
    TK = "tk",
    WINDOWS = "windows",
    MACOS = "macos",
    TERMINAL = "terminal",
}

--- 视图类型
XiYuanGUI.VIEW_TYPE = {
    INBOX = "inbox",
    SENT = "sent",
    DRAFTS = "drafts",
    TRASH = "trash",
    FOLDER = "folder",
    COMPOSE = "compose",
    SETTINGS = "settings",
    ABOUT = "about",
}

--- 窗口状态
XiYuanGUI.WINDOW_STATE = {
    NORMAL = "normal",
    MINIMIZED = "minimized",
    MAXIMIZED = "maximized",
    FULLSCREEN = "fullscreen",
}

--- 主题模式
XiYuanGUI.THEME_MODE = {
    LIGHT = "light",
    DARK = "dark",
    SYSTEM = "system",
}

--- 通知优先级
XiYuanGUI.NOTIFY_PRIORITY = {
    LOW = 0,
    NORMAL = 1,
    HIGH = 2,
    CRITICAL = 3,
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 GUI 实例
---@param options table|nil 配置选项
---@return table
function XiYuanGUI.new(options)
    local self = setmetatable({}, XiYuanGUI)

    -- 合并选项
    self._options = options or {}
    self._options.title = self._options.title or "汐源邮箱"
    self._options.width = self._options.width or 1024
    self._options.height = self._options.height or 768
    self._options.theme = self._options.theme or "default"
    self._options.theme_mode = self._options.theme_mode or XiYuanGUI.THEME_MODE.LIGHT

    -- 状态
    self._state = XiYuanGUI.WINDOW_STATE.NORMAL
    self._platform = nil
    self._running = false
    self._current_view = XiYuanGUI.VIEW_TYPE.INBOX
    self._previous_view = nil

    -- 组件和数据
    self._components = {}
    self._data = {}
    self._properties = {}
    self._callbacks = {}
    self._next_id = 1

    -- 初始化子模块
    self:_init_modules()

    -- 检测平台
    self:_detect_platform()

    return self
end

--- 初始化子模块
---@local
function XiYuanGUI:_init_modules()
    -- 事件模块
    self._events = XiYuanEvent.new(self)

    -- Widget 模块
    self._widgets = XiYuanWidget.new(self)

    -- 对话框模块
    self._dialogs = XiYuanDialog.new(self)

    -- 布局模块
    self._layouts = XiYuanLayout.new(self)
end

--- 检测平台
---@local
function XiYuanGUI:_detect_platform()
    -- 检测操作系统
    local os_name = jit and jit.os or "Unknown"
    if os_name == "Windows" then
        self._platform = XiYuanGUI.PLATFORM.WINDOWS
    elseif os_name == "OSX" then
        self._platform = XiYuanGUI.PLATFORM.MACOS
    elseif os_name == "Linux" then
        -- 尝试检测桌面环境
        self._platform = XiYuanGUI.PLATFORM.TERMINAL
    else
        self._platform = XiYuanGUI.PLATFORM.TERMINAL
    end
end

------------------------------------------------------------------------------
-- 窗口操作
------------------------------------------------------------------------------

--- 显示窗口
function XiYuanGUI:show()
    self:_platform_show_window()
end

--- 隐藏窗口
function XiYuanGUI:hide()
    self:_platform_hide_window()
end

--- 关闭窗口
function XiYuanGUI:close()
    self._running = false
end

--- 设置窗口标题
---@param title string 标题
function XiYuanGUI:set_title(title)
    self._options.title = title
    self:_platform_set_title(title)
end

--- 获取窗口标题
---@return string
function XiYuanGUI:get_title()
    return self._options.title
end

--- 设置窗口大小
---@param width number 宽度
---@param height number 高度
function XiYuanGUI:set_size(width, height)
    self._options.width = width
    self._options.height = height
    self:_platform_set_size(width, height)
end

--- 获取窗口大小
---@return number, number
function XiYuanGUI:get_size()
    return self._options.width, self._options.height
end

--- 设置窗口位置
---@param x number X 坐标
---@param y number Y 坐标
function XiYuanGUI:set_position(x, y)
    self._options.x = x
    self._options.y = y
    self:_platform_set_position(x, y)
end

--- 获取窗口位置
---@return number, number
function XiYuanGUI:get_position()
    return self._options.x or 0, self._options.y or 0
end

--- 居中窗口
function XiYuanGUI:center()
    self:_platform_center_window()
end

--- 最小化
function XiYuanGUI:minimize()
    self:set_state(XiYuanGUI.WINDOW_STATE.MINIMIZED)
end

--- 最大化
function XiYuanGUI:maximize()
    self:set_state(XiYuanGUI.WINDOW_STATE.MAXIMIZED)
end

--- 还原
function XiYuanGUI:restore()
    self:set_state(XiYuanGUI.WINDOW_STATE.NORMAL)
end

--- 全屏
function XiYuanGUI:toggle_fullscreen()
    if self._state == XiYuanGUI.WINDOW_STATE.FULLSCREEN then
        self:restore()
    else
        self:set_state(XiYuanGUI.WINDOW_STATE.FULLSCREEN)
    end
end

--- 设置窗口状态
---@param state string 状态
function XiYuanGUI:set_state(state)
    self._state = state
    self:_platform_set_state(state)
end

--- 获取窗口状态
---@return string
function XiYuanGUI:get_state()
    return self._state
end

--- 请求注意
---@param critical boolean 是否紧急
function XiYuanGUI:request_attention(critical)
    self:_platform_request_attention(critical)
end

------------------------------------------------------------------------------
-- 视图操作
------------------------------------------------------------------------------

--- 切换视图
---@param view_type string 视图类型
---@param options table|nil 选项
function XiYuanGUI:switch_view(view_type, options)
    self._previous_view = self._current_view
    self._current_view = view_type
    self._view_options = options
    self:_emit("view_changed", view_type, options)
end

--- 获取当前视图
---@return string
function XiYuanGUI:get_current_view()
    return self._current_view
end

--- 获取上一个视图
---@return string|nil
function XiYuanGUI:get_previous_view()
    return self._previous_view
end

------------------------------------------------------------------------------
-- 侧边栏
------------------------------------------------------------------------------

--- 设置侧边栏可见性
---@param visible boolean 是否可见
function XiYuanGUI:set_sidebar_visible(visible)
    self._options.sidebar_visible = visible
    self:_platform_set_sidebar_visible(visible)
end

--- 获取侧边栏可见性
---@return boolean
function XiYuanGUI:is_sidebar_visible()
    return self._options.sidebar_visible ~= false
end

------------------------------------------------------------------------------
-- 主题
------------------------------------------------------------------------------

--- 设置主题模式
---@param mode string 主题模式
function XiYuanGUI:set_theme_mode(mode)
    self._options.theme_mode = mode
    self:_emit("theme_mode_changed", mode)
end

--- 获取主题模式
---@return string
function XiYuanGUI:get_theme_mode()
    return self._options.theme_mode
end

--- 切换主题
function XiYuanGUI:toggle_theme()
    local current = self._options.theme_mode
    if current == XiYuanGUI.THEME_MODE.LIGHT then
        self:set_theme_mode(XiYuanGUI.THEME_MODE.DARK)
    else
        self:set_theme_mode(XiYuanGUI.THEME_MODE.LIGHT)
    end
end

--- 应用主题
---@param theme table 主题数据
function XiYuanGUI:apply_theme(theme)
    self:_platform_apply_theme(theme)
    self:_emit("theme_applied", theme)
end

------------------------------------------------------------------------------
-- 事件
------------------------------------------------------------------------------

--- 注册事件
---@param event string 事件名
---@param callback function 回调
function XiYuanGUI:on(event, callback)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], callback)
end

--- 移除事件
---@param event string 事件名
---@param callback function|nil 回调
function XiYuanGUI:off(event, callback)
    if not self._callbacks[event] then
        return
    end

    if callback then
        for i, cb in ipairs(self._callbacks[event]) do
            if cb == callback then
                table.remove(self._callbacks[event], i)
            end
        end
    else
        self._callbacks[event] = {}
    end
end

--- 触发事件
---@local
function XiYuanGUI:_emit(event, ...)
    local callbacks = self._callbacks[event]
    if callbacks then
        for _, callback in ipairs(callbacks) do
            pcall(callback, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 平台特定实现（需要原生 GUI 库：GTK/Qt/Cocoa）
------------------------------------------------------------------------------

function XiYuanGUI:_platform_show_window()
    self._visible = true
end

function XiYuanGUI:_platform_hide_window()
    self._visible = false
end

function XiYuanGUI:_platform_set_state(state)
    self._window_state = state
end

function XiYuanGUI:_platform_set_title(title)
    self._title = title
end

function XiYuanGUI:_platform_set_size(w, h)
    self._width, self._height = w, h
end

function XiYuanGUI:_platform_set_position(x, y)
    self._x, self._y = x, y
end

function XiYuanGUI:_platform_center_window()
    -- 居中逻辑由布局管理器处理
end

function XiYuanGUI:_platform_request_attention(critical)
    -- 通知系统处理（通过 XiYuanNotify）
end

function XiYuanGUI:_platform_set_sidebar_visible(visible)
    self._sidebar_visible = visible
end

function XiYuanGUI:_platform_apply_theme(theme)
    self._current_theme = theme or self._current_theme
    self:_emit("theme_changed", self._current_theme)
end

------------------------------------------------------------------------------
-- 运行循环
------------------------------------------------------------------------------

--- 运行主循环
---@param callback function|nil 每帧回调
function XiYuanGUI:run(callback)
    self._running = true
    self:show()

    while self._running do
        -- 处理事件
        self:_process_events()

        -- 调用帧回调
        if callback then
            callback()
        end

        -- 简单延时
        if not self._options.no_delay then
            -- 在实际实现中，这里会等待下一个事件
        end
    end
end

--- 处理事件
---@local
function XiYuanGUI:_process_events()
    -- 在实际实现中，这里会处理 GUI 事件队列
end

------------------------------------------------------------------------------
-- 邮件操作
------------------------------------------------------------------------------

function XiYuanGUI:show_mail(mail)
    self._current_mail = mail
    self:switch_view(XiYuanGUI.VIEW_TYPE.MAIL, { mail = mail })
    self:_emit("mail_opened", mail)
end

function XiYuanGUI:show_mail_preview(mail)
    self._preview_mail = mail
    self:_emit("mail_preview", mail)
end

function XiYuanGUI:close_mail_preview()
    self._preview_mail = nil
    self:_emit("mail_preview_closed")
end
function XiYuanGUI:select_mail(uid)
    self:_emit("mail_selected", uid)
end

------------------------------------------------------------------------------
-- 撰写邮件
------------------------------------------------------------------------------

--- 打开撰写窗口
---@param options table|nil 选项
function XiYuanGUI:open_composer(options)
    options = options or {}
    self:switch_view(XiYuanGUI.VIEW_TYPE.COMPOSE, options)
end

--- 关闭撰写窗口
function XiYuanGUI:close_composer()
    self:switch_view(self._previous_view or XiYuanGUI.VIEW_TYPE.INBOX)
end

------------------------------------------------------------------------------
-- 菜单（委托给平台后端或 TUI 回退）
------------------------------------------------------------------------------

function XiYuanGUI:create_menu(items)
    self._menus = self._menus or {}
    local id = #self._menus + 1
    self._menus[id] = { items = items }
    return id
end

function XiYuanGUI:create_context_menu(items)
    self._context_menu = { items = items }
    return self._context_menu
end

------------------------------------------------------------------------------
-- 系统托盘（通知系统处理桌面通知，托盘图标需原生后端）
------------------------------------------------------------------------------

function XiYuanGUI:create_tray_icon(icon, tooltip)
    self._tray_icon = icon
    self._tray_tooltip = tooltip
end

function XiYuanGUI:remove_tray_icon()
    self._tray_icon = nil
    self._tray_tooltip = nil
end

function XiYuanGUI:show_tray_message(title, message, icon)
    -- 通过 XiYuanNotify 发送桌面通知
    if self._notify then
        self._notify:show({ title = title, message = message, icon = icon })
    end
end

function XiYuanGUI:set_tray_tooltip(tooltip)
    self._tray_tooltip = tooltip
end

------------------------------------------------------------------------------
-- 数据操作
------------------------------------------------------------------------------

--- 设置数据
---@param key string 键
---@param value any 值
function XiYuanGUI:set(key, value)
    self._data[key] = value
end

--- 获取数据
---@param key string 键
---@return any
function XiYuanGUI:get(key)
    return self._data[key]
end

--- 获取所有数据
---@return table
function XiYuanGUI:get_all()
    return self._data
end

--- 设置属性
---@param id string|number 组件ID
---@param property string 属性名
---@param value any 值
---@return boolean
function XiYuanGUI:set_property(id, property, value)
    self._properties = self._properties or {}
    self._properties[tostring(id)] = self._properties[tostring(id)] or {}
    self._properties[tostring(id)][property] = value
    return true
end

--- 获取属性
---@param id string|number 组件ID
---@param property string 属性名
---@return any
function XiYuanGUI:get_property(id, property)
    self._properties = self._properties or {}
    if self._properties[tostring(id)] then
        return self._properties[tostring(id)][property]
    end
    if self._components and self._components[tostring(id)] then
        return self._components[tostring(id)][property]
    end
    return nil
end

--- 设置位置
---@param x number X 坐标
---@param y number Y 坐标
function XiYuanGUI:set_position(x, y)
    self._options.x = x
    self._options.y = y
end

--- 获取位置
---@return number, number
function XiYuanGUI:get_position()
    return self._options.x or 0, self._options.y or 0
end

------------------------------------------------------------------------------
-- 代理方法到子模块
------------------------------------------------------------------------------

--- 创建组件
---@param component_type string 组件类型
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanGUI:create_component(component_type, options)
    return self._widgets:create(component_type, options)
end

--- 显示对话框
---@param dialog_type string 对话框类型
---@param options table|nil 选项
---@return any
function XiYuanGUI:show_dialog(dialog_type, options)
    return self._dialogs:show(dialog_type, options)
end

--- 应用布局
---@param layout_type string 布局类型
---@param options table|nil 选项
---@return boolean
function XiYuanGUI:apply_layout(layout_type, options)
    return self._layouts:apply(layout_type, options)
end

--- 绑定事件
---@param event_type string 事件类型
---@param callback function 回调
function XiYuanGUI:bind_event(event_type, callback)
    return self._events:bind(event_type, callback)
end

------------------------------------------------------------------------------
-- 平台信息
------------------------------------------------------------------------------

--- 获取平台
---@return string
function XiYuanGUI:get_platform()
    return self._platform
end

--- 是否为终端模式
---@return boolean
function XiYuanGUI:is_terminal()
    return self._platform == XiYuanGUI.PLATFORM.TERMINAL
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanGUI
