--[[
market/index.lua - XiYuan Mailbox 插件市场索引

汐源邮箱 - 潮汐之源，连接无限

插件市场模块统一导出。
]]

local XiYuanPluginMarket = require("xiyan.market.XiYuanPluginMarket")
local XiYuanPluginRegistry = require("xiyan.market.XiYuanPluginRegistry")
local XiYuanPluginStore = require("xiyan.market.XiYuanPluginStore")

return {
    Market = XiYuanPluginMarket,
    Registry = XiYuanPluginRegistry,
    Store = XiYuanPluginStore,
}
