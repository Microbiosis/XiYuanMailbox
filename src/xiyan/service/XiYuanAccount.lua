-- XiYuanAccount.lua — 账户服务 (委托 Rust ext.mail.*)
-- V3.5.1: 协议操作委托 Rust protocol/ 模块

local XiYuanAccount = {}
XiYuanAccount.__index = XiYuanAccount

function XiYuanAccount.new(config)
    local self = setmetatable({}, XiYuanAccount)
    self._config = config
    self._session_id = nil
    return self
end

function XiYuanAccount:connect()
    if not _G.ext or not _G.ext.mail then
        return false, "ext.mail not available"
    end
    self._session_id = _G.ext.mail.connect(self._config)
    return self._session_id ~= nil, nil
end

function XiYuanAccount:disconnect()
    if self._session_id then
        _G.ext.mail.disconnect(self._session_id)
        self._session_id = nil
    end
    return true
end

function XiYuanAccount:fetch(folder, opts)
    if not self._session_id then return nil, "not connected" end
    return _G.ext.mail.fetch(self._session_id, folder, opts), nil
end

function XiYuanAccount:send(envelope)
    if not self._session_id then return nil, "not connected" end
    return _G.ext.mail.send(self._session_id, envelope), nil
end

function XiYuanAccount:search(query)
    if not self._session_id then return nil, "not connected" end
    return _G.ext.mail.search(self._session_id, query), nil
end

function XiYuanAccount:sync(folder)
    if not self._session_id then return nil, "not connected" end
    return _G.ext.mail.sync(self._session_id, folder), nil
end

function XiYuanAccount:set_flags(mail_ids, flags)
    if not self._session_id then return nil, "not connected" end
    return _G.ext.mail.set_flags(self._session_id, mail_ids, flags), nil
end

return XiYuanAccount
