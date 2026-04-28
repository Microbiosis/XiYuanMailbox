--[[
    LuaSec 1.3.2 - SSL/TLS support for LuaSocket
    Copyright (C) 2006-2024 Bruno Silvestre

    This is a wrapper module that loads all submodules from ssl.so
]]

local _M = {}

-- Get the ssl.so path
local ssl_so_path = "./src/xiyuan/libs/ssl.so"

-- Load all submodules
local core, context, x509, config

local ok, err = pcall(function()
    -- Load ssl_core
    local core_func = package.loadlib(ssl_so_path, "luaopen_ssl_core")
    if not core_func then
        error("Cannot load ssl_core")
    end
    core = core_func()
    if not core then
        error("ssl_core returned nil")
    end

    -- Load ssl_context
    local ctx_func = package.loadlib(ssl_so_path, "luaopen_ssl_context")
    if ctx_func then
        context = ctx_func()
    end

    -- Load ssl_x509
    local x509_func = package.loadlib(ssl_so_path, "luaopen_ssl_x509")
    if x509_func then
        x509 = x509_func()
    end

    -- Load ssl_config
    local cfg_func = package.loadlib(ssl_so_path, "luaopen_ssl_config")
    if cfg_func then
        config = cfg_func()
    end
end)

if not ok or not core then
    error("Failed to load ssl.core: " .. tostring(err))
end

-- Export modules
_M.core = core
_M.context = context
_M.x509 = x509
_M.config = config

-- Copy functions from core
for k, v in pairs(core) do
    _M[k] = v
end

-- Add version if available
if core.version then
    _M._VERSION = core.version()
end

return _M
