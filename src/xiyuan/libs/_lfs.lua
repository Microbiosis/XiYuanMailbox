--[[
    _lfs.lua - LuaFileSystem 包装器 / LuaFileSystem Wrapper

    优先级：
    1. 项目内 libs/lfs.so
    2. 系统 LuaFileSystem (自动检测)

    来源：luafilesystem-master v1.9.0

    @module _lfs
    @version 1.9.0
]]

-- 保存原始路径
local orig_cpath = package.cpath

-- 尝试加载 LuaFileSystem
local lfs = nil

-- 获取当前脚本所在目录
local script_dir = ...
if not script_dir then
    local info = debug.getinfo(1, "S")
    if info then
        local path = info.source:match("@(.*)")
        if path then
            script_dir = path:match("(.*/)") or "."
        end
    end
end
script_dir = script_dir or "."

-- 优先尝试项目内 libs 目录
local try_paths = {
    script_dir,                    -- 当前目录
    script_dir:gsub("[^/]+$", ""), -- 父目录
    "./src/xiyuan/libs",
    "./libs",
}

for _, dir in ipairs(try_paths) do
    local so_path = dir .. "/lfs.so"
    local test = loadfile(so_path)
    if test then
        package.cpath = dir .. "/?.so;" .. orig_cpath
        local ok
        ok, lfs = pcall(require, "lfs")
        if ok and lfs then
            package.cpath = orig_cpath
            return lfs
        end
    end
end

-- 回退到系统路径（从 package.cpath 提取）
local function extract_lua_paths(cpath)
    local paths = {}
    for p in cpath:gmatch("[^;]+") do
        if p:match("lua") and p:match("%.so") then
            local lua_path = p:gsub("/?%?%.[^/]+$", "/?.lua")
            if lua_path ~= p then
                table.insert(paths, lua_path)
            end
        end
    end
    return paths
end

-- 尝试系统路径
local ok
ok, lfs = pcall(require, "lfs")
if ok and lfs then
    package.cpath = orig_cpath
    return lfs
end

-- 全部失败
package.cpath = orig_cpath
return nil
