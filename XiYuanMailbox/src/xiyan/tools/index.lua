--[[
XiYuan Tools - 工具模块索引

汐源邮箱 - 潮汐之源，连接无限

提供邮箱分析和清理相关的工具模块。
]]

local XiYuanAnalyzer = require("xiyan.tools.XiYuanAnalyzer")
local XiYuanQuota = require("xiyan.tools.XiYuanQuota")
local XiYuanCleanupWizard = require("xiyan.tools.XiYuanCleanupWizard")

return {
    Analyzer = XiYuanAnalyzer,
    Quota = XiYuanQuota,
    CleanupWizard = XiYuanCleanupWizard,
}
