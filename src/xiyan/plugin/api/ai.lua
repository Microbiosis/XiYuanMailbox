-- ai.lua — AI API（权限检查 + ext.ai 转发）

local Permissions = require("xiyan.plugin.api.permissions")

local AiAPI = {}
AiAPI.__index = AiAPI

function AiAPI.new(plugin_id, sandbox)
    return setmetatable({ _plugin_id = plugin_id, _sandbox = sandbox }, AiAPI)
end

function AiAPI:ask(prompt, system, model)
    Permissions.check("network")
    Permissions.check("vault.read") -- AI 调用需要 API Key
    return ext.ai.ask(prompt, system, model)
end

function AiAPI:summarize(text)
    Permissions.check("network")
    Permissions.check("vault.read")
    return ext.ai.summarize(text)
end

function AiAPI:translate(text, target_lang)
    Permissions.check("network")
    Permissions.check("vault.read")
    return ext.ai.translate(text, target_lang)
end

function AiAPI:reply_draft(email)
    Permissions.check("network")
    Permissions.check("vault.read")
    return ext.ai.reply_draft(email)
end

function AiAPI:is_available()
    return ext.ai.is_available()
end

return AiAPI
