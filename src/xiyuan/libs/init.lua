--[[
    统一库加载模块
    提供统一的库加载接口，支持缓存和路径自动检测

    规范:
    - 缩进: 4 空格
    - 返回: ok, result 格式
]]

local _M = {
    _VERSION = "v1.0.0",
}

--------------------------------------------------------------------------------
-- 模块级变量
--------------------------------------------------------------------------------
local cache = {}
local SEP = package.config:sub(1, 1)

--------------------------------------------------------------------------------
-- 依赖
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- 快捷引用
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- 私有函数
--------------------------------------------------------------------------------
local function load_module(name, loaders)
    if cache[name] then
        return cache[name], true
    end
    for _, loader in ipairs(loaders) do
        local mod, ok = loader()
        if ok and mod then
            cache[name] = mod
            return mod, true
        end
    end
    return nil, false
end

--------------------------------------------------------------------------------
-- 模块加载器
--------------------------------------------------------------------------------
local loaders = {
    lfs = function()
        local ok, lfs = pcall(require, "_lfs")
        if ok and lfs then return lfs, true end
        ok, lfs = pcall(require, "lfs")
        return ok and lfs, ok and lfs
    end,

    lanes = function()
        local ok, lanes = pcall(require, "lanes")
        return ok and lanes, ok and lanes
    end,

    socket = function()
        local ok, socket = pcall(require, "socket")
        return ok and socket, ok and socket
    end,

    ssl = function()
        local ok, ssl = pcall(require, "ssl")
        return ok and ssl, ok and ssl
    end,

    mime = function()
        local ok, mime = pcall(require, "mime")
        return ok and mime, ok and mime
    end,

    ltn12 = function()
        local ok, ltn12 = pcall(require, "ltn12")
        return ok and ltn12, ok and ltn12
    end,

    openssl = function()
        local ok, openssl = pcall(require, "openssl")
        return ok and openssl, ok and openssl
    end,

    json = function()
        local ok, json = pcall(require, "dkjson")
        if ok and json then return json, true end
        ok, json = pcall(require, "cjson")
        return ok and json, ok and json
    end,
}

--------------------------------------------------------------------------------
-- has_* 检查
--------------------------------------------------------------------------------
_M.has_lfs = function()
    local _, ok = _M.lfs()
    return ok
end

_M.has_lanes = function()
    local _, ok = _M.lanes()
    return ok
end

_M.has_socket = function()
    local _, ok = _M.socket()
    return ok
end

_M.has_ssl = function()
    local _, ok = _M.ssl()
    return ok
end

_M.has_openssl = function()
    local _, ok = _M.openssl()
    return ok
end

_M.has_json = function()
    local _, ok = _M.json()
    return ok
end

--------------------------------------------------------------------------------
-- 公共函数
--------------------------------------------------------------------------------
_M.lfs = function()
    return load_module("lfs", {loaders.lfs})
end

_M.lanes = function()
    return load_module("lanes", {loaders.lanes})
end

_M.socket = function()
    return load_module("socket", {loaders.socket})
end

_M.ssl = function()
    return load_module("ssl", {loaders.ssl})
end

_M.mime = function()
    return load_module("mime", {loaders.mime})
end

_M.ltn12 = function()
    return load_module("ltn12", {loaders.ltn12})
end

_M.openssl = function()
    return load_module("openssl", {loaders.openssl})
end

_M.json = function()
    return load_module("json", {loaders.json})
end

--------------------------------------------------------------------------------
-- 状态
--------------------------------------------------------------------------------
function _M.status()
    return {
        lfs = cache.lfs ~= nil,
        lanes = cache.lanes ~= nil,
        socket = cache.socket ~= nil,
        ssl = cache.ssl ~= nil,
        openssl = cache.openssl ~= nil,
        mime = cache.mime ~= nil,
        ltn12 = cache.ltn12 ~= nil,
        json = cache.json ~= nil,
    }
end

--------------------------------------------------------------------------------
-- 预加载
--------------------------------------------------------------------------------
function _M.preload(names)
    local loaded = {}
    for _, name in ipairs(names) do
        if loaders[name] then
            local mod, ok = _M[name]()
            if ok then table.insert(loaded, name) end
        end
    end
    return loaded
end

return _M
