--[[
    _lfs.lua - LuaFileSystem 包装器 / LuaFileSystem Wrapper

    优先级：
    1. 项目内 libs/lfs.so (源代码编译)
    2. 系统 LuaFileSystem

    来源：luafilesystem-master v1.9.0
    编译：gcc -shared -fPIC

    @module _lfs
    @version 1.9.0
]]

-- 保存原始路径
local orig_cpath = package.cpath

-- 获取当前脚本所在目录
local function get_script_dir()
    local info = debug.getinfo(1, "S")
    local path = info.source:match("@(.*)")
    if path then
        return path:match("(.*/)") or "."
    end
    return "."
end

-- 尝试加载 LuaFileSystem
local lfs = nil

-- 方法1: 尝试项目内 libs 目录
local script_dir = get_script_dir()
local project_lfs_path = script_dir .. "/lfs.so"
local test_lfs, err = loadfile(project_lfs_path)
if test_lfs then
    -- 方法1成功，使用项目内的 lfs.so
    package.cpath = script_dir .. "/?.so;" .. orig_cpath
    lfs = require("lfs")
else
    -- 方法2: 尝试系统路径
    package.cpath = "/usr/local/lib/lua/5.5/?.so;" .. orig_cpath
    local ok
    ok, lfs = pcall(require, "lfs")
    if not ok then
        lfs = nil
    end
end

-- 恢复原始路径
package.cpath = orig_cpath

return lfs
