--[[
index.lua - XiYuan Mailbox 插件层

汐源邮箱 - 潮汐之源，连接无限

插件层索引模块，统一导出所有插件相关模块。
]]

local XiYuanPluginManager = require("xiyan.plugin.XiYuanPluginManager")
local XiYuanPlugin = require("xiyan.plugin.XiYuanPlugin")
local XiYuanPluginSandbox = require("xiyan.plugin.XiYuanPluginSandbox")

return {
    -- 核心类
    PluginManager = XiYuanPluginManager,
    Plugin = XiYuanPlugin,
    PluginSandbox = XiYuanPluginSandbox,

    -- 工厂函数
    new_manager = function(options)
        return XiYuanPluginManager.new(options)
    end,

    new_plugin = function(manifest, context)
        return XiYuanPlugin.new(manifest, context)
    end,

    new_sandbox = function(options)
        return XiYuanPluginSandbox.new(options)
    end,
}
