--[[
    统一库加载模块 / Unified Library Loader

    提供统一的库加载接口，支持缓存和路径自动检测
    Unified library loader with caching and auto path detection

    使用方式 / Usage:
        local libs = require("xiyuan.libs")

        -- 加载 LuaFileSystem
        local lfs, ok = libs.lfs()
        if ok then
            print("LuaFileSystem loaded")
        end

        -- 加载 LuaLanes
        local lanes, ok = libs.lanes()
        if ok then
            print("LuaLanes loaded")
        end

        -- 检查模块是否可用
        if libs.has_lfs() then
            print("LuaFileSystem is available")
        end

    @module xiyuan.libs
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 版本信息
--------------------------------------------------------------------------------

_M._VERSION = "1.0"
_M._DESCRIPTION = "XiYuan Mailbox - Unified Library Loader"

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

-- 缓存已加载的模块
local cache = {
    lfs = nil,
    lanes = nil,
    socket = nil,
    ssl = nil,
    openssl = nil,
    mime = nil,
    ltn12 = nil,
    dkjson = nil,
    json = nil
}

-- Lua 路径分隔符
local SEP = package.config:sub(1, 1)

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

--[[
    获取调用栈中最近的脚本目录
    @return string|nil 脚本目录
]]
local function get_script_dir()
    -- 从调试信息获取
    local info = debug.getinfo(3, "S")
    if info and info.source then
        local path = info.source:match("@(.+)")
        if path then
            return path:gsub("[^" .. SEP .. "]+$", "")
        end
    end
    return nil
end

--[[
    从 package.path 推断 libs 目录
    @return string|nil libs 目录
]]
local function get_libs_dir_from_path()
    for p in package.path:gmatch("[^;]+") do
        local dir = p:gsub("[^" .. SEP .. "]+$", ""):gsub("/?$", "")
        if dir:match("libs$") or dir:match("xiyuan/lua$") then
            return dir
        end
    end
    return nil
end

--[[
    搜索 .so 文件路径
    @param name string 模块名
    @return string|nil, boolean 路径, 是否成功
]]
local function load_so_library(name)
    local search_dirs = {}

    -- 1. 从调用栈获取脚本目录
    local script_dir = get_script_dir()
    if script_dir then
        table.insert(search_dirs, script_dir)
        -- 尝试上一级目录
        local parent = script_dir:gsub("[^" .. SEP .. "]+$", "")
        if parent ~= script_dir then
            table.insert(search_dirs, parent)
        end
    end

    -- 2. 从 package.cpath 获取标准目录
    for p in package.cpath:gmatch("[^;]+") do
        local dir = p:gsub("[^" .. SEP .. "]+$", "")
        table.insert(search_dirs, dir)
    end

    -- 3. 常见目录
    table.insert(search_dirs, "./src/xiyuan/libs")
    table.insert(search_dirs, "./libs")
    table.insert(search_dirs, "/usr/local/lib/lua/5.5")
    table.insert(search_dirs, "/usr/lib/lua/5.5")

    -- 去重
    local seen = {}
    local unique_dirs = {}
    for _, dir in ipairs(search_dirs) do
        if not seen[dir] and dir ~= "" then
            seen[dir] = true
            table.insert(unique_dirs, dir)
        end
    end

    -- 搜索 .so 文件
    for _, dir in ipairs(unique_dirs) do
        -- 尝试直接加载（package.cpath 方式）
        local so_path = dir .. SEP .. name .. ".so"
        local f = loadfile(so_path)
        if f then
            return so_path, true
        end

        -- 尝试 _name.so 格式
        so_path = dir .. SEP .. "_" .. name .. ".so"
        f = loadfile(so_path)
        if f then
            return so_path, true
        end
    end

    return nil, false
end

--[[
    加载 Lua 库文件
    @param name string 模块名
    @return table|nil, boolean
]]
local function load_lua_library(name)
    -- 先尝试标准 require
    local ok, lib = pcall(require, name)
    if ok and lib then
        return lib, true
    end

    -- 尝试从 libs 目录加载
    local search_dirs = {
        "./src/xiyuan/libs",
        "./libs",
        get_script_dir() or ".",
    }

    for _, dir in ipairs(search_dirs) do
        local lua_path = dir .. SEP .. name .. ".lua"
        local f = loadfile(lua_path)
        if f then
            local ok, lib = pcall(f)
            if ok and lib then
                return lib, true
            end
        end
    end

    return nil, false
end

--------------------------------------------------------------------------------
-- LuaFileSystem
--------------------------------------------------------------------------------

--[[
    安全加载 LuaFileSystem
    @return table|nil, boolean
]]
function _M.lfs()
    if cache.lfs then
        return cache.lfs, true
    end

    -- 直接 require _lfs 包装器
    local ok, result = pcall(require, "_lfs")
    if ok and result then
        cache.lfs = result
        return result, true
    end

    -- 尝试直接 require lfs
    ok, result = pcall(require, "lfs")
    if ok and result then
        cache.lfs = result
        return result, true
    end

    return nil, false
end

--[[
    检查 LuaFileSystem 是否可用
    @return boolean
]]
function _M.has_lfs()
    local _, ok = _M.lfs()
    return ok
end

--------------------------------------------------------------------------------
-- LuaLanes
--------------------------------------------------------------------------------

--[[
    安全加载 LuaLanes
    @return table|nil, boolean
]]
function _M.lanes()
    if cache.lanes then
        return cache.lanes, true
    end

    -- 先尝试 lanes.lua（需要设置正确的路径）
    local lanes_path = load_so_library("lanes")
    if lanes_path then
        -- 直接加载 lanes.lua
        local f = loadfile(lanes_path:gsub("lanes$", "lanes.lua"))
        if f then
            local ok, lanes = pcall(f)
            if ok and lanes then
                cache.lanes = lanes
                return lanes, true
            end
        end
    end

    -- 尝试直接 require
    local ok, lanes = pcall(require, "lanes")
    if ok and lanes then
        cache.lanes = lanes
        return lanes, true
    end

    return nil, false
end

--[[
    检查 LuaLanes 是否可用
    @return boolean
]]
function _M.has_lanes()
    local _, ok = _M.lanes()
    return ok
end

--------------------------------------------------------------------------------
-- LuaSocket
--------------------------------------------------------------------------------

--[[
    安全加载 LuaSocket
    @return table|nil, boolean
]]
function _M.socket()
    if cache.socket then
        return cache.socket, true
    end

    local socket, ok = load_lua_library("socket")
    if ok and socket then
        cache.socket = socket
        return socket, true
    end

    return nil, false
end

function _M.has_socket()
    local _, ok = _M.socket()
    return ok
end

--------------------------------------------------------------------------------
-- LuaSec (SSL/TLS)
--------------------------------------------------------------------------------

--[[
    安全加载 LuaSec (SSL/TLS)
    @return table|nil, boolean
]]
function _M.ssl()
    if cache.ssl then
        return cache.ssl, true
    end

    local ssl, ok = load_lua_library("ssl")
    if ok and ssl then
        cache.ssl = ssl
        return ssl, true
    end

    return nil, false
end

function _M.has_ssl()
    local _, ok = _M.ssl()
    return ok
end

--------------------------------------------------------------------------------
-- mime
--------------------------------------------------------------------------------

--[[
    安全加载 mime
    @return table|nil, boolean
]]
function _M.mime()
    if cache.mime then
        return cache.mime, true
    end

    local mime, ok = load_lua_library("mime")
    if ok and mime then
        cache.mime = mime
        return mime, true
    end

    return nil, false
end

--------------------------------------------------------------------------------
-- ltn12
--------------------------------------------------------------------------------

--[[
    安全加载 ltn12
    @return table|nil, boolean
]]
function _M.ltn12()
    if cache.ltn12 then
        return cache.ltn12, true
    end

    local ltn12, ok = load_lua_library("ltn12")
    if ok and ltn12 then
        cache.ltn12 = ltn12
        return ltn12, true
    end

    return nil, false
end

--------------------------------------------------------------------------------
-- OpenSSL
--------------------------------------------------------------------------------

--[[
    安全加载 OpenSSL
    @return table|nil, boolean
]]
function _M.openssl()
    if cache.openssl then
        return cache.openssl, true
    end

    local ok, openssl = pcall(require, "openssl")
    if ok and openssl then
        cache.openssl = openssl
        return openssl, true
    end

    return nil, false
end

function _M.has_openssl()
    local _, ok = _M.openssl()
    return ok
end

--------------------------------------------------------------------------------
-- JSON
--------------------------------------------------------------------------------

--[[
    安全加载 JSON（dkjson 或 cjson）
    @return table|nil, boolean
]]
function _M.json()
    if cache.json then
        return cache.json, true
    end

    -- 尝试 dkjson
    local ok, json = pcall(require, "dkjson")
    if ok and json then
        cache.json = json
        cache.dkjson = json
        return json, true
    end

    -- 尝试 cjson
    ok, json = pcall(require, "cjson")
    if ok and json then
        cache.json = json
        return json, true
    end

    return nil, false
end

function _M.has_json()
    local _, ok = _M.json()
    return ok
end

--------------------------------------------------------------------------------
-- 状态
--------------------------------------------------------------------------------

--[[
    获取缓存状态
    @return table
]]
function _M.status()
    return {
        lfs = cache.lfs ~= nil,
        lanes = cache.lanes ~= nil,
        socket = cache.socket ~= nil,
        ssl = cache.ssl ~= nil,
        openssl = cache.openssl ~= nil,
        mime = cache.mime ~= nil,
        ltn12 = cache.ltn12 ~= nil,
        dkjson = cache.dkjson ~= nil,
        json = cache.json ~= nil
    }
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
