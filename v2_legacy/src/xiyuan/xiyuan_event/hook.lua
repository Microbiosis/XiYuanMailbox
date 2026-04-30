---
--- 汐源邮箱钩子系统
--- 生命周期钩子和插件钩子
---

local xiyuan_event_hook = {}

-- ============================================
-- 预定义生命周期钩子
-- ============================================

local LIFECYCLE_HOOKS = {
    -- 应用生命周期
    "app:start",
    "app:ready",
    "app:stop",
    "app:error",

    -- 配置生命周期
    "config:load",
    "config:validate",
    "config:change",
    "config:error",

    -- 账户生命周期
    "account:add",
    "account:remove",
    "account:update",
    "account:login",
    "account:logout",
    "account:sync_start",
    "account:sync_complete",
    "account:sync_error",

    -- 邮件生命周期
    "mail:receive",
    "mail:send",
    "mail:delete",
    "mail:move",
    "mail:copy",
    "mail:read",
    "mail:unread",
    "mail:flag",
    "mail:unflag",
    "mail:save_draft",
    "mail:delete_draft",

    -- 文件夹生命周期
    "folder:create",
    "folder:delete",
    "folder:rename",
    "folder:subscribe",
    "folder:unsubscribe",
    "folder:select",
    "folder:close",

    -- 同步生命周期
    "sync:start",
    "sync:progress",
    "sync:complete",
    "sync:error",
    "sync:idle_start",
    "sync:idle_stop",

    -- UI 生命周期
    "ui:init",
    "ui:render",
    "ui:resize",
    "ui:focus",
    "ui:blur",
    "ui:theme_change",
    "ui:language_change",

    -- 安全生命周期
    "security:authenticate",
    "security:authorize",
    "security:lock",
    "security:unlock",
    "security:password_change",
}

xiyuan_event_hook.LIFECYCLE_HOOKS = LIFECYCLE_HOOKS

-- ============================================
-- 钩子注册表
-- ============================================

local hook_registry = {}
local hook_callbacks = {}
local hook_filters = {}
local hook_before = {}
local hook_after = {}
local hook_enabled = {}

--- 初始化钩子
local function init_hook(name)
    if not hook_registry[name] then
        hook_registry[name] = true
        hook_callbacks[name] = {}
        hook_filters[name] = {}
        hook_before[name] = {}
        hook_after[name] = {}
        hook_enabled[name] = true
    end
end

-- ============================================
-- 钩子注册
-- ============================================

--- 注册钩子回调
function xiyuan_event_hook.on(name, callback, priority)
    init_hook(name)
    priority = priority or 10

    table.insert(hook_callbacks[name], {
        callback = callback,
        priority = priority,
        enabled = true,
    })

    -- 按优先级排序
    table.sort(hook_callbacks[name], function(a, b)
        return a.priority < b.priority
    end)

    return true
end

--- 注册一次性钩子
function xiyuan_event_hook.once(name, callback, priority)
    local wrapper
    wrapper = function(...)
        xiyuan_event_hook.off(name, wrapper)
        return callback(...)
    end
    return xiyuan_event_hook.on(name, wrapper, priority)
end

--- 注册前置钩子（在主回调之前执行）
function xiyuan_event_hook.before(name, callback, priority)
    init_hook(name)
    priority = priority or 10

    table.insert(hook_before[name], {
        callback = callback,
        priority = priority,
        enabled = true,
    })

    return true
end

--- 注册后置钩子（在主回调之后执行）
function xiyuan_event_hook.after(name, callback, priority)
    init_hook(name)
    priority = priority or 10

    table.insert(hook_after[name], {
        callback = callback,
        priority = priority,
        enabled = true,
    })

    return true
end

--- 注册过滤器（可以修改数据）
function xiyuan_event_hook.filter(name, callback, priority)
    init_hook(name)
    priority = priority or 10

    table.insert(hook_filters[name], {
        callback = callback,
        priority = priority,
        enabled = true,
    })

    return true
end

-- ============================================
-- 钩子注销
-- ============================================

--- 移除钩子回调
function xiyuan_event_hook.off(name, callback)
    if not hook_callbacks[name] then
        return false
    end

    for i, hook in ipairs(hook_callbacks[name]) do
        if hook.callback == callback then
            table.remove(hook_callbacks[name], i)
            return true
        end
    end

    return false
end

--- 移除所有钩子回调
function xiyuan_event_hook.off_all(name)
    if name then
        hook_callbacks[name] = {}
        hook_filters[name] = {}
        hook_before[name] = {}
        hook_after[name] = {}
    else
        hook_callbacks = {}
        hook_filters = {}
        hook_before = {}
        hook_after = {}
        hook_registry = {}
    end
    return true
end

-- ============================================
-- 钩子执行
-- ============================================

--- 执行钩子
function xiyuan_event_hook.do_action(name, ...)
    if not hook_enabled[name] then
        return
    end

    init_hook(name)

    local args = {...}
    local result

    -- 执行前置钩子
    for _, hook in ipairs(hook_before[name] or {}) do
        if hook.enabled then
            pcall(hook.callback, unpack(args))
        end
    end

    -- 执行主回调
    for _, hook in ipairs(hook_callbacks[name] or {}) do
        if hook.enabled then
            local ok, r = pcall(hook.callback, unpack(args))
            if ok then
                result = r
            end
        end
    end

    -- 执行后置钩子
    for _, hook in ipairs(hook_after[name] or {}) do
        if hook.enabled then
            pcall(hook.callback, unpack(args))
        end
    end

    return result
end

--- 执行过滤器
function xiyuan_event_hook.apply_filters(name, value, ...)
    if not hook_enabled[name] then
        return value
    end

    init_hook(name)

    local current_value = value
    local args = {...}

    -- 按优先级执行过滤器
    for _, hook in ipairs(hook_filters[name] or {}) do
        if hook.enabled then
            local ok, new_value = pcall(hook.callback, current_value, unpack(args))
            if ok then
                current_value = new_value
            end
        end
    end

    return current_value
end

-- ============================================
-- 钩子控制
-- ============================================

--- 启用钩子
function xiyuan_event_hook.enable(name)
    init_hook(name)
    hook_enabled[name] = true
    return true
end

--- 禁用钩子
function xiyuan_event_hook.disable(name)
    init_hook(name)
    hook_enabled[name] = false
    return true
end

--- 检查钩子是否启用
function xiyuan_event_hook.is_enabled(name)
    return hook_enabled[name] ~= false
end

-- ============================================
-- 钩子查询
-- ============================================

--- 获取已注册的钩子名称
function xiyuan_event_hook.get_registered_hooks()
    local names = {}
    for name, _ in pairs(hook_registry) do
        table.insert(names, name)
    end
    table.sort(names)
    return names
end

--- 获取钩子回调数量
function xiyuan_event_hook.get_hook_count(name)
    if not hook_callbacks[name] then
        return 0
    end
    return #hook_callbacks[name]
end

--- 检查钩子是否已注册
function xiyuan_event_hook.is_registered(name)
    return hook_registry[name] ~= nil
end

-- ============================================
-- 生命周期钩子快捷方法
-- ============================================

--- 应用启动
function xiyuan_event_hook.on_app_start(callback)
    return xiyuan_event_hook.on("app:start", callback)
end

--- 应用就绪
function xiyuan_event_hook.on_app_ready(callback)
    return xiyuan_event_hook.on("app:ready", callback)
end

--- 应用停止
function xiyuan_event_hook.on_app_stop(callback)
    return xiyuan_event_hook.on("app:stop", callback)
end

--- 配置加载
function xiyuan_event_hook.on_config_load(callback)
    return xiyuan_event_hook.on("config:load", callback)
end

--- 账户登录
function xiyuan_event_hook.on_account_login(callback)
    return xiyuan_event_hook.on("account:login", callback)
end

--- 邮件接收
function xiyuan_event_hook.on_mail_receive(callback)
    return xiyuan_event_hook.on("mail:receive", callback)
end

--- 邮件发送
function xiyuan_event_hook.on_mail_send(callback)
    return xiyuan_event_hook.on("mail:send", callback)
end

return xiyuan_event_hook
