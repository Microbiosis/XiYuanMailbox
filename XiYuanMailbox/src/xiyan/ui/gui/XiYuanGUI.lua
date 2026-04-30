--[[
XiYuanGUI - XiYuan Mailbox 原生桌面 GUI

汐源邮箱 - 潮汐之源，连接无限

提供跨平台原生桌面界面实现。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanGUI = {}
XiYuanGUI.__index = XiYuanGUI

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 平台类型
local PLATFORM = {
    GTK = "gtk",
    QT = "qt",
    COCOA = "cocoa",
    WIN32 = "win32",
}

--- 窗口状态
local WINDOW_STATE = {
    NORMAL = "normal",
    MINIMIZED = "minimized",
    MAXIMIZED = "maximized",
    FULLSCREEN = "fullscreen",
}

--- 主题模式
local THEME_MODE = {
    LIGHT = "light",
    DARK = "dark",
    SYSTEM = "system",
}

--- 视图类型
local VIEW_TYPE = {
    INBOX = "inbox",
    SENT = "sent",
    DRAFT = "draft",
    TRASH = "trash",
    SPAM = "spam",
    ARCHIVE = "archive",
    FOLDER = "folder",
    TAG = "tag",
    SEARCH = "search",
    CONTACT = "contact",
    SETTINGS = "settings",
    COMPOSE = "compose",
}

--- 默认配置
local DEFAULTS = {
    platform = nil,  -- 自动检测
    theme_mode = THEME_MODE.SYSTEM,
    default_theme = "moonlight",
    window_width = 1200,
    window_height = 800,
    window_min_width = 800,
    window_min_height = 600,
    show_sidebar = true,
    sidebar_width = 240,
    compact_mode = false,
    animations_enabled = true,
    haptic_feedback = true,
}

------------------------------------------------------------------------------
-- XiYuanGUI 实现
------------------------------------------------------------------------------

--- 创建 GUI 应用
-- @function new
-- @tparam[opt] table options 配置选项
-- @treturn XiYuanGUI GUI 应用
function XiYuanGUI.new(options)
    local self = setmetatable({}, { __index = XiYuanGUI })

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 平台检测
    self._platform = self:_detect_platform()

    -- 窗口
    self._window = nil
    self._window_state = WINDOW_STATE.NORMAL

    -- 视图
    self._current_view = VIEW_TYPE.INBOX
    self._sidebar_visible = self._options.show_sidebar

    -- 组件
    self._components = {}
    self._data = {}

    -- 事件
    self._callbacks = {}

    -- 状态
    self._running = false
    self._focused = false

    -- 视图
    self._views = {}
    self._current_view = "inbox"

    return self
end

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------

--- 初始化 GUI
-- @function init
-- @tparam table app 主应用实例
-- @treturn boolean 是否成功
function XiYuanGUI:init(app)
    self._app = app

    -- 初始化平台特定 GUI
    if not self:_init_platform() then
        return false
    end

    -- 创建主窗口
    self:_create_main_window()

    -- 创建组件
    self:_create_components()

    -- 连接事件
    self:_connect_events()

    return true
end

--- 检测平台
-- @function _detect_platform
-- @local
-- @treturn string 平台名
function XiYuanGUI:_detect_platform()
    if self._options.platform then
        return self._options.platform
    end

    -- 检测操作系统
    local ok, jit = pcall(require, "jit")
    if ok and jit then
        local os = jit.os
        if os == "Windows" then
            return PLATFORM.WIN32
        elseif os == "OSX" then
            return PLATFORM.COCOA
        elseif os == "Linux" then
            -- 尝试检测桌面环境
            return self:_detect_linux_desktop() or PLATFORM.GTK
        end
    end

    return PLATFORM.GTK  -- 默认
end

--- 检测 Linux 桌面环境
function XiYuanGUI:_detect_linux_desktop()
    -- 检查环境变量
    local xdg = os.getenv("XDG_CURRENT_DESKTOP") or ""
    local session = os.getenv("DESKTOP_SESSION") or ""

    if xdg:find("KDE") or session:find("kde", 1, true) then
        return PLATFORM.QT
    end

    return PLATFORM.GTK  -- 默认 GNOME/GTK
end

--- 初始化平台
function XiYuanGUI:_init_platform()
    -- 平台特定初始化由各平台模块实现
    return true
end

--- 创建主窗口
function XiYuanGUI:_create_main_window()
    -- 占位实现
end

--- 创建组件
function XiYuanGUI:_create_components()
    -- 占位实现
end

--- 连接事件
function XiYuanGUI:_connect_events()
    -- 占位实现
end

------------------------------------------------------------------------------
-- 窗口操作
------------------------------------------------------------------------------

--- 显示窗口
-- @function show
function XiYuanGUI:show()
    if self._window then
        self:_platform_show_window()
    end
end

--- 隐藏窗口
-- @function hide
function XiYuanGUI:hide()
    if self._window then
        self:_platform_hide_window()
    end
end

--- 最小化
-- @function minimize
function XiYuanGUI:minimize()
    self:_platform_set_state(WINDOW_STATE.MINIMIZED)
end

--- 最大化
-- @function maximize
function XiYuanGUI:maximize()
    self:_platform_set_state(WINDOW_STATE.MAXIMIZED)
end

--- 全屏
-- @function fullscreen
function XiYuanGUI:fullscreen()
    self:_platform_set_state(WINDOW_STATE.FULLSCREEN)
end

--- 还原
-- @function restore
function XiYuanGUI:restore()
    self:_platform_set_state(WINDOW_STATE.NORMAL)
end

--- 关闭
-- @function close
function XiYuanGUI:close()
    self:_emit("close_requested")
    self._running = false
end

--- 设置标题
-- @function set_title
-- @tparam string title 标题
function XiYuanGUI:set_title(title)
    self:_platform_set_title(title or "XiYuan Mailbox")
end

--- 设置大小
-- @function set_size
-- @tparam number width 宽度
-- @tparam number height 高度
function XiYuanGUI:set_size(width, height)
    self:_platform_set_size(width, height)
end

--- 设置位置
-- @function set_position
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
function XiYuanGUI:set_position(x, y)
    self:_platform_set_position(x, y)
end

--- 居中
-- @function center
function XiYuanGUI:center()
    self:_platform_center_window()
end

--- 请求注意
-- @function request_attention
-- @tparam[opt] boolean critical 是否紧急
function XiYuanGUI:request_attention(critical)
    self:_platform_request_attention(critical)
end

------------------------------------------------------------------------------
-- 视图切换
------------------------------------------------------------------------------

--- 切换视图
-- @function switch_view
-- @tparam string view_type 视图类型
-- @tparam[opt] table params 参数
function XiYuanGUI:switch_view(view_type, params)
    if not VIEW_TYPE[view_type:upper()] then
        return false
    end

    local old_view = self._current_view
    self._current_view = view_type

    -- 切换内容区
    self:_switch_content_view(view_type, params)

    -- 更新侧边栏
    self:_update_sidebar_selection(view_type)

    -- 更新标题
    self:_update_window_title(view_type, params)

    -- 触发事件
    self:_emit("view_changed", view_type, old_view, params)

    return true
end

--- 切换内容视图
function XiYuanGUI:_switch_content_view(view_type, params)
    -- 占位实现
end

--- 更新侧边栏选择
function XiYuanGUI:_update_sidebar_selection(view_type)
    -- 占位实现
end

--- 更新窗口标题
function XiYuanGUI:_update_window_title(view_type, params)
    local titles = {
        [VIEW_TYPE.INBOX] = "收件箱",
        [VIEW_TYPE.SENT] = "已发送",
        [VIEW_TYPE.DRAFT] = "草稿箱",
        [VIEW_TYPE.TRASH] = "垃圾箱",
        [VIEW_TYPE.SPAM] = "垃圾邮件",
        [VIEW_TYPE.ARCHIVE] = "已归档",
        [VIEW_TYPE.COMPOSE] = "写邮件",
        [VIEW_TYPE.SETTINGS] = "设置",
        [VIEW_TYPE.CONTACT] = "联系人",
    }

    local title = titles[view_type] or view_type
    self:set_title(title .. " - XiYuan Mailbox")
end

------------------------------------------------------------------------------
-- 侧边栏
------------------------------------------------------------------------------

--- 切换侧边栏
-- @function toggle_sidebar
function XiYuanGUI:toggle_sidebar()
    self._sidebar_visible = not self._sidebar_visible
    self:_platform_set_sidebar_visible(self._sidebar_visible)
    self:_emit("sidebar_toggled", self._sidebar_visible)
end

--- 显示侧边栏
-- @function show_sidebar
function XiYuanGUI:show_sidebar()
    if not self._sidebar_visible then
        self:toggle_sidebar()
    end
end

--- 隐藏侧边栏
-- @function hide_sidebar
function XiYuanGUI:hide_sidebar()
    if self._sidebar_visible then
        self:toggle_sidebar()
    end
end

--- 设置侧边栏宽度
-- @function set_sidebar_width
-- @tparam number width 宽度
function XiYuanGUI:set_sidebar_width(width)
    self._options.sidebar_width = width
    self:_platform_set_sidebar_width(width)
end

------------------------------------------------------------------------------
-- 邮件列表
------------------------------------------------------------------------------

--- 显示邮件列表
-- @function show_mail_list
-- @tparam table emails 邮件列表
function XiYuanGUI:show_mail_list(emails)
    -- 占位实现
end

--- 显示邮件内容
-- @function show_mail
-- @tparam table mail 邮件数据
function XiYuanGUI:show_mail(mail)
    -- 占位实现
end

--- 显示邮件预览
-- @function show_mail_preview
-- @tparam table mail 邮件数据
function XiYuanGUI:show_mail_preview(mail)
    -- 占位实现
end

--- 关闭邮件预览
-- @function close_mail_preview
function XiYuanGUI:close_mail_preview()
    -- 占位实现
end

--- 选中邮件
-- @function select_mail
-- @tparam string uid 邮件 UID
function XiYuanGUI:select_mail(uid)
    self:_emit("mail_selected", uid)
end

------------------------------------------------------------------------------
-- 撰写邮件
------------------------------------------------------------------------------

--- 打开撰写窗口
-- @function open_composer
-- @tparam[opt] table options 选项
function XiYuanGUI:open_composer(options)
    options = options or {}
    self:switch_view(VIEW_TYPE.COMPOSE, options)
end

--- 关闭撰写窗口
-- @function close_composer
function XiYuanGUI:close_composer()
    self:switch_view(self._previous_view or VIEW_TYPE.INBOX)
end

------------------------------------------------------------------------------
-- 对话框
------------------------------------------------------------------------------

--- 显示消息框
-- @function message_box
-- @tparam string title 标题
-- @tparam string message 消息
-- @tparam[opt] string type 类型 (info/warning/error/question)
-- @tparam[opt] table buttons 按钮
-- @treturn string 按钮标识
function XiYuanGUI:message_box(title, message, msg_type, buttons)
    msg_type = msg_type or "info"
    buttons = buttons or { "确定" }

    return self:_platform_message_box(title, message, msg_type, buttons)
end

--- 显示确认框
-- @function confirm
-- @tparam string message 消息
-- @tparam[opt] string title 标题
-- @treturn boolean 是否确认
function XiYuanGUI:confirm(message, title)
    title = title or "确认"
    local result = self:message_box(title, message, "question", { "是", "否" })
    return result == "是"
end

--- 显示输入框
-- @function input
-- @tparam string title 标题
-- @tparam string message 提示
-- @tparam[opt] string default 默认值
-- @treturn string|nil 用户输入
function XiYuanGUI:input(title, message, default)
    return self:_platform_input_box(title, message, default)
end

--- 显示文件选择框
-- @function open_file
-- @tparam[opt] table options 选项
-- @treturn string|nil 文件路径
function XiYuanGUI:open_file(options)
    options = options or {}
    return self:_platform_file_dialog("open", options)
end

--- 显示保存文件框
-- @function save_file
-- @tparam[opt] table options 选项
-- @treturn string|nil 文件路径
function XiYuanGUI:save_file(options)
    options = options or {}
    return self:_platform_file_dialog("save", options)
end

--- 显示文件夹选择框
-- @function open_folder
-- @tparam[opt] string title 标题
-- @treturn string|nil 文件夹路径
function XiYuanGUI:open_folder(title)
    return self:_platform_folder_dialog(title or "选择文件夹")
end

------------------------------------------------------------------------------
-- 菜单
------------------------------------------------------------------------------

--- 创建菜单
-- @function create_menu
-- @tparam table items 菜单项
-- @treturn userdata 菜单对象
function XiYuanGUI:create_menu(items)
    return self:_platform_create_menu(items)
end

--- 创建上下文菜单
-- @function create_context_menu
-- @tparam table items 菜单项
-- @treturn userdata 菜单对象
function XiYuanGUI:create_context_menu(items)
    return self:_platform_create_context_menu(items)
end

--- 显示上下文菜单
-- @function popup_context_menu
-- @tparam userdata menu 菜单
-- @tparam[opt] number x X 坐标
-- @tparam[opt] number y Y 坐标
function XiYuanGUI:popup_context_menu(menu, x, y)
    self:_platform_popup_menu(menu, x, y)
end

------------------------------------------------------------------------------
-- 状态栏
------------------------------------------------------------------------------

--- 设置状态
-- @function set_status
-- @tparam string text 状态文本
-- @tparam[opt] number timeout 超时(秒)
function XiYuanGUI:set_status(text, timeout)
    -- 占位实现
end

--- 显示进度
-- @function show_progress
-- @tparam number fraction 进度 (0-1)
-- @tparam[opt] string text 状态文本
function XiYuanGUI:show_progress(fraction, text)
    -- 占位实现
end

--- 隐藏进度
-- @function hide_progress
function XiYuanGUI:hide_progress()
    -- 占位实现
end

------------------------------------------------------------------------------
-- 托盘
------------------------------------------------------------------------------

--- 创建托盘图标
-- @function create_tray
-- @tparam[opt] table options 选项
function XiYuanGUI:create_tray(options)
    options = options or {}
    self._tray = self:_platform_create_tray(options)
    return self._tray ~= nil
end

--- 更新托盘图标
-- @function update_tray_icon
-- @tparam string icon 图标
function XiYuanGUI:update_tray_icon(icon)
    if self._tray then
        self:_platform_update_tray_icon(self._tray, icon)
    end
end

--- 更新托盘提示
-- @function update_tray_tooltip
-- @tparam string tooltip 提示文本
function XiYuanGUI:update_tray_tooltip(tooltip)
    if self._tray then
        self:_platform_update_tray_tooltip(self._tray, tooltip)
    end
end

--- 销毁托盘
-- @function destroy_tray
function XiYuanGUI:destroy_tray()
    if self._tray then
        self:_platform_destroy_tray(self._tray)
        self._tray = nil
    end
end

------------------------------------------------------------------------------
-- 主题
------------------------------------------------------------------------------

--- 设置主题模式
-- @function set_theme_mode
-- @tparam string mode 模式 (light/dark/system)
function XiYuanGUI:set_theme_mode(mode)
    if THEME_MODE[mode:upper()] then
        self._options.theme_mode = mode
        self:_platform_set_theme_mode(mode)
        self:_emit("theme_mode_changed", mode)
    end
end

--- 切换主题
-- @function toggle_theme
function XiYuanGUI:toggle_theme()
    local current = self._options.theme_mode
    if current == THEME_MODE.LIGHT then
        self:set_theme_mode(THEME_MODE.DARK)
    else
        self:set_theme_mode(THEME_MODE.LIGHT)
    end
end

--- 应用主题
-- @function apply_theme
-- @tparam table theme 主题数据
function XiYuanGUI:apply_theme(theme)
    self:_platform_apply_theme(theme)
    self:_emit("theme_applied", theme)
end

------------------------------------------------------------------------------
-- 事件
------------------------------------------------------------------------------

--- 注册事件
-- @function on
-- @tparam string event 事件名
-- @tparam function callback 回调
function XiYuanGUI:on(event, callback)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], callback)
end

--- 移除事件
-- @function off
-- @tparam string event 事件名
-- @tparam[opt] function callback 回调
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
-- @function _emit
-- @local
function XiYuanGUI:_emit(event, ...)
    local callbacks = self._callbacks[event]
    if callbacks then
        for _, callback in ipairs(callbacks) do
            pcall(callback, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 平台特定实现 (占位)
------------------------------------------------------------------------------

function XiYuanGUI:_platform_show_window() end
function XiYuanGUI:_platform_hide_window() end
function XiYuanGUI:_platform_set_state(state) end
function XiYuanGUI:_platform_set_title(title) end
function XiYuanGUI:_platform_set_size(w, h) end
function XiYuanGUI:_platform_set_position(x, y) end
function XiYuanGUI:_platform_center_window() end
function XiYuanGUI:_platform_request_attention(critical) end
function XiYuanGUI:_platform_set_sidebar_visible(visible) end
function XiYuanGUI:_platform_set_sidebar_width(width) end
function XiYuanGUI:_platform_message_box(title, msg, msg_type, buttons) return buttons[1] end
function XiYuanGUI:_platform_input_box(title, msg, default) return default end
function XiYuanGUI:_platform_file_dialog(mode, options) return nil end
function XiYuanGUI:_platform_folder_dialog(title) return nil end
function XiYuanGUI:_platform_create_menu(items) return {} end
function XiYuanGUI:_platform_create_context_menu(items) return {} end
function XiYuanGUI:_platform_popup_menu(menu, x, y) end
function XiYuanGUI:_platform_set_theme_mode(mode) end
function XiYuanGUI:_platform_apply_theme(theme) end
function XiYuanGUI:_platform_create_tray(options) return nil end
function XiYuanGUI:_platform_update_tray_icon(tray, icon) end
function XiYuanGUI:_platform_update_tray_tooltip(tray, tooltip) end
function XiYuanGUI:_platform_destroy_tray(tray) end

------------------------------------------------------------------------------
-- 运行循环
------------------------------------------------------------------------------

--- 运行
-- @function run
function XiYuanGUI:run()
    self._running = true
    self:_emit("started")
    self:show()

    -- 主循环 (平台实现)
    self:_main_loop()

    self._running = false
    self:_emit("stopped")
end

--- 主循环
function XiYuanGUI:_main_loop()
    -- 平台特定实现
    while self._running do
        -- 处理事件
        local event = self:_poll_event()
        if event then
            self:_handle_event(event)
        end
    end
end

--- 轮询事件
function XiYuanGUI:_poll_event()
    -- 占位实现
    return nil
end

--- 处理事件
function XiYuanGUI:_handle_event(event)
    -- 占位实现
end

--- 停止
-- @function stop
function XiYuanGUI:stop()
    self._running = false
end

--- 设置数据
-- @tparam table data 数据
function XiYuanGUI:set_data(data)
    self._data = data or {}
end

--- 获取数据
-- @treturn table 数据
function XiYuanGUI:get_data()
    return self._data
end

--- 显示
-- @function show
function XiYuanGUI:show()
    self._focused = true
end

--- 隐藏
-- @function hide
function XiYuanGUI:hide()
    self._focused = false
end

--- 是否显示
-- @treturn boolean 是否显示
function XiYuanGUI:is_visible()
    return self._focused
end

--- 添加组件
-- @tparam string name 组件名称
-- @tparam table component 组件
function XiYuanGUI:add_component(name, component)
    self._components[name] = component
end

--- 获取组件
-- @tparam string name 组件名称
-- @treturn table|nil 组件
function XiYuanGUI:get_component(name)
    return self._components[name]
end

--- 获取所有组件
-- @treturn table 组件列表
function XiYuanGUI:get_components()
    return self._components
end

--- 添加视图
-- @tparam string name 视图名称
-- @tparam table view 视图
function XiYuanGUI:add_view(name, view)
    self._views[name] = view
end

--- 获取视图
-- @tparam string name 视图名称
-- @treturn table|nil 视图
function XiYuanGUI:get_view(name)
    return self._views[name]
end

--- 获取当前视图
-- @treturn table|nil 当前视图
function XiYuanGUI:get_current_view()
    return self._views[self._current_view]
end

--- 设置当前视图
-- @tparam string name 视图名称
function XiYuanGUI:set_current_view(name)
    self._current_view = name
end

--- 获取所有视图
-- @treturn table 视图列表
function XiYuanGUI:get_views()
    return self._views
end

--- 刷新
-- @function refresh
function XiYuanGUI:refresh()
    -- 占位实现
end

--- 获取窗口状态
-- @treturn string 窗口状态
function XiYuanGUI:get_window_state()
    return self._window_state or WINDOW_STATE.NORMAL
end

--- 获取主题模式
-- @treturn string 主题模式
function XiYuanGUI:get_theme_mode()
    return self._theme_mode or THEME_MODE.LIGHT
end

--- 创建容器
-- @tparam string container_type 容器类型
-- @tparam table options 选项
-- @treturn table 容器
function XiYuanGUI:create_container(container_type, options)
    -- Store in components
    self._components = self._components or {}
    local id = tostring(#self._components + 1)
    self._components[id] = {
        type = container_type,
        options = options or {},
        children = {},
    }
    return true
end

--- 创建卡片
-- @tparam[opt] string text 文本
-- @tparam[opt] table options 选项
-- @treturn boolean, string|number 成功状态和组件ID
function XiYuanGUI:create_card(text, options)
    local id = tostring(#(self._components or {}) + 1)
    self._components = self._components or {}
    self._components[id] = {
        type = "card",
        text = text or "",
        options = options or {}
    }
    return true, id
end

--- 创建标签页
-- @tparam[opt] table tabs 标签页配置
-- @tparam[opt] table options 选项
-- @treturn boolean, string|number 成功状态和组件ID
function XiYuanGUI:create_tabs(tabs, options)
    local id = tostring(#(self._components or {}) + 1)
    self._components = self._components or {}
    self._components[id] = {
        type = "tabs",
        tabs = tabs or {},
        options = options or {}
    }
    return true, id
end

--- 设置数据
-- @tparam string key 键
-- @tparam any value 值
function XiYuanGUI:set(key, value)
    self._data[key] = value
end

--- 获取数据
-- @tparam string key 键
-- @treturn any 值
function XiYuanGUI:get(key)
    return self._data[key]
end

--- 获取所有数据
-- @treturn table 数据
function XiYuanGUI:get_all()
    return self._data
end

--- 设置属性
-- @tparam string|number id 组件ID
-- @tparam string property 属性名
-- @tparam any value 值
-- @treturn boolean 成功返回 true
function XiYuanGUI:set_property(id, property, value)
    self._properties = self._properties or {}
    self._properties[tostring(id)] = self._properties[tostring(id)] or {}
    self._properties[tostring(id)][property] = value
    return true
end

--- 获取属性
-- @tparam string|number id 组件ID
-- @tparam string property 属性名
-- @treturn any 值
function XiYuanGUI:get_property(id, property)
    self._properties = self._properties or {}
    if self._properties[tostring(id)] then
        return self._properties[tostring(id)][property]
    end
    -- 如果没有找到，返回组件的属性
    if self._components and self._components[tostring(id)] then
        return self._components[tostring(id)][property]
    end
    return nil
end

--- 设置组件属性
-- @tparam string component 组件名
-- @tparam string property 属性名
-- @tparam any value 值
function XiYuanGUI:set_component_property(component, property, value)
    -- 占位实现
end

--- 获取组件属性
-- @tparam string component 组件名
-- @tparam string property 属性名
-- @treturn any 值
function XiYuanGUI:get_component_property(component, property)
    return nil
end

--- 设置位置
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
function XiYuanGUI:set_position(x, y)
    self._x = x
    self._y = y
end

--- 获取位置
-- @treturn number, number X, Y 坐标
function XiYuanGUI:get_position()
    return self._x or 0, self._y or 0
end

--- 设置大小
-- @tparam number width 宽度
-- @tparam number height 高度
function XiYuanGUI:set_size(width, height)
    self._width = width
    self._height = height
end

--- 获取大小
-- @treturn number, number 宽度, 高度
function XiYuanGUI:get_size()
    return self._width or 80, self._height or 24
end

--- 设置主题
-- @tparam string theme 主题名称
function XiYuanGUI:set_theme(theme)
    self._theme = theme
end

--- 获取主题
-- @treturn string 主题名称
function XiYuanGUI:get_theme()
    return self._theme or "default"
end

--- 设置根路径
-- @tparam string path 根路径
function XiYuanGUI:set_root(path)
    self._root = path
end

--- 获取根路径
-- @treturn string 根路径
function XiYuanGUI:get_root()
    return self._root or "."
end

--- 更新
-- @tparam number delta_time 时间增量
function XiYuanGUI:update(delta_time)
    -- 占位实现
end

--- 挂载
-- @function mount
function XiYuanGUI:mount()
    self._mounted = true
end

--- 卸载
-- @function unmount
function XiYuanGUI:unmount()
    self._mounted = false
end

--- 是否挂载
-- @treturn boolean 是否挂载
function XiYuanGUI:is_mounted()
    return self._mounted or false
end

--- 显示组件
-- @tparam string name 组件名称
function XiYuanGUI:show_component(name)
    -- 占位实现
end

--- 隐藏组件
-- @tparam string name 组件名称
function XiYuanGUI:hide_component(name)
    -- 占位实现
end

--- 聚焦组件
-- @tparam string name 组件名称
function XiYuanGUI:focus_component(name)
    -- 占位实现
end

--- 取消聚焦组件
-- @tparam string name 组件名称
function XiYuanGUI:unfocus_component(name)
    -- 占位实现
end

--- 显示进度
-- @tparam number progress 进度
-- @tparam string message 消息
-- @treturn boolean 成功返回 true
function XiYuanGUI:show_progress(progress, message)
    self._progress = progress
    self._progress_message = message
    return true
end

--- 隐藏进度
-- @function hide_progress
function XiYuanGUI:hide_progress()
    self._progress = nil
    self._progress_message = nil
end

--- 显示旋转器
-- @tparam string message 消息
function XiYuanGUI:show_spinner(message)
    self._spinner = true
    self._spinner_message = message
end

--- 隐藏旋转器
-- @function hide_spinner
function XiYuanGUI:hide_spinner()
    self._spinner = false
    self._spinner_message = nil
end

--- 显示消息
-- @tparam string message 消息
-- @tparam string type 类型
function XiYuanGUI:show_message(message, message_type)
    message_type = message_type or "info"
    -- 占位实现
end

--- 获取版本
-- @treturn string 版本
function XiYuanGUI:get_version()
    return XiYuanGUI._VERSION or "1.0.0"
end

--- 获取关于信息
-- @treturn string 关于信息
function XiYuanGUI:get_about()
    return "XiYuan GUI Version " .. self:get_version()
end

--- 创建文本
-- @tparam string text 文本内容
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanGUI:create_text(text, options)
    options = options or {}
    local id = "text_" .. (self._component_id or 0)
    self._component_id = (self._component_id or 0) + 1
    self._components[id] = {
        type = "text",
        text = text,
        options = options,
    }
    -- 追踪组件顺序
    self._component_list = self._component_list or {}
    table.insert(self._component_list, self._components[id])
    return true, id
end

--- 创建输入
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanGUI:create_input(options)
    options = options or {}
    local id = "input_" .. (self._component_id or 0)
    self._component_id = (self._component_id or 0) + 1
    self._components[id] = {
        type = "input",
        options = options,
    }
    return true, id
end

--- 创建按钮
-- @tparam string text 按钮文本
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanGUI:create_button(text, options)
    options = options or {}
    local id = "button_" .. (self._component_id or 0)
    self._component_id = (self._component_id or 0) + 1
    self._components[id] = {
        type = "button",
        text = text,
        options = options,
    }
    return true, id
end

--- 创建列表
-- @tparam table items 项目列表
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanGUI:create_list(items, options)
    options = options or {}
    local id = "list_" .. (self._component_id or 0)
    self._component_id = (self._component_id or 0) + 1
    self._components[id] = {
        type = "list",
        items = items or {},
        options = options,
    }
    return true, id
end

--- 获取组件
-- @tparam string id 组件ID
-- @treturn table|nil 组件
function XiYuanGUI:get(id)
    return self._components[id]
end

--- 设置组件
-- @tparam string id 组件ID
-- @tparam table component 组件
function XiYuanGUI:set(id, component)
    self._components[id] = component
end

--- 获取组件数量
-- @treturn number 组件数量
function XiYuanGUI:count()
    return #self._components
end

--- 显示版本
-- @function show_version
function XiYuanGUI:show_version()
    return true
end

--- 设置颜色方案
-- @tparam string scheme 颜色方案
-- @function set_color_scheme
function XiYuanGUI:set_color_scheme(scheme)
    return true
end

--- 启用颜色
-- @function enable_colors
function XiYuanGUI:enable_colors()
    return true
end

--- 获取错误
-- @treturn string|nil 错误信息
function XiYuanGUI:get_error()
    return nil
end

--- 清除错误
-- @function clear_error
function XiYuanGUI:clear_error()
    return true
end

--- 获取配置
-- @treturn table 配置
function XiYuanGUI:get_config()
    return self._config or {}
end

--- 设置配置
-- @tparam table config 配置
-- @function set_config
function XiYuanGUI:set_config(config)
    self._config = config
    return true
end

--- 创建模态框
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanGUI:create_modal(options)
    options = options or {}
    local id = "modal_" .. (self._component_id or 0)
    self._component_id = (self._component_id or 0) + 1
    self._components[id] = {
        type = "modal",
        options = options,
    }
    return true, id
end

--- 创建面板
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanGUI:create_panel(options)
    options = options or {}
    local id = "panel_" .. (self._component_id or 0)
    self._component_id = (self._component_id or 0) + 1
    self._components[id] = {
        type = "panel",
        options = options,
    }
    return true, id
end

--- 创建标签
-- @tparam string text 文本
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanGUI:create_label(text, options)
    options = options or {}
    local id = "label_" .. (self._component_id or 0)
    self._component_id = (self._component_id or 0) + 1
    self._components[id] = {
        type = "label",
        text = text,
        options = options,
    }
    return true, id
end

--- 更新
-- @tparam number delta_time 时间增量
function XiYuanGUI:update(delta_time)
    return true
end

--- 卸载
function XiYuanGUI:unmount()
    return true
end

--- 聚焦组件
-- @tparam string name 组件名称
function XiYuanGUI:focus_component(name)
    return true
end

--- 取消聚焦组件
-- @tparam string name 组件名称
function XiYuanGUI:unfocus_component(name)
    return true
end

--- 显示版本
function XiYuanGUI:show_version()
    return true
end

--- 显示旋转器
-- @tparam string message 消息
function XiYuanGUI:show_spinner(message)
    return true
end

--- 显示进度
-- @tparam number progress 进度
-- @tparam string message 消息
function XiYuanGUI:show_progress(progress, message)
    return true
end

--- 显示帮助
function XiYuanGUI:show_help()
    return true
end

--- 显示组件
-- @tparam string name 组件名称
function XiYuanGUI:show_component(name)
    return true
end

--- 设置主题
-- @tparam string theme 主题
function XiYuanGUI:set_theme(theme)
    return true
end

--- 设置大小
-- @tparam number width 宽度
-- @tparam number height 高度
function XiYuanGUI:set_size(width, height)
    return true
end

--- 设置详细模式
-- @tparam boolean verbose 详细模式
function XiYuanGUI:set_verbose_mode(verbose)
    return true
end

--- 设置静默模式
-- @tparam boolean silent 静默模式
function XiYuanGUI:set_silent_mode(silent)
    return true
end

--- 设置根路径
-- @tparam string root 根路径
function XiYuanGUI:set_root(root)
    return true
end

--- 设置位置
-- @tparam number x X坐标
-- @tparam number y Y坐标
function XiYuanGUI:set_position(x, y)
    return true
end

--- 是否运行中
-- @function is_running
-- @treturn boolean 是否运行中
function XiYuanGUI:is_running()
    return self._running
end

--- 添加样式
-- @tparam string|number id 组件ID
-- @tparam table styles 样式表
-- @treturn boolean 成功返回 true
function XiYuanGUI:add_style(id, styles)
    self._styles = self._styles or {}
    self._styles[tostring(id)] = self._styles[tostring(id)] or {}
    for k, v in pairs(styles) do
        self._styles[tostring(id)][k] = v
    end
    return true
end

--- 移除样式
-- @tparam string|number id 组件ID
-- @tparam string property 属性名
-- @treturn boolean 成功返回 true
function XiYuanGUI:remove_style(id, property)
    self._styles = self._styles or {}
    if self._styles[tostring(id)] then
        self._styles[tostring(id)][property] = nil
    end
    return true
end

--- 添加类名
-- @tparam string|number id 组件ID
-- @tparam string class_name 类名
-- @treturn boolean 成功返回 true
function XiYuanGUI:add_class(id, class_name)
    self._classes = self._classes or {}
    local comp_id = tostring(id)
    self._classes[comp_id] = self._classes[comp_id] or {}
    table.insert(self._classes[comp_id], class_name)
    -- 如果组件存在，直接在组件上存储类名
    if self._components and self._components[comp_id] then
        self._components[comp_id].classes = self._components[comp_id].classes or {}
        table.insert(self._components[comp_id].classes, class_name)
    else
        -- 否则在指定索引的组件上存储
        local index = tonumber(comp_id)
        if index and self._component_list then
            local comp = self._component_list[index]
            if comp then
                comp.classes = comp.classes or {}
                table.insert(comp.classes, class_name)
            end
        end
    end
    return true
end

--- 移除类名
-- @tparam string|number id 组件ID
-- @tparam string class_name 类名
-- @treturn boolean 成功返回 true
function XiYuanGUI:remove_class(id, class_name)
    self._classes = self._classes or {}
    local classes = self._classes[tostring(id)] or {}
    for i = #classes, 1, -1 do
        if classes[i] == class_name then
            table.remove(classes, i)
        end
    end
    return true
end

--- 渲染界面
-- @tparam[opt] string view 视图名称
-- @treturn string HTML 字符串
function XiYuanGUI:render(view)
    return self:render_html(view)
end

--- 渲染组件
-- @tparam string|number id 组件ID
-- @treturn string 组件的 HTML
function XiYuanGUI:render_component(id)
    return self:render_component_html(id)
end

--- 渲染为 HTML
-- @tparam[opt] string view 视图名称
-- @treturn string HTML 字符串
function XiYuanGUI:render_html(view)
    local html = {}
    for cid, component in pairs(self._components or {}) do
        local text = component.text or component.label or ""
        if type(text) == "table" then
            text = table.concat(text, "")
        end
        table.insert(html, tostring(text))
    end
    return table.concat(html, "\n")
end

--- 渲染组件为 HTML
-- @tparam string|number id 组件ID
-- @treturn string 组件的 HTML
function XiYuanGUI:render_component_html(id)
    local component = self._components and self._components[tostring(id)]
    if component then
        return component.text or component.label or ""
    end
    return ""
end

--- 调度更新
-- @tparam number delay 延迟（毫秒）
-- @tparam[opt] function callback 回调函数
-- @treturn boolean 成功返回 true
function XiYuanGUI:schedule_update(delay, callback)
    self._scheduled_updates = self._scheduled_updates or {}
    local id = #self._scheduled_updates + 1
    self._scheduled_updates[id] = {
        delay = delay,
        callback = callback
    }
    return true
end

--- 取消更新
-- @tparam number id 更新ID
-- @treturn boolean 成功返回 true
function XiYuanGUI:cancel_update(id)
    self._scheduled_updates = self._scheduled_updates or {}
    if id then
        self._scheduled_updates[id] = nil
    else
        -- 清除所有更新
        self._scheduled_updates = {}
    end
    return true
end

--- 设置数据
-- @tparam string|number id 组件ID
-- @tparam table data 数据
-- @treturn boolean 成功返回 true
function XiYuanGUI:set_data(id, data)
    self._component_data = self._component_data or {}
    self._component_data[tostring(id)] = data
    return true
end

--- 获取数据
-- @tparam string|number id 组件ID
-- @treturn table 数据
function XiYuanGUI:get_data(id)
    self._component_data = self._component_data or {}
    return self._component_data[tostring(id)]
end

--- 绑定事件
-- @tparam string|number id 组件ID
-- @tparam string event 事件名
-- @tparam function handler 处理函数
-- @treturn boolean 成功返回 true
function XiYuanGUI:on(id, event, handler)
    self._events = self._events or {}
    self._events[tostring(id)] = self._events[tostring(id)] or {}
    self._events[tostring(id)][event] = self._events[tostring(id)][event] or {}
    table.insert(self._events[tostring(id)][event], handler)
    return true
end

--- 触发事件
-- @tparam string|number id 组件ID
-- @tparam string event 事件名
-- @tparam ... 参数
function XiYuanGUI:emit(id, event, ...)
    self._events = self._events or {}
    local handlers = self._events[tostring(id)] and self._events[tostring(id)][event]
    if handlers then
        for _, handler in ipairs(handlers) do
            handler(...)
        end
    end
    return true
end

--- 解除事件绑定
-- @tparam string|number id 组件ID
-- @tparam[opt] string event 事件名
-- @tparam[opt] function handler 处理函数
-- @treturn boolean 成功返回 true
function XiYuanGUI:off(id, event, handler)
    self._events = self._events or {}
    if event then
        self._events[tostring(id)] = self._events[tostring(id)] or {}
        self._events[tostring(id)][event] = nil
    else
        self._events[tostring(id)] = nil
    end
    return true
end

--- 显示组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanGUI:show(id)
    self._hidden = self._hidden or {}
    self._hidden[tostring(id)] = nil
    return true
end

--- 隐藏组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanGUI:hide(id)
    self._hidden = self._hidden or {}
    self._hidden[tostring(id)] = true
    return true
end

--- 获取组件树
-- @treturn table 组件树
function XiYuanGUI:get_component_tree()
    local tree = {}
    for id, component in pairs(self._components or {}) do
        table.insert(tree, {
            id = id,
            type = component.type,
            children = {}
        })
    end
    return tree
end

--- 查询选择器
-- @tparam string selector CSS选择器
-- @treturn table|nil 匹配的第一个组件
function XiYuanGUI:query_selector(selector)
    self._classes = self._classes or {}
    -- 检查类选择器
    local class_name = selector:match("^%.(%w+)")
    if class_name then
        -- 直接在组件中查找
        for _, comp in pairs(self._components or {}) do
            if comp.classes then
                for _, cls in ipairs(comp.classes) do
                    if cls == class_name then
                        return comp
                    end
                end
            end
        end
        -- 在 _classes 中查找
        for id, classes in pairs(self._classes) do
            for _, cls in ipairs(classes) do
                if cls == class_name then
                    -- 尝试在组件中查找
                    if self._components and self._components[id] then
                        return self._components[id]
                    end
                end
            end
        end
    end
    -- 检查ID选择器
    local id = selector:match("#(%w+)")
    if id then
        return self._components and self._components[id]
    end
    -- 检查类型选择器
    local type = selector:match("^(%w+)")
    if type then
        for _, comp in pairs(self._components or {}) do
            if comp.type == type then
                return comp
            end
        end
    end
    return nil
end

--- 查询所有选择器
-- @tparam string selector CSS选择器
-- @treturn table 匹配的所有组件
function XiYuanGUI:query_selector_all(selector)
    local results = {}
    self._classes = self._classes or {}
    -- 检查类选择器
    local class_name = selector:match("^%.(%w+)")
    if class_name then
        local seen = {}
        -- 直接在组件中查找
        for _, comp in pairs(self._components or {}) do
            if comp.classes then
                for _, cls in ipairs(comp.classes) do
                    if cls == class_name and not seen[comp] then
                        table.insert(results, comp)
                        seen[comp] = true
                    end
                end
            end
        end
        -- 在 _classes 中查找
        for id, classes in pairs(self._classes) do
            for _, cls in ipairs(classes) do
                if cls == class_name then
                    local comp = self._components and self._components[id]
                    if comp and not seen[comp] then
                        table.insert(results, comp)
                        seen[comp] = true
                    end
                end
            end
        end
    end
    -- 检查ID选择器
    local id = selector:match("#(%w+)")
    if id then
        local comp = self._components and self._components[id]
        if comp then
            table.insert(results, comp)
        end
    end
    return results
end

--- 按类型查找
-- @tparam string type 组件类型
-- @treturn table 匹配的组件列表
function XiYuanGUI:find_by_type(type)
    local results = {}
    for _, comp in pairs(self._components or {}) do
        if comp.type == type then
            table.insert(results, comp)
        end
    end
    return results
end

--- 按文本查找
-- @tparam string text 文本
-- @treturn table 匹配的组件列表
function XiYuanGUI:find_by_text(text)
    local results = {}
    for _, comp in pairs(self._components or {}) do
        if comp.text and tostring(comp.text):match(text) then
            table.insert(results, comp)
        end
    end
    return results
end

--- 按属性查找
-- @tparam string attr 属性名
-- @tparam string value 属性值
-- @treturn table 匹配的组件列表
function XiYuanGUI:find_by_attribute(attr, value)
    local results = {}
    for _, comp in pairs(self._components or {}) do
        if comp[attr] == value then
            table.insert(results, comp)
        end
    end
    return results
end

--- 聚焦
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanGUI:focus(id)
    self._focused = tostring(id)
    return true
end

--- 失焦
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanGUI:blur(id)
    if self._focused == tostring(id) then
        self._focused = nil
    end
    return true
end

--- 重绘
-- @treturn boolean 成功返回 true
function XiYuanGUI:redraw()
    self._dirty = true
    return true
end

--- 安装组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanGUI:mount(id)
    self._mounted = self._mounted or {}
    self._mounted[tostring(id)] = true
    return true
end

--- 关闭 GUI
-- @treturn boolean 成功返回 true
function XiYuanGUI:close()
    self._running = false
    return true
end

--- 设置 GUI 属性
-- @tparam string property 属性名
-- @tparam any value 值
-- @treturn boolean 成功返回 true
function XiYuanGUI:set_gui_property(property, value)
    self._properties = self._properties or {}
    self._properties[property] = value
    return true
end

--- 获取 GUI 属性
-- @tparam string property 属性名
-- @treturn any 值
function XiYuanGUI:get_gui_property(property)
    self._properties = self._properties or {}
    return self._properties[property]
end

--- 创建表格
-- @tparam[opt] string text 文本
-- @tparam[opt] table options 选项
-- @treturn string|number, table 组件ID和组件对象
function XiYuanGUI:create_table(text, options)
    local id = self._next_id or 1
    self._next_id = id + 1
    self._components = self._components or {}
    self._components[tostring(id)] = {
        type = "table",
        text = text or "",
        options = options or {}
    }
    return true, tostring(id)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanGUI
