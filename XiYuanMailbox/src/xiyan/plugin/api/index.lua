--[[
index.lua - XiYuan Mailbox 插件 API 接口

汐源邮箱 - 潮汐之源，连接无限

导出所有插件 API 接口。
]]

return {
    mail = require("xiyan.plugin.api.mail"),
    account = require("xiyan.plugin.api.account"),
    folder = require("xiyan.plugin.api.folder"),
}
