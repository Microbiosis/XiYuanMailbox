--[[
index.lua - XiYuan Mailbox 模板层

汐源邮箱 - 潮汐之源，连接无限

模板层索引模块，统一导出所有模板相关模块。
]]

local XiYuanTemplate = require("xiyan.template.XiYuanTemplate")
local XiYuanTemplateEngine = require("xiyan.template.XiYuanTemplateEngine")

return {
    -- 核心类
    Template = XiYuanTemplate,
    TemplateEngine = XiYuanTemplateEngine,

    -- 工厂函数
    new_template = function(data)
        return XiYuanTemplate.new(data)
    end,

    new_engine = function(options)
        return XiYuanTemplateEngine.new(options)
    end,

    -- 常量
    TYPE = XiYuanTemplate.TYPE,
    STATUS = XiYuanTemplate.STATUS,
}
