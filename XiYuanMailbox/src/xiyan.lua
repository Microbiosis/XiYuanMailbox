--[[
init.lua - XiYuan Mailbox 主入口

汐源邮箱 - 潮汐之源，连接无限

这是项目的主入口文件，提供统一的模块加载接口。
]]

package.path = package.path .. ";" .. (arg and arg[0]:match("^(.*/)") or "./") .. "../src/?.lua;" .. (arg and arg[0]:match("^(.*/)") or "./") .. "../src/?/init.lua"

local M = {}

--- XiYuanMailbox 主版本
M.VERSION = "3.1.0"

--- XiYuanMailbox 代号
M.CODE_NAME = "Moonlight"

--- XiYuanMailbox 版本字符串
M.VERSION_STRING = string.format("XiYuan Mailbox v%s (%s)", M.VERSION, M.CODE_NAME)

--- 应用程序名称
M.APP_NAME = "XiYuan Mailbox"

--- 应用程序描述
M.APP_DESC = "汐源邮箱 - 潮汐之源，连接无限"

--- 模块导出
-- @section exports

--- 加载核心模块
-- @string name 模块名 (如 "Config", "Log", "Paths")
-- @treturn table|nil 模块实例
-- @treturn[2] nil, string 错误信息
function M.load_core(name)
    local ok, result = pcall(require, "xiyan.core." .. name)
    if ok then
        return result
    end
    return nil, result
end

--- 加载协议模块
-- @string name 模块名
-- @treturn table|nil 模块实例
-- @treturn[2] nil, string 错误信息
function M.load_protocol(name)
    local ok, result = pcall(require, "xiyan.protocol." .. name)
    if ok then
        return result
    end
    return nil, result
end

--- 加载存储模块
-- @string name 模块名
-- @treturn table|nil 模块实例
-- @treturn[2] nil, string 错误信息
function M.load_storage(name)
    local ok, result = pcall(require, "xiyan.storage." .. name)
    if ok then
        return result
    end
    return nil, result
end

--- 加载加密模块
-- @string name 模块名
-- @treturn table|nil 模块实例
-- @treturn[2] nil, string 错误信息
function M.load_crypto(name)
    local ok, result = pcall(require, "xiyan.crypto." .. name)
    if ok then
        return result
    end
    return nil, result
end

--- 加载服务模块
-- @string name 模块名
-- @treturn table|nil 模块实例
-- @treturn[2] nil, string 错误信息
function M.load_service(name)
    local ok, result = pcall(require, "xiyan.service." .. name)
    if ok then
        return result
    end
    return nil, result
end

--- 加载 UI 模块
-- @string name 模块名
-- @treturn table|nil 模块实例
-- @treturn[2] nil, string 错误信息
function M.load_ui(name)
    local ok, result = pcall(require, "xiyan.ui." .. name)
    if ok then
        return result
    end
    return nil, result
end

--- 加载测试模块
-- @string name 模块名
-- @treturn table|nil 模块实例
-- @treturn[2] nil, string 错误信息
function M.load_test(name)
    local ok, result = pcall(require, "xiyan.test." .. name)
    if ok then
        return result
    end
    return nil, result
end

--- 创建 XiYuanApp 实例
-- @tparam[opt] table options 配置选项
-- @treturn XiYuanApp 应用实例
function M.new(options)
    local XiYuanApp = require("xiyan.init")
    return XiYuanApp.new(options)
end

return M
