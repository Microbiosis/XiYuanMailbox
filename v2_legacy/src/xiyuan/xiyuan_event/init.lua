---
--- 汐源邮箱事件总线入口
--- 整合 emitter, listener, hook 模块
---

local xiyuan_event = {}

-- 加载子模块
local emitter = require("xiyuan.xiyuan_event.emitter")
local listener = require("xiyuan.xiyuan_event.listener")
local hook = require("xiyuan.xiyuan_event.hook")

-- 导出子模块
xiyuan_event.emitter = emitter
xiyuan_event.listener = listener
xiyuan_event.hook = hook

-- ============================================
-- 全局事件总线实例
-- ============================================

local global_emitter = emitter.new()

--- 获取全局事件总线
function xiyuan_event.get_global()
    return global_emitter
end

--- 创建新的事件发射器实例
function xiyuan_event.new()
    return emitter.new()
end

--- 设置全局事件总线
function xiyuan_event.set_global(em)
    global_emitter = em
end

-- ============================================
-- 全局事件发射器方法代理
-- ============================================

--- 绑定事件
function xiyuan_event.on(event, callback, options)
    return global_emitter:on(event, callback, options)
end

--- 一次性绑定
function xiyuan_event.once(event, callback, options)
    return global_emitter:once(event, callback, options)
end

--- 解绑事件
function xiyuan_event.off(event, callback)
    return global_emitter:off(event, callback)
end

--- 解绑所有事件
function xiyuan_event.off_all(event)
    return global_emitter:off_all(event)
end

--- 触发事件
function xiyuan_event.emit(event, data, options)
    return global_emitter:emit(event, data, options)
end

--- 异步触发事件
function xiyuan_event.emit_async(event, data, options)
    return global_emitter:emit_async(event, data, options)
end

--- 链式调用
function xiyuan_event.on_chain(event, callback)
    global_emitter:on(event, callback)
    return xiyuan_event
end

-- ============================================
-- 全局钩子方法代理
-- ============================================

--- 注册钩子
xiyuan_event.add_action = hook.on

--- 注册一次性钩子
xiyuan_event.add_action_once = hook.once

--- 执行钩子
xiyuan_event.do_action = hook.do_action

--- 注册过滤器
xiyuan_event.add_filter = hook.filter

--- 执行过滤器
xiyuan_event.apply_filters = hook.apply_filters

--- 移除钩子
xiyuan_event.remove_action = hook.off

--- 启用钩子
xiyuan_event.enable_hook = hook.enable

--- 禁用钩子
xiyuan_event.disable_hook = hook.disable

-- ============================================
-- 创建独立的事件总线
-- ============================================

--- 创建新的事件总线
function xiyuan_event.create(options)
    return emitter.new(options)
end

-- ============================================
-- 快捷方法
-- ============================================

--- 创建命名空间隔离的事件总线
function xiyuan_event.create_namespace(namespace)
    local ns_emitter = emitter.new({
        namespace = namespace,
    })

    -- 返回包装后的接口
    return {
        on = function(event, callback, options)
            return ns_emitter:on(namespace .. ":" .. event, callback, options)
        end,
        once = function(event, callback, options)
            return ns_emitter:once(namespace .. ":" .. event, callback, options)
        end,
        off = function(event, callback)
            return ns_emitter:off(namespace .. ":" .. event, callback)
        end,
        emit = function(event, data, options)
            return ns_emitter:emit(namespace .. ":" .. event, data, options)
        end,
        off_all = function()
            return ns_emitter:off_all()
        end,
        get_emitter = function()
            return ns_emitter
        end,
    }
end

-- ============================================
-- 预定义事件常量
-- ============================================

xiyuan_event.EVENTS = {
    -- 应用
    APP_START = "app:start",
    APP_READY = "app:ready",
    APP_STOP = "app:stop",
    APP_ERROR = "app:error",

    -- 配置
    CONFIG_LOAD = "config:load",
    CONFIG_CHANGE = "config:change",
    CONFIG_ERROR = "config:error",

    -- 账户
    ACCOUNT_ADD = "account:add",
    ACCOUNT_REMOVE = "account:remove",
    ACCOUNT_UPDATE = "account:update",
    ACCOUNT_LOGIN = "account:login",
    ACCOUNT_LOGOUT = "account:logout",
    ACCOUNT_SYNC_START = "account:sync_start",
    ACCOUNT_SYNC_COMPLETE = "account:sync_complete",
    ACCOUNT_SYNC_ERROR = "account:sync_error",

    -- 邮件
    MAIL_RECEIVE = "mail:receive",
    MAIL_SEND = "mail:send",
    MAIL_DELETE = "mail:delete",
    MAIL_MOVE = "mail:move",
    MAIL_COPY = "mail:copy",
    MAIL_READ = "mail:read",
    MAIL_UNREAD = "mail:unread",
    MAIL_FLAG = "mail:flag",
    MAIL_UNFLAG = "mail:unflag",
    MAIL_SAVE_DRAFT = "mail:save_draft",

    -- 文件夹
    FOLDER_CREATE = "folder:create",
    FOLDER_DELETE = "folder:delete",
    FOLDER_RENAME = "folder:rename",
    FOLDER_SELECT = "folder:select",
    FOLDER_CLOSE = "folder:close",

    -- 同步
    SYNC_START = "sync:start",
    SYNC_PROGRESS = "sync:progress",
    SYNC_COMPLETE = "sync:complete",
    SYNC_ERROR = "sync:error",
    SYNC_IDLE_START = "sync:idle_start",
    SYNC_IDLE_STOP = "sync:idle_stop",

    -- UI
    UI_INIT = "ui:init",
    UI_RENDER = "ui:render",
    UI_RESIZE = "ui:resize",
    UI_THEME_CHANGE = "ui:theme_change",

    -- 安全
    SECURITY_AUTH = "security:authenticate",
    SECURITY_LOCK = "security:lock",
    SECURITY_UNLOCK = "security:unlock",
}

-- ============================================
-- 统计信息
-- ============================================

--- 获取全局事件总线统计
function xiyuan_event.get_stats()
    return {
        emitter = global_emitter:get_stats(),
        listener = listener.get_stats(),
        hooks = {
            registered = hook.get_registered_hooks(),
            total_hooks = #hook.get_registered_hooks(),
        },
    }
end

--- 重置全局事件总线
function xiyuan_event.reset()
    global_emitter = emitter.new()
end

return xiyuan_event
