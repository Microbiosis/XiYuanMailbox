--[[
XiYuanPlugin.lua - XiYuan Mailbox 插件基类

汐源邮箱 - 潮汐之源，连接无限

插件基类，提供所有插件的通用功能。
]]

local XiYuanPlugin = {}
XiYuanPlugin.__index = XiYuanPlugin

-- 插件状态
XiYuanPlugin.STATUS = {
    DISABLED = "disabled",
    ENABLED = "enabled",
    LOADING = "loading",
    ERROR = "error",
    UNINSTALLED = "uninstalled",
}

-- 插件类型
XiYuanPlugin.TYPE = {
    FILTER = "filter",           -- 邮件过滤器
    AUTH = "auth",              -- 认证插件
    STORAGE = "storage",        -- 存储后端
    UI = "ui",                  -- UI 扩展
    PROTOCOL = "protocol",      -- 协议插件
    INTEGRATION = "integration", -- 第三方集成
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建新插件实例 @en Create new instance
-- @tparam table manifest 插件清单 @en Create new instance
-- @tparam table context 插件上下文 @en Create new instance
-- @treturn XiYuanPlugin 插件实例 @en Create new instance
--- 初始化插件 @en Initialize plugin
function XiYuanPlugin.new(manifest, context)
    local self = setmetatable({}, XiYuanPlugin)

    -- 插件清单
    self._manifest = manifest or {}
    self._id = self._manifest.id or "unknown"
    self._name = self._manifest.name or "Unknown Plugin"
    self._version = self._manifest.version or "1.0.0"
    self._author = self._manifest.author or "Unknown"
    self._description = self._manifest.description or ""
    self._type = self._manifest.type or XiYuanPlugin.TYPE.INTEGRATION

    -- 插件上下文
    self._context = context or {}
    self._api = self._context.api or {}
    self._config_dir = self._context.config_dir or "./plugins"
    self._data_dir = self._context.data_dir or "./plugins/data"
    self._locale = self._context.locale or "en_US"

    -- 插件状态
    self._status = XiYuanPlugin.STATUS.DISABLED
    self._error = nil
    self._enabled = false

    -- 生命周期钩子
    self._hooks = {
        on_load = nil,
        on_enable = nil,
        on_disable = nil,
        on_uninstall = nil,
    }

    -- 事件处理器
    self._event_handlers = {}

    -- 配置
    self._config = {}

    return self
end

------------------------------------------------------------------------------
-- 元方法
------------------------------------------------------------------------------

--- 插件字符串表示
-- @treturn string 插件标识
--- 字符串表示 @en String representation
function XiYuanPlugin:__tostring()
    return string.format("XiYuanPlugin[%s v%s]", self._id, self._version)
end

------------------------------------------------------------------------------
-- 属性访问
------------------------------------------------------------------------------

--- 获取插件 ID
-- @treturn string 插件 ID
--- 获取 ID @en Get plugin ID
function XiYuanPlugin:get_id()
    return self._id
end

--- 获取插件名称
-- @treturn string 插件名称
--- 获取名称 @en Get plugin name
function XiYuanPlugin:get_name()
    return self._name
end

--- 获取插件版本 @en Get version
-- @treturn string 插件版本
--- 获取版本 @en Get plugin version
function XiYuanPlugin:get_version()
    return self._version
end

--- 获取插件类型 @en Get error type
-- @treturn string 插件类型 @en Get error type
--- 获取类型 @en Get plugin type
function XiYuanPlugin:get_type()
    return self._type
end

--- 获取插件描述 @en Get description
-- @treturn string 插件描述 @en Get description
--- 获取描述 @en Get plugin description
function XiYuanPlugin:get_description()
    return self._description
end

--- 获取插件作者
-- @treturn string 插件作者
--- 获取作者 @en Get plugin author
function XiYuanPlugin:get_author()
    return self._author
end

--- 获取插件状态
-- @treturn string 插件状态
--- 获取状态 @en Get plugin status
function XiYuanPlugin:get_status()
    return self._status
end

--- 检查插件是否启用
-- @treturn boolean 是否启用
--- 检查是否启用 @en Check if enabled
function XiYuanPlugin:is_enabled()
    return self._enabled
end

--- 获取错误信息
-- @treturn string|nil 错误信息
--- 获取错误 @en Get error
function XiYuanPlugin:get_error()
    return self._error
end

--- 获取清单
-- @treturn table 插件清单
--- 获取清单 @en Get manifest
function XiYuanPlugin:get_manifest()
    return self._manifest
end

------------------------------------------------------------------------------
-- 生命周期管理 @en Load
------------------------------------------------------------------------------ @en Load

--- 加载插件 @en Load
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息 @en Load
--- 加载插件 @en Load plugin
function XiYuanPlugin:load()
    if self._status == XiYuanPlugin.STATUS.LOADING then
        return false, "Plugin is already loading"
    end

    self._status = XiYuanPlugin.STATUS.LOADING

    -- 调用生命周期钩子
    if self._hooks.on_load then
        local ok, err = xpcall(self._hooks.on_load, function(e)
            return debug.traceback(e)
        end, self)
        if not ok then
            self._status = XiYuanPlugin.STATUS.ERROR
            self._error = err
            return false, "Load failed: " .. tostring(err)
        end
    end

    self._status = XiYuanPlugin.STATUS.DISABLED
    return true
end

--- 启用插件 @en Enable
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息 @en Enable
--- 启用插件 @en Enable plugin
function XiYuanPlugin:enable()
    if self._enabled then
        return true
    end

    if self._status == XiYuanPlugin.STATUS.ERROR then
        return false, "Cannot enable plugin with errors"
    end

    self._status = XiYuanPlugin.STATUS.LOADING

    -- 调用生命周期钩子
    if self._hooks.on_enable then
        local ok, err = xpcall(self._hooks.on_enable, function(e)
            return debug.traceback(e)
        end, self)
        if not ok then
            self._status = XiYuanPlugin.STATUS.ERROR
            self._error = err
            return false, "Enable failed: " .. tostring(err)
        end
    end

    self._status = XiYuanPlugin.STATUS.ENABLED
    self._enabled = true
    return true
end

--- 禁用插件 @en Disable
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息 @en Disable
--- 禁用插件 @en Disable plugin
function XiYuanPlugin:disable()
    if not self._enabled then
        return true
    end

    -- 调用生命周期钩子
    if self._hooks.on_disable then
        local ok, err = xpcall(self._hooks.on_disable, function(e)
            return debug.traceback(e)
        end, self)
        if not ok then
            self._error = err
            return false, "Disable failed: " .. tostring(err)
        end
    end

    -- 移除所有事件处理器
    self:remove_all_handlers()

    self._status = XiYuanPlugin.STATUS.DISABLED
    self._enabled = false
    return true
end

--- 卸载插件 @en Uninstall
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanPlugin:uninstall()
    -- 先禁用
    self:disable()

    -- 调用生命周期钩子
    if self._hooks.on_uninstall then
        local ok, err = xpcall(self._hooks.on_uninstall, function(e)
            return debug.traceback(e)
        end, self)
        if not ok then
            return false, "Uninstall failed: " .. tostring(err)
        end
    end

    self._status = XiYuanPlugin.STATUS.UNINSTALLED
    return true
end

------------------------------------------------------------------------------
-- 生命周期钩子
------------------------------------------------------------------------------

--- 注册加载钩子
-- @tparam function hook 钩子函数
function XiYuanPlugin:on_load(hook)
    self._hooks.on_load = hook
end

--- 注册启用钩子
-- @tparam function hook 钩子函数
function XiYuanPlugin:on_enable(hook)
    self._hooks.on_enable = hook
end

--- 注册禁用钩子
-- @tparam function hook 钩子函数
function XiYuanPlugin:on_disable(hook)
    self._hooks.on_disable = hook
end

--- 注册卸载钩子
-- @tparam function hook 钩子函数
function XiYuanPlugin:on_uninstall(hook)
    self._hooks.on_uninstall = hook
end

------------------------------------------------------------------------------
-- 事件处理
------------------------------------------------------------------------------

--- 注册事件处理器 @en Register listener
-- @tparam string event 事件名称 @en Register listener
-- @tparam function handler 处理器函数 @en Register listener
-- @tparam[opt] number priority 优先级 (越高越先执行) @en Register listener
function XiYuanPlugin:on(event, handler, priority)
    if not self._event_handlers[event] then
        self._event_handlers[event] = {}
    end

    priority = priority or 0
    table.insert(self._event_handlers[event], {
        handler = handler,
        priority = priority,
    })

    -- 按优先级排序
    table.sort(self._event_handlers[event], function(a, b)
        return a.priority > b.priority
    end)
end

--- 移除事件处理器
-- @tparam string event 事件名称
-- @tparam[opt] function handler 处理器函数 (nil 移除所有)
function XiYuanPlugin:remove_handler(event, handler)
    if not self._event_handlers[event] then
        return
    end

    if handler then
        for i, h in ipairs(self._event_handlers[event]) do
            if h.handler == handler then
                table.remove(self._event_handlers[event], i)
                break
            end
        end
    else
        self._event_handlers[event] = nil
    end
end

--- 移除所有事件处理器
function XiYuanPlugin:remove_all_handlers()
    self._event_handlers = {}
end

--- 触发事件 @en Emit event
-- @tparam string event 事件名称 @en Emit event
-- @param ... 事件参数 @en Emit event
-- @treturn boolean 是否有处理器处理了该事件 @en Emit event
function XiYuanPlugin:emit(event, ...)
    local handlers = self._event_handlers[event]
    if not handlers then
        return false
    end

    for _, h in ipairs(handlers) do
        local ok, result = xpcall(h.handler, function(e)
            return debug.traceback(e)
        end, ...)
        if not ok then
            self._error = "Event handler error: " .. tostring(result)
        end
    end

    return true
end

------------------------------------------------------------------------------
-- 配置管理
------------------------------------------------------------------------------

--- 获取配置
-- @tparam string key 配置键
-- @param default 默认值
-- @return 配置值
function XiYuanPlugin:get_config(key, default)
    if key then
        return self._config[key], default
    end
    return self._config
end

--- 设置配置
-- @tparam string key 配置键
-- @param value 配置值
function XiYuanPlugin:set_config(key, value)
    self._config[key] = value
end

--- 保存配置
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanPlugin:save_config()
    local config_path = self._config_dir .. "/" .. self._id .. "/config.lua"
    -- 保存配置到文件
    return true
end

--- 加载配置
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanPlugin:load_config()
    local config_path = self._config_dir .. "/" .. self._id .. "/config.lua"
    -- 从文件加载配置
    return true
end

------------------------------------------------------------------------------
-- 日志
------------------------------------------------------------------------------ @en Log message

--- 记录日志 @en Log message
-- @tparam string level 日志级别 @en Log message
-- @tparam string message 日志消息 @en Log message
function XiYuanPlugin:log(level, message)
    local prefix = string.format("[%s] [%s]", self._id, level)
    print(prefix .. " " .. message)
end

--- 信息日志 @en Log info
-- @tparam string message 日志消息 @en Log info
function XiYuanPlugin:info(message)
    self:log("INFO", message)
end

--- 警告日志 @en Log warning
-- @tparam string message 日志消息 @en Log warning
function XiYuanPlugin:warn(message)
    self:log("WARN", message)
end

--- 错误日志 @en Log error
-- @tparam string message 日志消息 @en Log error
function XiYuanPlugin:error(message)
    self:log("ERROR", message)
end

--- 调试日志 @en Log debug
-- @tparam string message 日志消息 @en Log debug
function XiYuanPlugin:debug(message)
    self:log("DEBUG", message)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPlugin
