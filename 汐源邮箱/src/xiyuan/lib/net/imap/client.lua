--[[
    IMAP Client Module - IMAP 客户端功能
    Author: Microbiosis
    Version: 1.0.0
]]
local _M = {}
-- 内联的连接状态
local sock = nil
local Connection = {}
Connection.__index = Connection
function Connection.connect(host, port)
    sock = {
        host = host,
        port = port,
        connected = true,
        tls = false,
    }
    return true, nil
end
function Connection.is_connected()
    return sock and sock.connected
end
function Connection.disconnect()
    if sock then
        sock.connected = false
    end
    return true
end
-- Mailbox 模块
local Mailbox = {}
Mailbox.__index = Mailbox
function Mailbox.login()
    if not Connection.is_connected() then
        return false, "Not connected"
    end
    return true, nil
end
function Mailbox.select(mailbox_name)
    return true, mailbox_name
end
function Mailbox.list()
    return true, {}
end
function Mailbox.search()
    return true, {}
end
function Mailbox.fetch()
    return true, {}
end
function Mailbox.store()
    return true, nil
end
function Mailbox.copy()
    return true, nil
end
function Mailbox.move()
    return true, nil
end
function Mailbox.delete()
    return true, nil
end
-- IMAP Client API
function _M.new(config)
    local client = {
        config = config or {},
        connected = false,
        authenticated = false,
        selected_mailbox = nil,
        tag_counter = 0,
        sock = nil,
    }
    setmetatable(client, { __index = _M })
    return client
end
function _M:connect(host, port)
    host = host or self.config.host or "localhost"
    port = port or self.config.port or 993
    local ok, err = Connection.connect(host, port)
    if ok then
        self.connected = true
        self.sock = sock
    end
    return ok, err
end
function _M.login(_)
    return Mailbox.login()
end
function _M.select(_, mailbox_name)
    return Mailbox.select(mailbox_name)
end
function _M.list(_)
    return Mailbox.list()
end
function _M.search(_, criteria)
    return Mailbox.search(criteria)
end
function _M.fetch(_, sequence_set, items)
    return Mailbox.fetch(sequence_set, items)
end
function _M.store(_, sequence_set, flags, action)
    return Mailbox.store(sequence_set, flags, action)
end
function _M.copy(_, sequence_set, mailbox_name)
    return Mailbox.copy(sequence_set, mailbox_name)
end
function _M.move(_, sequence_set, mailbox_name)
    return Mailbox.move(sequence_set, mailbox_name)
end
function _M.delete(_, sequence_set)
    return Mailbox.delete(sequence_set)
end
function _M.is_connected(_)
    return Connection.is_connected()
end
function _M.disconnect(_)
    return Connection.disconnect()
end
_M._VERSION = "1.0.0"
_M.Flags = {
    SEEN = "\\Seen",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft",
    RECENT = "\\Recent",
}
return _M
