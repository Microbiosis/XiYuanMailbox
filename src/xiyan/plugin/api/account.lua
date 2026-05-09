-- account.lua — 账户 API（权限检查 + ext 转发）

local Permissions = require("xiyan.plugin.api.permissions")
local json = require("ext.bindings.json")

local AccountAPI = {}
AccountAPI.__index = AccountAPI

function AccountAPI.new(plugin_id, sandbox)
    return setmetatable({ _plugin_id = plugin_id, _sandbox = sandbox }, AccountAPI)
end

function AccountAPI:list()
    Permissions.check("mail.read")
    local raw = ext.account_list()
    return json.parse(raw)
end

function AccountAPI:get(account_id)
    Permissions.check("mail.read")
    local raw = ext.account_get(account_id)
    return json.parse(raw)
end

function AccountAPI:get_default()
    local accounts = self:list()
    for _, a in ipairs(accounts) do
        if a.is_default then return a end
    end
    return accounts[1]
end

function AccountAPI:create(config)
    Permissions.check("mail.write")
    local raw = ext.account_create(config)
    local result = json.parse(raw)
    if result.success then return result.account else return nil, result.message end
end

function AccountAPI:update(account_id, config)
    Permissions.check("mail.write")
    local raw = ext.account_update(account_id, config)
    local result = json.parse(raw)
    return result.success, result.message
end

function AccountAPI:delete(account_id)
    Permissions.check("mail.write")
    local raw = ext.account_delete(account_id)
    local result = json.parse(raw)
    return result.success, result.message
end

function AccountAPI:verify(account_id, password)
    Permissions.check("mail.read")
    local raw = ext.account_verify(account_id, password)
    local result = json.parse(raw)
    return result.success, result.message
end

function AccountAPI:test_connection(account_id)
    Permissions.check("network")
    local raw = ext.account_test(account_id)
    local result = json.parse(raw)
    return result.success, result.message
end

function AccountAPI:sync(account_id)
    Permissions.check("network")
    local raw = ext.account_sync(account_id)
    local result = json.parse(raw)
    return result.success, result.message
end

function AccountAPI:get_status(account_id)
    Permissions.check("mail.read")
    local raw = ext.account_status(account_id)
    return json.parse(raw)
end

return AccountAPI
