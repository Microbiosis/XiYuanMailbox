--[[
    SMTP Protocol Module
    SMTP协议统一入口

    新架构: 所有子模块通过此入口导出，不再引用旧 API。

    Module Structure:
    - client.lua: SMTP客户端
    - server.lua: SMTP服务器
    - parser.lua: 消息解析
    - auth.lua: 认证机制

    @module xiyuan.lib.protocol.smtp
    @usage local smtp = require("xiyuan.lib.protocol.smtp")
           local client = smtp.client.new({host = "smtp.example.com", port = 587})
]]
local _M = {}
-- 懒加载子模块
local _client = nil
local _server = nil
local _parser = nil
local _auth = nil
--- 获取 client 模块
---@return table client 模块
function _M.client()
    if not _client then
        _client = require("xiyuan.lib.protocol.smtp.client")
    end
    return _client
end
--- 获取 server 模块
---@return table server 模块
function _M.server()
    if not _server then
        _server = require("xiyuan.lib.protocol.smtp.server")
    end
    return _server
end
--- 获取 parser 模块
---@return table parser 模块
function _M.parser()
    if not _parser then
        _parser = require("xiyuan.lib.protocol.smtp.parser")
    end
    return _parser
end
--- 获取 auth 模块
---@return table auth 模块
function _M.auth()
    if not _auth then
        _auth = require("xiyuan.lib.protocol.smtp.auth")
    end
    return _auth
end
-- 预加载模块
local _preloaded = {
    client = require("xiyuan.lib.protocol.smtp.client"),
    server = require("xiyuan.lib.protocol.smtp.server"),
    parser = require("xiyuan.lib.protocol.smtp.parser"),
    auth = require("xiyuan.lib.protocol.smtp.auth"),
}
_M.client = _preloaded.client
_M.server = _preloaded.server
_M.parser = _preloaded.parser
_M.auth = _preloaded.auth
-- 便捷方法
function _M.new_client(options)
    return _preloaded.client.new(options)
end
function _M.new_server(options)
    return _preloaded.server.new(options)
end
function _M.send_email(options)
    options = options or {}

    local c = _preloaded.client.new({
        host = options.host or "localhost",
        port = options.port or 25,
        timeout = options.timeout or 30,
        tls = options.tls or false
    })

    local ok, err = c:connect()
    if not ok then
        return false, "Connection failed: " .. err
    end

    if options.tls and not c.is_tls then
        local tls_ok, tls_err = c:starttls()
        if not tls_ok then
            c:close()
            return false, "STARTTLS failed: " .. tls_err
        end
    end

    ok, err = c:send({
        from = options.from,
        to = options.to,
        cc = options.cc,
        bcc = options.bcc,
        content = options.content,
        username = options.username,
        password = options.password,
        auth_method = options.auth_method
    })

    c:close()

    if not ok then
        return false, "Send failed: " .. err
    end

    return true, nil
end
-- 版本信息
_M._VERSION = "1.1.0"
--- 获取 SMTP 模块信息
---@return table 模块信息
function _M.info()
    return {
        version = _M._VERSION,
        submodules = {
            client = _preloaded.client._VERSION,
            server = _preloaded.server._VERSION,
            parser = _preloaded.parser._VERSION,
            auth = _preloaded.auth._VERSION
        }
    }
end
return _M
