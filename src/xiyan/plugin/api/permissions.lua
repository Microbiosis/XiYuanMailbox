-- permissions.lua — 基于能力的权限管理 (ZCAPs)
--
-- 插件通过 _XIYUAN_PLUGIN_PERMISSIONS 获得授权。
-- API 调用前检查权限，无权限时抛出明确的错误信息。

local Permissions = {}

-- 从 _ENV 中读取当前插件的权限上下文
local function plugin_context()
    -- _XIYUAN_PLUGIN_ID 和 _XIYUAN_PLUGIN_PERMISSIONS 由 Rust 侧注入到沙箱 _ENV
    local id = rawget(_ENV, "_XIYUAN_PLUGIN_ID") or "unknown"
    local perms = rawget(_ENV, "_XIYUAN_PLUGIN_PERMISSIONS") or {}
    return id, perms
end

--- 检查当前插件是否拥有指定权限
function Permissions.check(permission)
    local id, perms = plugin_context()
    for _, p in ipairs(perms) do
        if p == permission then return true end
    end
    error(string.format("权限不足: 插件 '%s' 需要 '%s' 权限", id, permission), 2)
end

--- 尝试检查权限（不抛出错误）
function Permissions.has(permission)
    local _, perms = plugin_context()
    for _, p in ipairs(perms) do
        if p == permission then return true end
    end
    return false
end

--- 获取当前插件 ID
function Permissions.plugin_id()
    return (rawget(_ENV, "_XIYUAN_PLUGIN_ID") or "unknown")
end

--- 获取所有已授权权限
function Permissions.list()
    return rawget(_ENV, "_XIYUAN_PLUGIN_PERMISSIONS") or {}
end

return Permissions
