--[[
XiYuan IO - 导入导出模块索引

汐源邮箱 - 潮汐之源，连接无限

导出所有 IO 层模块（导入、导出、解析器）。
]]

local XiYuanImporter = require("xiyan.io.XiYuanImporter")
local XiYuanExporter = require("xiyan.io.XiYuanExporter")
local XiYuanEMLParser = require("xiyan.io.XiYuanEMLParser")
local XiYuanMboxParser = require("xiyan.io.XiYuanMboxParser")

return {
    Importer = XiYuanImporter,
    Exporter = XiYuanExporter,
    EMLParser = XiYuanEMLParser,
    MboxParser = XiYuanMboxParser,
}
