--[[
    IMAP Module - Unified Entry Point
    IMAP 模块 - 统一入口

    新架构: 所有子模块通过此入口导出，不再引用旧 API。

    Usage:
        local imap = require("xiyuan.lib.net.imap")
        local client = imap.client
        local parser = imap.parser
        local ximap_commands = imap.commands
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
        _client = require("xiyuan.lib.net.imap.imap_client")
    end
    return _client
end
--- 获取 parser 模块
---@return table parser 模块
function _M.parser()
    if not _parser then
        _parser = require("xiyuan.lib.net.imap.parser")
    end
    return _parser
end
--- 获取 commands 模块
---@return table commands 模块
function _M.commands()
    if not _commands then
        _commands = require("xiyuan.lib.net.imap.imap_commands")
    end
    return _commands
end
-- 预加载模块
local _preloaded = {
    client = require("xiyuan.lib.net.imap.imap_client"),
    parser = require("xiyuan.lib.net.imap.parser"),
    commands = require("xiyuan.lib.net.imap.imap_commands"),
}
_M.client = _preloaded.client
_M.parser = _preloaded.parser
_M.commands = _preloaded.commands
-- 快捷方法
_M.new = _preloaded.client.new
_M.connect = _preloaded.client.connect
-- 版本信息
_M._VERSION = "v1.0.0"
return _M
