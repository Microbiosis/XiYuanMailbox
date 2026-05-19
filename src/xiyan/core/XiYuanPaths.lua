--[[
XiYuanPaths.lua — XiYuan Mailbox 路径处理模块
汐源邮箱 - 潮汐之源，连接无限

V3.5.0 重构: 拆分为 4 个子模块, 本文件为向后兼容索引。
所有 require("xiyan.core.XiYuanPaths") 调用路径不变。
]]

local XiYuanPaths = {}
XiYuanPaths.__index = XiYuanPaths

-- 按依赖顺序加载: detect → manipulation → query → dirs
require("xiyan.core.paths.detect")(XiYuanPaths)
require("xiyan.core.paths.manipulation")(XiYuanPaths)
require("xiyan.core.paths.query")(XiYuanPaths)
require("xiyan.core.paths.dirs")(XiYuanPaths)

return XiYuanPaths
