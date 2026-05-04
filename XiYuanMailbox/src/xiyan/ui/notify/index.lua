--[[
notify/index.lua - XiYuan Mailbox 通知子系统

汐源邮箱 - 潮汐之源，连接无限

通知系统的统一导出点。
]]

return {
    Notify = require("xiyan.ui.notify.XiYuanNotify"),
    Desktop = require("xiyan.ui.notify.XiYuanNotifyDesktop"),
    Templates = require("xiyan.ui.notify.XiYuanNotifyTemplates"),
    Types = require("xiyan.ui.notify.XiYuanNotifyTypes"),
}
