--[[
XiYuanIMAPUtils.lua - IMAP 工具函数模块

汐源邮箱 - 潮汐之源，连接无限

提供 IMAP 客户端使用的辅助函数和别名方法。
]]

local table = table
local string = string
local ipairs = ipairs

local XiYuanIMAPUtils = {}
XiYuanIMAPUtils.__index = XiYuanIMAPUtils

--- 创建工具函数模块 @en Create new instance
-- @tparam XiYuanIMAP imap IMAP 客户端实例 @en Create new instance
-- @treturn XiYuanIMAPUtils 工具函数模块实例 @en Create new instance
function XiYuanIMAPUtils.new(imap)
    local self = setmetatable({}, XiYuanIMAPUtils)
    self._imap = imap
    return self
end

------------------------------------------------------------------------------
-- 基础工具
------------------------------------------------------------------------------

--- 生成下一个标签
function XiYuanIMAPUtils:_next_tag()
    local imap = self._imap
    imap._tag_counter = imap._tag_counter + 1
    return string.format("X%04d", imap._tag_counter)
end

--- 发送命令
function XiYuanIMAPUtils:_send_command(command)
    local imap = self._imap
    if not imap._socket then
        return false, "Not connected"
    end

    local data = command .. "\r\n"
    return imap._socket:send(data)
end

--- 发送原始数据
function XiYuanIMAPUtils:_send_raw(data)
    local imap = self._imap
    if not imap._socket then
        return false
    end
    return imap._socket:send(data)
end

--- 读取一行
function XiYuanIMAPUtils:_read_line()
    local imap = self._imap
    if not imap._socket then
        return nil
    end

    local line = imap._socket:receive("*l")
    if line then
        return line .. "\r\n"
    end
    return nil
end

--- 转义字符串
function XiYuanIMAPUtils:_escape_string(str)
    return str:gsub('[\\"]', "\\%1")
end

--- 转义引用字符串
function XiYuanIMAPUtils:_escape_quoted(str)
    return '"' .. self:_escape_string(str) .. '"'
end

------------------------------------------------------------------------------
-- 搜索别名
------------------------------------------------------------------------------

function XiYuanIMAPUtils:search_all(callback)
    return self._imap:search({"ALL"}, nil, callback)
end

function XiYuanIMAPUtils:search_unseen(callback)
    return self._imap:search({"UNSEEN"}, nil, callback)
end

function XiYuanIMAPUtils:search_from(address, callback)
    return self._imap:search({"FROM", self:_escape_quoted(address)}, nil, callback)
end

function XiYuanIMAPUtils:search_to(address, callback)
    return self._imap:search({"TO", self:_escape_quoted(address)}, nil, callback)
end

function XiYuanIMAPUtils:search_subject(text, callback)
    return self._imap:search({"SUBJECT", self:_escape_quoted(text)}, nil, callback)
end

function XiYuanIMAPUtils:search_flagged(callback)
    return self._imap:search({"FLAGGED"}, nil, callback)
end

function XiYuanIMAPUtils:search_deleted(callback)
    return self._imap:search({"DELETED"}, nil, callback)
end

function XiYuanIMAPUtils:search_since(date, callback)
    return self._imap:search({"SINCE", date}, nil, callback)
end

function XiYuanIMAPUtils:search_before(date, callback)
    return self._imap:search({"BEFORE", date}, nil, callback)
end

------------------------------------------------------------------------------
-- 邮件操作别名 @en Mark as read
------------------------------------------------------------------------------

function XiYuanIMAPUtils:mark_read(ids, use_uid, callback)
    return self._imap:store(ids, XiYuanIMAP.SYSTEM_FLAG.SEEN, "ADD", use_uid, callback)
end

function XiYuanIMAPUtils:mark_unread(ids, use_uid, callback)
    return self._imap:store(ids, XiYuanIMAP.SYSTEM_FLAG.SEEN, "REMOVE", use_uid, callback)
end

function XiYuanIMAPUtils:mark_answered(ids, use_uid, callback)
    return self._imap:store(ids, XiYuanIMAP.SYSTEM_FLAG.ANSWERED, "ADD", use_uid, callback)
end

function XiYuanIMAPUtils:get_message(id, use_uid, callback)
    return self._imap:fetch(id, "RFC822", use_uid, callback)
end

function XiYuanIMAPUtils:get_headers(id, use_uid, callback)
    return self._imap:fetch(id, "RFC822.HEADER", use_uid, callback)
end

function XiYuanIMAPUtils:get_body(id, use_uid, callback)
    return self._imap:fetch(id, "RFC822.TEXT", use_uid, callback)
end

function XiYuanIMAPUtils:get_structure(id, use_uid, callback)
    return self._imap:fetch(id, "BODYSTRUCTURE", use_uid, callback)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanIMAPUtils
