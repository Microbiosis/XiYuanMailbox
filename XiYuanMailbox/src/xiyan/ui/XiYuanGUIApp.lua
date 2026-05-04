--[[
XiYuanGUIApp.lua - XiYuan Mailbox 原生 GUI 应用

汐源邮箱 - 潮汐之源，连接无限

图形界面应用，尝试加载原生 GUI 库（lgi/GTK、Qt/lqt），
不可用时回退到 TUI 模式。
]]

local setmetatable = setmetatable
local type = type

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanGUIApp GUI 应用类
-- @type XiYuanGUIApp
local XiYuanGUIApp = {}
XiYuanGUIApp.__index = XiYuanGUIApp

------------------------------------------------------------------------------
-- GUI 后端检测
------------------------------------------------------------------------------

--- 检测可用的 GUI 后端
-- @treturn string|nil 后端名称 (gtk/qt/cocoa/tui)
local function detect_gui_backend()
    -- 检查 lgi (GTK 绑定)
    local ok, _ = pcall(require, "lgi")
    if ok then
        return "gtk"
    end
    -- 检查 lqt (Qt 绑定)
    ok, _ = pcall(require, "qt")
    if ok then
        return "qt"
    end
    ok, _ = pcall(require, "lua-qt")
    if ok then
        return "qt"
    end
    -- macOS Cocoa (通过 luarocks 的 cocoa 模块)
    ok, _ = pcall(require, "cocoa")
    if ok then
        return "cocoa"
    end
    -- 回退到 TUI
    return "tui"
end

------------------------------------------------------------------------------
-- XiYuanGUIApp 方法
------------------------------------------------------------------------------

--- 创建 GUI 应用实例
-- @tparam table options 配置选项
-- @treturn XiYuanGUIApp 应用实例
function XiYuanGUIApp.new(options)
    local self = setmetatable({}, XiYuanGUIApp)
    self._options = options or {}
    self._app = nil
    self._running = false
    self._backend = nil
    self._window = nil
    return self
end

--- 初始化 GUI 应用
-- @tparam table options 初始化选项（含 app 引用）
-- @treturn boolean 成功返回 true
function XiYuanGUIApp:init(options)
    options = options or {}
    self._app = options.app

    self._backend = detect_gui_backend()

    if self._backend == "gtk" then
        return self:_init_gtk()
    elseif self._backend == "qt" then
        return self:_init_qt()
    elseif self._backend == "cocoa" then
        return self:_init_cocoa()
    else
        -- TUI 回退
        return self:_init_tui_fallback()
    end
end

--- GTK 初始化
function XiYuanGUIApp:_init_gtk()
    local ok, lgi = pcall(require, "lgi")
    if not ok then return false, "GTK 不可用" end
    self._gtk = lgi.require("Gtk", "3.0")
    self._gtk.init()
    return true
end

--- Qt 初始化
function XiYuanGUIApp:_init_qt()
    local ok, qt = pcall(require, "qt")
    if not ok then
        ok, qt = pcall(require, "lua-qt")
    end
    if not ok then return false, "Qt 不可用" end
    self._qt = qt
    return true
end

--- Cocoa 初始化
function XiYuanGUIApp:_init_cocoa()
    local ok, cocoa = pcall(require, "cocoa")
    if not ok then return false, "Cocoa 不可用" end
    self._cocoa = cocoa
    return true
end

--- TUI 回退初始化
function XiYuanGUIApp:_init_tui_fallback()
    local ok, TUIApp = pcall(require, "xiyan.ui.XiYuanTUIApp")
    if ok then
        self._tui_fallback = TUIApp.new()
        return self._tui_fallback:init({ app = self._app })
    end
    return false, "所有 GUI 后端和 TUI 回退均不可用"
end

--- 运行 GUI 主循环
-- @treturn boolean 成功返回 true
function XiYuanGUIApp:run()
    self._running = true

    if self._backend == "gtk" then
        self:_show_main_window_gtk()
        self._gtk.main()
    elseif self._backend == "qt" then
        self:_show_main_window_qt()
        self._qt.exec()
    elseif self._backend == "cocoa" then
        self:_show_main_window_cocoa()
        self._cocoa.run()
    elseif self._tui_fallback then
        return self._tui_fallback:run()
    end

    return true
end

--- 停止 GUI 应用
function XiYuanGUIApp:stop()
    self._running = false
    if self._backend == "gtk" then
        self._gtk.main_quit()
    elseif self._backend == "qt" then
        self._qt.quit()
    elseif self._tui_fallback then
        self._tui_fallback:stop()
    end
end

--- 显示主窗口（GTK）
function XiYuanGUIApp:_show_main_window_gtk()
    local window = self._gtk.Window({
        title = "XiYuan Mailbox",
        default_width = 1024,
        default_height = 768,
    })
    window:on("destroy", function() self:stop() end)

    -- 主布局
    local paned = self._gtk.Paned({ orientation = self._gtk.Orientation.HORIZONTAL })
    window:add(paned)

    -- 侧边栏
    local sidebar = self._gtk.Box({ orientation = self._gtk.Orientation.VERTICAL, width_request = 200 })
    paned:pack1(sidebar, false, false)

    -- 邮件列表
    local list = self._gtk.ListBox()
    paned:pack2(list, true, true)

    window:show_all()
    self._window = window
end

--- 显示主窗口（Qt）
function XiYuanGUIApp:_show_main_window_qt()
    -- Qt 实现占位，实际使用时需 Qt Lua 绑定
end

--- 显示主窗口（Cocoa）
function XiYuanGUIApp:_show_main_window_cocoa()
    -- Cocoa 实现占位，实际使用时需 macOS Cocoa 绑定
end

--- 显示主窗口（公开接口）
function XiYuanGUIApp:show_main_window()
    if self._backend == "gtk" then
        self:_show_main_window_gtk()
    elseif self._backend == "qt" then
        self:_show_main_window_qt()
    elseif self._backend == "cocoa" then
        self:_show_main_window_cocoa()
    elseif self._tui_fallback then
        self._tui_fallback:render()
    end
end

--- 获取当前 GUI 后端
-- @treturn string 后端名称
function XiYuanGUIApp:get_backend()
    return self._backend or "unknown"
end

--- 检查是否为 TUI 回退模式
-- @treturn boolean 是否回退
function XiYuanGUIApp:is_tui_fallback()
    return self._backend == "tui"
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanGUIApp
