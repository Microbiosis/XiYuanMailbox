--[[
    统一库加载模块
    提供统一的库加载接口，支持缓存和路径自动检测
]]
local _M = { _VERSION = "1.0" }

-- 缓存
local cache = {}
local SEP = package.config:sub(1, 1)

-- 搜索目录
local search_dirs = {
    "./src/xiyuan/libs",
    "./libs",
    "/usr/local/share/lua/5.5",
    "/usr/local/share/lua/5.1",
}

--------------------------------------------------------------------------------
-- 通用加载器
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
        -- 尝试 _lfs 包装器
        local ok, lfs = pcall(require, "_lfs")
        if ok and lfs then return lfs, true end
        -- 尝试系统 lfs
        ok, lfs = pcall(require, "lfs")
        return ok and lfs, ok and lfs
    end,

    lanes = function()
        local ok, lanes = pcall(require, "lanes")
        if ok and lanes then return lanes, true end
        return nil, false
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
        -- dkjson
        local ok, json = pcall(require, "dkjson")
        if ok and json then return json, true end
        -- cjson
        ok, json = pcall(require, "cjson")
        return ok and json, ok and json
    end,
}

--------------------------------------------------------------------------------
-- 模块接口
--------------------------------------------------------------------------------
_M.lfs = function() return load_module("lfs", {loaders.lfs}) end
_M.lanes = function() return load_module("lanes", {loaders.lanes}) end
_M.socket = function() return load_module("socket", {loaders.socket}) end
_M.ssl = function() return load_module("ssl", {loaders.ssl}) end
_M.mime = function() return load_module("mime", {loaders.mime}) end
_M.ltn12 = function() return load_module("ltn12", {loaders.ltn12}) end
_M.openssl = function() return load_module("openssl", {loaders.openssl}) end
_M.json = function() return load_module("json", {loaders.json}) end

-- has_* 检查
for _, name in ipairs({"lfs", "lanes", "socket", "ssl", "openssl", "json"}) do
    _M["has_" .. name] = function()
        local _, ok = _M[name]()
        return ok
    end
end

-- 状态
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

-- 预加载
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
