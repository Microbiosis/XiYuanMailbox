--[[
    统一库加载模块 / Unified Library Loader

    统一管理第三方库加载，消除重复代码
    - 缓存已加载的模块
    - 统一错误处理
    - 自动路径设置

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
-- 路径工具
--------------------------------------------------------------------------------

-- 获取脚本所在目录
local function get_script_dir()
    local info = debug.getinfo(1, "S")
    if info then
        local path = info.source:match("@(.*)")
        if path then
            return path:match("(.*/)") or "."
        end
    end
    return "."
end

-- 保存原始路径
local orig_cpath = package.cpath
local orig_path = package.path

-- 设置库路径
local function setup_lib_path()
    local script_dir = get_script_dir()
    -- 优先项目内 libs 目录
    package.cpath = script_dir .. "/?.so;" .. orig_cpath
    package.path = script_dir .. "/?.lua;" .. orig_path
end

-- 恢复原始路径
local function restore_path()
    package.cpath = orig_cpath
    package.path = orig_path
end

--------------------------------------------------------------------------------
-- 安全加载函数
--------------------------------------------------------------------------------

--[[
    安全加载 LuaFileSystem
    @return table|nil lfs 模块
    @return boolean 是否成功
]]
function _M.lfs()
    if cache.lfs then
        return cache.lfs, true
    end

    setup_lib_path()
    local ok, lfs = pcall(require, "_lfs")
    if not ok then
        ok, lfs = pcall(require, "lfs")
    end
    restore_path()

    if ok and lfs then
        cache.lfs = lfs
        return lfs, true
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

--[[
    安全加载 LuaLanes
    @return table|nil lanes 模块
    @return boolean 是否成功
    @return string|nil 版本
]]
function _M.lanes()
    if cache.lanes then
        return cache.lanes, true, cache.lanes.version or "3.16.0"
    end

    setup_lib_path()
    local ok, lanes = pcall(require, "lanes")
    restore_path()

    if ok and lanes then
        cache.lanes = lanes
        return lanes, true, lanes.version or "3.16.0"
    end
    return nil, false, nil
end

--[[
    检查 LuaLanes 是否可用
    @return boolean
]]
function _M.has_lanes()
    local _, ok = _M.lanes()
    return ok
end

--[[
    获取 LuaLanes 版本
    @return string|nil
]]
function _M.lanes_version()
    local _, ok, ver = _M.lanes()
    return ok and ver or nil
end

--[[
    安全加载 LuaSocket
    @return table|nil socket 模块
    @return boolean 是否成功
]]
function _M.socket()
    if cache.socket then
        return cache.socket, true
    end

    local ok, socket = pcall(require, "socket")
    if ok and socket then
        cache.socket = socket
        return socket, true
    end
    return nil, false
end

--[[
    安全加载 OpenSSL
    @return table|nil openssl 模块
    @return boolean 是否成功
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

--[[
    安全加载 dkjson
    @return table|nil dkjson 模块
    @return boolean 是否成功
]]
function _M.dkjson()
    if cache.dkjson then
        return cache.dkjson, true
    end

    local ok, dkjson = pcall(require, "dkjson")
    if ok and dkjson then
        cache.dkjson = dkjson
        return dkjson, true
    end
    return nil, false
end

--[[
    安全加载 JSON (优先 dkjson，回退到 cjson)
    @return table|nil json 模块
    @return boolean 是否成功
]]
function _M.json()
    if cache.json then
        return cache.json, true
    end

    -- 优先 dkjson
    local ok, json = _M.dkjson()
    if ok then
        cache.json = json
        return json, true
    end

    -- 回退到 cjson
    ok, json = pcall(require, "cjson")
    if ok and json then
        cache.json = json
        return json, true
    end

    -- 回退到 lua-cjson
    ok, json = pcall(require, "cjson.safe")
    if ok and json then
        cache.json = json
        return json, true
    end

    return nil, false
end

--[[
    通用安全加载
    @param mod_name string 模块名
    @return any 模块或 nil
    @return boolean 是否成功
]]
function _M.require(mod_name)
    local ok, result = pcall(require, mod_name)
    if ok then
        return result, true
    end
    return nil, false
end

--[[
    重置缓存（用于测试）
]]
function _M.reset()
    cache = {
        lfs = nil,
        lanes = nil,
        socket = nil,
        openssl = nil,
        dkjson = nil,
        json = nil
    }
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
