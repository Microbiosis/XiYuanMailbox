--[[
index.lua - XiYuan Mailbox 搜索层

汐源邮箱 - 潮汐之源，连接无限

搜索层索引模块，统一导出所有搜索相关模块。
]]

local XiYuanSearchParser = require("xiyan.search.XiYuanSearchParser")
local XiYuanSearchIndex = require("xiyan.search.XiYuanSearchIndex")
local XiYuanSearchEngine = require("xiyan.search.XiYuanSearchEngine")

return {
    -- 核心类
    Parser = XiYuanSearchParser,
    Index = XiYuanSearchIndex,
    Engine = XiYuanSearchEngine,

    -- 工厂函数
    new_parser = function(options)
        return XiYuanSearchParser.new(options)
    end,

    new_index = function(options)
        return XiYuanSearchIndex.new(options)
    end,

    new_engine = function(options)
        return XiYuanSearchEngine.new(options)
    end,

    -- 常量
    MODE = XiYuanSearchEngine.MODE,
    SORT = XiYuanSearchEngine.SORT,
    OPERATORS = XiYuanSearchParser.OPERATORS,
}
