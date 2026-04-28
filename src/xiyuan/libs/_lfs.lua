--[[
_lfs.lua - LuaFileSystem 包装器

直接加载 LuaFileSystem。
--]]

-- 保存原始路径
local orig_cpath = package.cpath

-- 添加 LuaFileSystem 路径
package.cpath = "/usr/local/lib/lua/5.5/?.so;" .. orig_cpath

-- 加载 LuaFileSystem
local lfs = require("lfs")

-- 恢复路径
package.cpath = orig_cpath

return lfs
