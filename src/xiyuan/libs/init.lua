--[[
    统一库加载模块 / Unified Library Loader

    统一管理第三方库加载，消除重复代码
    - 缓存已加载的模块
    - 统一错误处理
    - 自动路径设置（无硬编码）

    @module xiyuan.libs
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 内部缓存
--------------------------------------------------------------------------------

local cache = {
    lfs = nil,
    lanes = nil,
    socket = nil,
    openssl = nil,
    dkjson = nil,
    json = nil
}

--------------------------------------------------------------------------------
-- 路径工具（无硬编码）
--------------------------------------------------------------------------------

-- 获取 libs 目录路径
local function get_libs_dir()
    -- 方法1: 从调用栈获取
    local info = debug.getinfo(2, "S")
    if info then
        local path = info.source:match("@(.*)")
        if path then
            return path:match("(.*/)") or "."
        end
    end
    -- 方法2: 从已加载的包路径推断
    for p in package.path:gmatch("[^;]+") do
        local libs_path = p:gsub("/?[^/]+/?init%.lua$", "")
        if libs_path ~= p and libs_path ~= "" then
            return libs_path
        end
    end
    -- 方法3: 回退到当前工作目录下的相对位置
    return "./src/xiyuan/libs"
end

-- 搜索 .so 文件位置
local function find_so_path(name, search_dirs)
    for _, dir in ipairs(search_dirs) do
        local path = dir .. "/" .. name .. ".so"
        local f = loadfile(path)
        if f then
            return dir
        end
    end
    return nil
end

-- 获取搜索目录列表
local function get_search_dirs()
    local dirs = {}

    -- libs 目录
    local libs_dir = get_libs_dir()
    table.insert(dirs, libs_dir)

    -- 父目录的 libs
    local parent = libs_dir:gsub("[^/]+$", "")
    if parent ~= libs_dir then
        table.insert(dirs, parent .. "libs")
    end

    -- 从 package.cpath 提取标准路径
    for p in package.cpath:gmatch("[^;]+") do
        if p:match("%?%.") then
            local dir = p:gsub("/?%?%.[^/]+$", "")
            if dir and dir ~= "" and dir ~= "." then
                table.insert(dirs, dir)
            end
        end
    end

    return dirs
end

--------------------------------------------------------------------------------
-- 基础加载器
--------------------------------------------------------------------------------

--[[
    加载 C 库（无硬编码路径）
    @param name string 库名
    @return table|nil, boolean 模块和是否成功
]]
local function load_so_library(name)
    local dirs = get_search_dirs()
    local so_dir = find_so_path(name, dirs)

    if so_dir then
        local orig_cpath = package.cpath
        package.cpath = so_dir .. "/?.so;" .. orig_cpath
        local ok, lib = pcall(require, name)
        package.cpath = orig_cpath
        return ok and lib or nil, ok
    end

    -- 回退：直接 require（使用 package.cpath）
    local ok, lib = pcall(require, name)
    return ok and lib or nil, ok
end

--[[
    加载 Lua 库
    @param name string 库名
    @return table|nil, boolean 模块和是否成功
]]
local function load_lua_library(name)
    local ok, lib = pcall(require, name)
    return ok and lib or nil, ok
end

--------------------------------------------------------------------------------
-- 公共 API
--------------------------------------------------------------------------------

--[[
    安全加载 LuaFileSystem
    @return table|nil, boolean
]]
function _M.lfs()
    if cache.lfs then
        return cache.lfs, true
    end

    -- 优先 _lfs 包装器
    local ok, lfs = pcall(require, "_lfs")
    if ok and lfs then
        cache.lfs = lfs
        return lfs, true
    end

    -- 回退：直接加载
    lfs, ok = load_so_library("lfs")
    if ok and lfs then
        cache.lfs = lfs
        return lfs, true
    end

    return nil, false
end

function _M.has_lfs()
    local _, ok = _M.lfs()
    return ok
end

--[[
    安全加载 LuaLanes
    @return table|nil, boolean, string|nil
]]
function _M.lanes()
    if cache.lanes then
        return cache.lanes, true, cache.lanes.version or "3.16.0"
    end

    local ok, lanes = pcall(require, "lanes")
    if ok and lanes then
        cache.lanes = lanes
        return lanes, true, lanes.version or "3.16.0"
    end

    -- 尝试从 libs 目录加载
    lanes, ok = load_so_library("lanes")
    if ok and lanes then
        cache.lanes = lanes
        return lanes, true, lanes.version or "3.16.0"
    end

    return nil, false, nil
end

function _M.has_lanes()
    local _, ok = _M.lanes()
    return ok
end

function _M.lanes_version()
    local _, ok, ver = _M.lanes()
    return ok and ver or nil
end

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

--[[
    安全加载 OpenSSL
    @return table|nil, boolean
]]
function _M.openssl()
    if cache.openssl then
        return cache.openssl, true
    end

    local openssl, ok = load_so_library("openssl")
    if ok and openssl then
        cache.openssl = openssl
        return openssl, true
    end

    return nil, false
end

--[[
    安全加载 dkjson
    @return table|nil, boolean
]]
function _M.dkjson()
    if cache.dkjson then
        return cache.dkjson, true
    end

    local dkjson, ok = load_lua_library("dkjson")
    if ok and dkjson then
        cache.dkjson = dkjson
        return dkjson, true
    end

    return nil, false
end

--[[
    安全加载 JSON (优先 dkjson)
    @return table|nil, boolean
]]
function _M.json()
    if cache.json then
        return cache.json, true
    end

    local json, ok = _M.dkjson()
    if ok and json then
        cache.json = json
        return json, true
    end

    -- 回退到 cjson
    json, ok = load_so_library("cjson")
    if ok and json then
        cache.json = json
        return json, true
    end

    -- 回退到 lua-cjson
    json, ok = load_lua_library("cjson.safe")
    if ok and json then
        cache.json = json
        return json, true
    end

    return nil, false
end

--[[
    通用安全加载
    @param mod_name string 模块名
    @return any, boolean
]]
function _M.require(mod_name)
    if cache[mod_name] then
        return cache[mod_name], true
    end

    local ok, result = pcall(require, mod_name)
    if ok then
        cache[mod_name] = result
        return result, true
    end
    return nil, false
end

--[[
    重置缓存（用于测试）
]]
function _M.reset()
    for k in pairs(cache) do
        cache[k] = nil
    end
end

--[[
    获取缓存状态
    @return table
]]
function _M.status()
    return {
        lfs = cache.lfs ~= nil,
        lanes = cache.lanes ~= nil,
        socket = cache.socket ~= nil,
        openssl = cache.openssl ~= nil,
        dkjson = cache.dkjson ~= nil,
        json = cache.json ~= nil
    }
end

return _M
