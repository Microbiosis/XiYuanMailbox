--[[
    SMTP Module - Unified Entry Point
    SMTP 模块 - 统一入口

    新架构: 所有子模块通过此入口导出，不再引用旧 API。

    Usage:
        local smtp = require("xiyuan.lib.net.smtp")
        local client = smtp.client
        local auth = smtp.auth
        local parser = smtp.parser
]]
local _M = {}
-- 懒加载子模块
local _client = nil
local _auth = nil
local _parser = nil
--- 获取 client 模块
---@return table client 模块
function _M.client()
    if not _client then
        _client = require("xiyuan.lib.net.smtp.smtp_client")
    end
    return _client
end
--- 获取 auth 模块
---@return table auth 模块
function _M.auth()
    if not _auth then
        _auth = require("xiyuan.lib.net.smtp.auth")
    end
    return _auth
end
--- 获取 parser 模块
---@return table parser 模块
function _M.parser()
    if not _parser then
        _parser = require("xiyuan.lib.net.smtp.parser")
    end
    return _parser
end
-- 预加载模块
local _preloaded = {
    client = require("xiyuan.lib.net.smtp.smtp_client"),
    auth = require("xiyuan.lib.net.smtp.auth"),
    parser = require("xiyuan.lib.net.smtp.parser"),
}
_M.client = _preloaded.client
_M.auth = _preloaded.auth
_M.parser = _preloaded.parser
-- 快捷方法
_M.new = _preloaded.client.new
_M.send = _preloaded.client.send
-- 版本信息
_M._VERSION = "v1.0.0"
return _M
