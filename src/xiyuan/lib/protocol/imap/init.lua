--[[
    IMAP Protocol Module
    IMAP协议统一入口

    新架构: 所有子模块通过此入口导出，不再引用旧 API。

    Module Structure:
    - client.lua: IMAP客户端
    - parser.lua: 响应解析
    - commands.lua: 命令定义

    @module xiyuan.lib.protocol.imap
    @usage local imap = require("xiyuan.lib.protocol.imap")
           local client = imap.client.new({host = "imap.example.com", port = 993})
]]
local _M = {}
-- 懒加载子模块
local _client = nil
local _parser = nil
local _commands = nil
--- 获取 client 模块
---@return table client 模块
function _M.client()
    if not _client then
        _client = require("xiyuan.lib.protocol.imap.client")
    end
    return _client
end
--- 获取 parser 模块
---@return table parser 模块
function _M.parser()
    if not _parser then
        _parser = require("xiyuan.lib.protocol.imap.parser")
    end
    return _parser
end
--- 获取 commands 模块
---@return table commands 模块
function _M.commands()
    if not _commands then
        _commands = require("xiyuan.lib.protocol.imap.commands")
    end
    return _commands
end
-- 预加载模块
local _preloaded = {
    client = require("xiyuan.lib.protocol.imap.client"),
    parser = require("xiyuan.lib.protocol.imap.parser"),
    commands = require("xiyuan.lib.protocol.imap.commands"),
}
_M.client = _preloaded.client
_M.parser = _preloaded.parser
_M.commands = _preloaded.commands
-- 便捷方法
function _M.new_client(options)
    return _preloaded.client.new(options)
end
function _M.connect(options)
    options = options or {}

    local c = _preloaded.client.new({
        host = options.host or "localhost",
        port = options.port or 993,
        username = options.username,
        password = options.password,
        timeout = options.timeout or 60,
        tls = options.tls ~= false
    })

    local ok, err = c:connect()
    if not ok then
        return nil, "Connection failed: " .. err
    end

    if options.username and options.password then
        local auth_ok, auth_err = c:auth(options.auth_method or "login")
        if not auth_ok then
            c:disconnect()
            return nil, "Authentication failed: " .. auth_err
        end
    end

    return c, nil
end
-- 版本信息
_M._VERSION = "1.1.0"
--- 获取 IMAP 模块信息
---@return table 模块信息
function _M.info()
    return {
        version = _M._VERSION,
        submodules = {
            client = _preloaded.client._VERSION,
            parser = _preloaded.parser._VERSION,
            commands = _preloaded.commands._VERSION
        }
    }
end
return _M
