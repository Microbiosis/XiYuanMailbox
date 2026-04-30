--[[
XiYuanCLI.lua - XiYuan Mailbox 命令行工具

汐源邮箱 - 潮汐之源，连接无限

@module xiyan.ui.cli
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanCLI 命令行工具类
-- @type XiYuanCLI
local XiYuanCLI = {}
XiYuanCLI.__index = XiYuanCLI

------------------------------------------------------------------------------
-- XiYuanCLI 方法
------------------------------------------------------------------------------

--- 创建 CLI 实例
-- @function new
-- @treturn XiYuanCLI CLI 实例
function XiYuanCLI.new()
    local self = setmetatable({}, XiYuanCLI)
    self._commands = {}
    return self
end

--- 注册命令
-- @function register
-- @tparam string name 命令名
-- @tparam function handler 命令处理函数
function XiYuanCLI:register(name, handler)
    self._commands[name] = handler
end

--- 执行命令
-- @function execute
-- @tparam table args 命令行参数
-- @treturn boolean 成功返回 true
function XiYuanCLI:execute(args)
    local cmd = args[1] or "help"
    local handler = self._commands[cmd]

    if handler then
        return handler(args)
    else
        print("未知命令: " .. cmd)
        return false
    end
end

--- 显示帮助
-- @function help
function XiYuanCLI:help()
    print("XiYuan Mailbox CLI")
    print("")
    print("可用命令:")
    for name in pairs(self._commands) do
        print("  " .. name)
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanCLI
