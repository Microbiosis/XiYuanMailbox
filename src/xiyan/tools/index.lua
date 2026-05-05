--[[
XiYuan Tools - 工具模块索引

汐源邮箱 - 潮汐之源，连接无限

提供邮箱分析、清理、配额和加密工具。
]]

local XiYuanAnalyzer = require("xiyan.tools.XiYuanAnalyzer")
local XiYuanQuota = require("xiyan.tools.XiYuanQuota")
local XiYuanCleanupWizard = require("xiyan.tools.XiYuanCleanupWizard")
local XiYuanCryptoUtils = require("xiyan.tools.XiYuanCryptoUtils")

return {
    Analyzer = XiYuanAnalyzer,
    Quota = XiYuanQuota,
    CleanupWizard = XiYuanCleanupWizard,
    CryptoUtils = XiYuanCryptoUtils,
}
