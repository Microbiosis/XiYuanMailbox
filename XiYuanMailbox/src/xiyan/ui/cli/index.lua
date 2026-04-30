--[[
index.lua - XiYuan Mailbox CLI 层

汐源邮箱 - 潮汐之源，连接无限

CLI 层索引模块。
]]

local XiYuanCLI = require("xiyan.ui.cli.XiYuanCLI")

return {
    CLI = XiYuanCLI,
    main = XiYuanCLI.main,
}
