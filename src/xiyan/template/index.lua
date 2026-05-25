--[[
index.lua - XiYuan Mailbox 模板层

汐源邮箱 - 潮汐之源，连接无限

模板层索引模块。Engine/Renderer/Utils 已迁移至 Flutter。
]]

local XiYuanTemplate = require("xiyan.template.XiYuanTemplate")
local XiYuanTemplateHelpers = require("xiyan.template.XiYuanTemplateHelpers")

return {
    Template = XiYuanTemplate,
    TemplateHelpers = XiYuanTemplateHelpers,

    new_template = function(data)
        return XiYuanTemplate.new(data)
    end,

    TYPE = XiYuanTemplate.TYPE,
    STATUS = XiYuanTemplate.STATUS,
}
