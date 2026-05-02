--[[
XiYuanGUIApp.lua - XiYuan Mailbox 原生 GUI 应用

汐源邮箱 - 潮汐之源，连接无限

@module xiyan.ui.gui
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanGUIApp GUI 应用类
-- @type XiYuanGUIApp
local XiYuanGUIApp = {}
XiYuanGUIApp.__index = XiYuanGUIApp

------------------------------------------------------------------------------
-- 依赖
------------------------------------------------------------------------------

local setmetatable = setmetatable
local type = type

------------------------------------------------------------------------------
-- XiYuanGUIApp 方法
------------------------------------------------------------------------------

--- 创建 GUI 应用实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanGUIApp 应用实例 @en Create new instance
function XiYuanGUIApp.new(options)
    local self = setmetatable({}, XiYuanGUIApp)
    self._options = options or {}
    self._running = false
    self._window = nil
    return self
end

--- 初始化 GUI 应用 @en Initialize
-- @function init @en Initialize
-- @treturn boolean 成功返回 true @en Initialize
function XiYuanGUIApp:init()
    -- TODO: 初始化 GUI 框架 (GTK/Qt/Cocoa)
    return true
end

--- 运行 GUI 应用 @en Run
-- @function run @en Run
-- @treturn boolean 成功返回 true @en Run
function XiYuanGUIApp:run()
    self._running = true
    -- TODO: 启动主循环
    return true
end

--- 停止 GUI 应用 @en Stop
-- @function stop @en Stop
function XiYuanGUIApp:stop()
    self._running = false
end

--- 显示主窗口
-- @function show_main_window
function XiYuanGUIApp:show_main_window()
    -- TODO: 显示主窗口
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanGUIApp
