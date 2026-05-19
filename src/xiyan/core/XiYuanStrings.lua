--[[
XiYuanStrings.lua — XiYuan Mailbox 字符串处理模块
汐源邮箱 - 潮汐之源，连接无限

V3.5.0 重构: 拆分为 4 个子模块, 本文件为向后兼容索引。
所有 require("xiyan.core.XiYuanStrings") 调用路径不变。
]]

-- 共享表 — 各子模块向此表注入函数
local XiYuanStrings = {}
XiYuanStrings.__index = XiYuanStrings

-- 按依赖顺序加载: basic → manipulation → encode → utility
require("xiyan.core.strings.basic")(XiYuanStrings)
require("xiyan.core.strings.manipulation")(XiYuanStrings)
require("xiyan.core.strings.encode")(XiYuanStrings)
require("xiyan.core.strings.utility")(XiYuanStrings)

return XiYuanStrings
