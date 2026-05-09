-- mail.lua — 邮件 API（权限检查 + ext 转发）

local Permissions = require("xiyan.plugin.api.permissions")
local json = require("ext.bindings.json")

local MailAPI = {}
MailAPI.__index = MailAPI

function MailAPI.new(plugin_id, sandbox)
    return setmetatable({ _plugin_id = plugin_id, _sandbox = sandbox }, MailAPI)
end

function MailAPI:get(mail_id)
    Permissions.check("mail.read")
    local raw = ext.mail_get(mail_id)
    return json.parse(raw)
end

function MailAPI:list(query, offset, limit)
    Permissions.check("mail.read")
    query = query or {}
    local folder = query.folder or "INBOX"
    local raw = ext.mail_list(folder, limit or 50, offset or 0)
    return json.parse(raw)
end

function MailAPI:count(query)
    Permissions.check("mail.read")
    local list = self:list(query, 0, 1)
    return #list
end

function MailAPI:send(mail)
    Permissions.check("mail.send")
    local raw = ext.mail_send(mail)
    local result = json.parse(raw)
    if result.success then
        return true
    else
        return false, result.message or "发送失败"
    end
end

function MailAPI:flag(mail_id, flags)
    Permissions.check("mail.write")
    local raw = ext.mail_update(mail_id, flags)
    local result = json.parse(raw)
    return result.success or false, result.message
end

function MailAPI:delete(mail_id)
    Permissions.check("mail.write")
    local raw = ext.mail_delete(mail_id)
    return raw == "true", nil
end

function MailAPI:move(mail_id, folder)
    Permissions.check("mail.write")
    return self:flag(mail_id, { folder = folder })
end

function MailAPI:copy(mail_id, folder)
    Permissions.check("mail.write")
    return self:flag(mail_id, { copy_to = folder })
end

function MailAPI:mark_read(mail_id)
    Permissions.check("mail.write")
    return self:flag(mail_id, { is_read = true })
end

function MailAPI:mark_unread(mail_id)
    Permissions.check("mail.write")
    return self:flag(mail_id, { is_read = false })
end

function MailAPI:add_star(mail_id)
    Permissions.check("mail.write")
    return self:flag(mail_id, { is_starred = true })
end

function MailAPI:remove_star(mail_id)
    Permissions.check("mail.write")
    return self:flag(mail_id, { is_starred = false })
end

return MailAPI
