--[[
index.lua - XiYuan Mailbox 拼写检查层

汐源邮箱 - 潮汐之源，连接无限

拼写检查层索引模块，统一导出所有拼写检查相关模块。
]]

local XiYuanDictionary = require("xiyan.spell.XiYuanDictionary")
local XiYuanSpellChecker = require("xiyan.spell.XiYuanSpellChecker")

return {
    -- 核心类
    Dictionary = XiYuanDictionary,
    SpellChecker = XiYuanSpellChecker,

    -- 工厂函数
    new_dictionary = function(options)
        return XiYuanDictionary.new(options)
    end,

    new_checker = function(options)
        return XiYuanSpellChecker.new(options)
    end,

    -- 常量
    MODE = XiYuanSpellChecker.MODE,
    DICT_TYPE = XiYuanDictionary.TYPE,
}
