--[[
qa/index.lua - XiYuan Mailbox 质量保证索引

汐源邮箱 - 潮汐之源，连接无限

测试框架和覆盖率模块统一导出。
]]

local XiYuanTestRunner = require("xiyan.qa.XiYuanTestRunner")
local XiYuanCoverage = require("xiyan.qa.XiYuanCoverage")

return {
    TestRunner = XiYuanTestRunner,
    Coverage = XiYuanCoverage,
}
