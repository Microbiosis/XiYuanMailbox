--[[
i18n/index.lua - XiYuan Mailbox 国际化索引

汐源邮箱 - 潮汐之源，连接无限

国际化/本地化模块统一导出。
]]

local XiYuanI18n = require("xiyan.i18n.XiYuanI18n")
local XiYuanLocale = require("xiyan.i18n.XiYuanLocale")

return {
    I18n = XiYuanI18n,
    Locale = XiYuanLocale,
}
