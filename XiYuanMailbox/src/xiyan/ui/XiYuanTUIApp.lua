--[[
XiYuanTUIApp.lua - XiYuan Mailbox 终端 UI 应用

汐源邮箱 - 潮汐之源，连接无限

@module xiyan.ui.tui
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanTUIApp TUI 应用类
-- @type XiYuanTUIApp
local XiYuanTUIApp = {}
XiYuanTUIApp.__index = XiYuanTUIApp

------------------------------------------------------------------------------
-- XiYuanTUIApp 方法
------------------------------------------------------------------------------

--- 创建 TUI 应用实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanTUIApp 应用实例 @en Create new instance
function XiYuanTUIApp.new(options)
    local self = setmetatable({}, XiYuanTUIApp)
    self._options = options or {}
    self._running = false
    self._screen = nil
    return self
end

--- 初始化 TUI 应用 @en Initialize
-- @function init @en Initialize
-- @treturn boolean 成功返回 true @en Initialize
function XiYuanTUIApp:init()
    -- TODO: 初始化 CDK/TUI 框架
    return true
end

--- 运行 TUI 应用 @en Run
-- @function run @en Run
-- @treturn boolean 成功返回 true @en Run
function XiYuanTUIApp:run()
    self._running = true
    -- TODO: 启动 TUI 主循环
    return true
end

--- 停止 TUI 应用 @en Stop
-- @function stop @en Stop
function XiYuanTUIApp:stop()
    self._running = false
end

--- 渲染界面 @en Render
-- @function render
function XiYuanTUIApp:render()
    -- TODO: 渲染 TUI 界面
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTUIApp
