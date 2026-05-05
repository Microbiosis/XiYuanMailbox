--[[
optimize/index.lua - XiYuan Mailbox 性能优化索引

汐源邮箱 - 潮汐之源，连接无限

性能优化模块统一导出。
]]

local XiYuanBatchOptimizer = require("xiyan.optimize.XiYuanBatchOptimizer")
local XiYuanCacheOptimizer = require("xiyan.optimize.XiYuanCacheOptimizer")
local XiYuanConnectionPool = require("xiyan.optimize.XiYuanConnectionPool")

return {
    BatchOptimizer = XiYuanBatchOptimizer,
    CacheOptimizer = XiYuanCacheOptimizer,
    ConnectionPool = XiYuanConnectionPool,
}
