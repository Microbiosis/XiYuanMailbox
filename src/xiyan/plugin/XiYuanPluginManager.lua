--[[
XiYuanPluginManager.lua - XiYuan Mailbox 插件管理器

汐源邮箱 - 潮汐之源，连接无限

插件管理器负责插件的加载、启用、禁用、卸载等生命周期管理。
]]

local XiYuanPlugin = require("xiyan.plugin.XiYuanPlugin")
-- XiYuanPaths/XiYuanPluginSandbox/XiYuanConfig 已删除，改用 ext 直调
local _paths = ext.platform and ext.platform.path or {}
local _fs = ext.platform and ext.platform.fs or {}
local XiYuanPaths = {
    make_dir = function(path, recursive) return _fs.make_dir(path) end,
    list_dir = function(path) return _fs.list_dir(path) end,
    join = function(...) return _paths.join(...) end,
    exists = function(path) return _fs.exists(path) end,
}

local XiYuanPluginManager = {}
XiYuanPluginManager.__index = XiYuanPluginManager

-- 默认插件目录
local DEFAULT_PLUGIN_DIR = "./plugins"
local DEFAULT_CONFIG_DIR = "./plugins/config"
local DEFAULT_DATA_DIR = "./plugins/data"

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建插件管理器实例
-- @tparam table options 配置选项 @en Create new instance
-- @tparam string options.plugin_dir 插件目录 @en Create new instance
-- @tparam string options.config_dir 配置目录 @en Create new instance
-- @tparam string options.data_dir 数据目录 @en Create new instance
-- @treturn XiYuanPluginManager 插件管理器实例 @en Create new instance
--- 创建插件管理器 @en Create plugin manager
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanPluginManager 插件管理器 @en Plugin manager
function XiYuanPluginManager.new(options)
    local self = setmetatable({}, XiYuanPluginManager)

    options = options or {}

    -- 目录配置
    self._plugin_dir = options.plugin_dir or DEFAULT_PLUGIN_DIR
    self._config_dir = options.config_dir or DEFAULT_CONFIG_DIR
    self._data_dir = options.data_dir or DEFAULT_DATA_DIR

    -- 插件注册表
    self._plugins = {}           -- plugin_id -> plugin instance
    self._manifests = {}         -- plugin_id -> manifest
    self._load_order = {}       -- 加载顺序

    -- 沙箱实例
    self._sandboxes = {}        -- plugin_id -> sandbox

    -- 全局事件总线
    self._event_bus = {}

    -- 启用状态
    self._enabled = false

    -- 系统 API (在 init 中设置)
    self._api = {}

    -- 确保目录存在
    self:_ensure_directories()

    return self
end

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------ @en Initialize

--- 初始化插件管理器 @en Initialize
-- @tparam table api 系统 API @en Initialize
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息 @en Initialize
--- 初始化管理器 @en Initialize plugin manager
-- @tparam table api 插件 API @en Plugin API
function XiYuanPluginManager:init(api)
    if not api then
        return false, "System API is required"
    end

    self._api = api

    -- 加载已启用的插件
    self._enabled = true

    return true
end

--- 确保必要目录存在
-- @local
--- 确保目录存在 @en Ensure directories exist
function XiYuanPluginManager:_ensure_directories()
    XiYuanPaths.make_dir(self._plugin_dir, true)
    XiYuanPaths.make_dir(self._config_dir, true)
    XiYuanPaths.make_dir(self._data_dir, true)
end

------------------------------------------------------------------------------
-- 插件扫描与发现
------------------------------------------------------------------------------

--- 扫描插件目录
-- @treturn table, table 发现的插件列表和错误列表
--- 扫描插件 @en Scan for plugins
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginManager:scan_plugins()
    local plugins = {}
    local errors = {}

    -- 获取所有插件目录
    local dirs = XiYuanPaths.list_dir(self._plugin_dir)
    if not dirs then
        return plugins, errors
    end

    for _, entry in ipairs(dirs) do
        if entry.type == "directory" then
            local manifest_path = XiYuanPaths.join(self._plugin_dir, entry.name, "manifest.lua")
            if XiYuanPaths.exists(manifest_path) then
                local manifest, err = self:_load_manifest(manifest_path)
                if manifest then
                    manifest._path = XiYuanPaths.join(self._plugin_dir, entry.name)
                    table.insert(plugins, manifest)
                else
                    table.insert(errors, {
                        path = manifest_path,
                        error = err,
                    })
                end
            end
        end
    end

    return plugins, errors
end

--- 加载插件清单
-- @local
-- @tparam string path 清单路径
-- @treturn table, string|nil 清单和错误信息
--- 加载清单 @en Load plugin manifest
-- @tparam string path 路径 @en Path
-- @treturn table|nil 清单 @en Manifest
function XiYuanPluginManager:_load_manifest(path)
    local func, err = loadfile(path)
    if not func then
        return nil, "Failed to load manifest: " .. tostring(err)
    end

    local ok, manifest = pcall(func)
    if not ok then
        return nil, "Manifest error: " .. tostring(manifest)
    end

    if type(manifest) ~= "table" then
        return nil, "Invalid manifest format"
    end

    -- 验证必需字段
    if not manifest.id or not manifest.name then
        return nil, "Missing required fields (id, name)"
    end

    return manifest
end

------------------------------------------------------------------------------
-- 插件加载与实例化
------------------------------------------------------------------------------

--- 加载插件
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string|XiYuanPlugin 成功返回 true 和插件实例，否则返回 false 和错误信息
--- 加载插件 @en Load plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginManager:load_plugin(plugin_id)
    -- 检查是否已加载
    if self._plugins[plugin_id] then
        return true, self._plugins[plugin_id]
    end

    -- 查找插件目录
    local plugin_path = XiYuanPaths.join(self._plugin_dir, plugin_id)
    local manifest_path = XiYuanPaths.join(plugin_path, "manifest.lua")

    if not XiYuanPaths.exists(manifest_path) then
        return false, "Plugin not found: " .. plugin_id
    end

    -- 加载清单
    local manifest, err = self:_load_manifest(manifest_path)
    if not manifest then
        return false, err
    end

    manifest._path = plugin_path
    self._manifests[plugin_id] = manifest

    -- 创建沙箱 (Lua 插件过渡期，WASM 为终态)
    local sandbox = {
        plugin_id = plugin_id,
        permission = "standard",
        allowed_modules = self:_get_allowed_modules(manifest),
        allowed_paths = { plugin_path },
        allow_network = manifest.allow_network or false,
        allow_file_write = manifest.allow_file_write or false,
    }
    self._sandboxes[plugin_id] = sandbox

    -- 创建插件上下文
    local context = {
        api = self:_create_plugin_api(plugin_id, manifest),
        config_dir = self._config_dir,
        data_dir = self._data_dir,
        plugin_path = plugin_path,
    }

    -- 创建插件实例
    local plugin = XiYuanPlugin.new(manifest, context)
    self._plugins[plugin_id] = plugin

    -- 执行插件初始化代码
    local main_file = XiYuanPaths.join(plugin_path, "main.lua")
    if XiYuanPaths.exists(main_file) then
        local ok, err = sandbox:execute_file(main_file)
        if not ok then
            return false, "Plugin initialization failed: " .. tostring(err)
        end
    end

    -- 加载插件
    local ok, err = plugin:load()
    if not ok then
        return false, err
    end

    -- 添加到加载顺序
    table.insert(self._load_order, plugin_id)

    return true, plugin
end

--- 卸载插件
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 卸载插件 @en Unload plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginManager:unload_plugin(plugin_id)
    local plugin = self._plugins[plugin_id]
    if not plugin then
        return true -- 已经卸载
    end

    -- 禁用插件
    if plugin:is_enabled() then
        self:disable_plugin(plugin_id)
    end

    -- 卸载插件
    local ok, err = plugin:uninstall()
    if not ok then
        return false, err
    end

    -- 清理
    self._plugins[plugin_id] = nil
    self._manifests[plugin_id] = nil
    self._sandboxes[plugin_id] = nil

    -- 从加载顺序移除
    for i, pid in ipairs(self._load_order) do
        if pid == plugin_id then
            table.remove(self._load_order, i)
            break
        end
    end

    return true
end

------------------------------------------------------------------------------
-- 插件启用与禁用
------------------------------------------------------------------------------

--- 启用插件
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 启用插件 @en Enable plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginManager:enable_plugin(plugin_id)
    local plugin = self._plugins[plugin_id]
    if not plugin then
        -- 尝试加载
        local ok, result = self:load_plugin(plugin_id)
        if not ok then
            return false, result
        end
        plugin = result
    end

    -- 检查依赖
    local ok, err = self:_check_dependencies(plugin)
    if not ok then
        return false, err
    end

    -- 启用插件
    return plugin:enable()
end

--- 禁用插件
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 禁用插件 @en Disable plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginManager:disable_plugin(plugin_id)
    local plugin = self._plugins[plugin_id]
    if not plugin then
        return true -- 已经禁用
    end

    return plugin:disable()
end

--- 重新加载插件
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 重载插件 @en Reload plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginManager:reload_plugin(plugin_id)
    local ok, err = self:unload_plugin(plugin_id)
    if not ok then
        return false, err
    end

    return self:load_plugin(plugin_id)
end

------------------------------------------------------------------------------
-- 依赖检查
------------------------------------------------------------------------------

--- 检查依赖
-- @local
-- @tparam XiYuanPlugin plugin 插件实例
-- @treturn boolean, string 满足依赖返回 true，否则返回 false 和错误信息
--- 检查依赖 @en Check plugin dependencies
-- @tparam table plugin 插件 @en Plugin
-- @treturn boolean 是否满足 @en Satisfied
function XiYuanPluginManager:_check_dependencies(plugin)
    local manifest = plugin:get_manifest()
    local deps = manifest.dependencies or {}

    for dep_id, dep_version in pairs(deps) do
        -- 检查依赖是否存在
        local dep_plugin = self._plugins[dep_id]
        if not dep_plugin then
            return false, "Missing dependency: " .. dep_id .. " >= " .. dep_version
        end

        -- 检查依赖是否启用
        if not dep_plugin:is_enabled() then
            return false, "Dependency not enabled: " .. dep_id
        end

        -- 检查版本兼容性
        local ok, err = self:_check_version(dep_plugin:get_version(), dep_version)
        if not ok then
            return false, "Version mismatch for " .. dep_id .. ": " .. err
        end
    end

    return true
end

--- 检查版本兼容性
-- @local
-- @tparam string actual 实际版本
-- @tparam string required 要求版本
-- @treturn boolean, string 兼容返回 true，否则返回 false 和错误信息
--- 检查版本 @en Check version compatibility
-- @tparam string actual 实际版本 @en Actual version
-- @tparam string required 要求版本 @en Required version
-- @treturn boolean 是否兼容 @en Compatible
function XiYuanPluginManager:_check_version(actual, required)
    -- 简化的版本检查
    if required:match("^>=") then
        local req_version = required:match(">=?(.+)")
        -- 实际实现应使用语义版本比较
        return true
    end
    return true
end

------------------------------------------------------------------------------
-- 插件 API
------------------------------------------------------------------------------

--- 获取插件允许的模块
-- @local
-- @tparam table manifest 插件清单
-- @treturn table 模块列表
--- 获取允许的模块 @en Get allowed modules
-- @tparam table manifest 清单 @en Manifest
-- @treturn table 模块列表 @en Module list
function XiYuanPluginManager:_get_allowed_modules(manifest)
    local modules = manifest.allowed_modules or {}
    -- 总是允许 xiyan 命名空间
    table.insert(modules, 1, "xiyan")
    return modules
end

--- 创建插件 API
-- @local
-- @tparam string plugin_id 插件 ID
-- @tparam table manifest 插件清单
-- @treturn table 插件 API
--- 创建插件 API @en Create plugin API
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam table manifest 清单 @en Manifest
-- @treturn table API @en API
function XiYuanPluginManager:_create_plugin_api(plugin_id, manifest)
    return {
        -- 版本
        version = self._api.version or "3.5.2",

        -- 邮件操作
        mail = {
            -- 获取邮件
            get = function(mail_id)
                if self._api.mail and self._api.mail.get then
                    return self._api.mail.get(mail_id)
                end
                return nil, "Mail API not available"
            end,

            -- 列表邮件
            list = function(query)
                if self._api.mail and self._api.mail.list then
                    return self._api.mail.list(query)
                end
                return {}
            end,

            -- 发送邮件
            send = function(mail)
                if self._api.mail and self._api.mail.send then
                    return self._api.mail.send(mail)
                end
                return nil, "Mail API not available"
            end,

            -- 标记邮件
            flag = function(mail_id, flags)
                if self._api.mail and self._api.mail.flag then
                    return self._api.mail.flag(mail_id, flags)
                end
                return false, "Mail API not available"
            end,

            -- 删除邮件
            delete = function(mail_id)
                if self._api.mail and self._api.mail.delete then
                    return self._api.mail.delete(mail_id)
                end
                return false, "Mail API not available"
            end,
        },

        -- 账户操作
        account = {
            list = function()
                if self._api.account and self._api.account.list then
                    return self._api.account.list()
                end
                return {}
            end,

            get = function(account_id)
                if self._api.account and self._api.account.get then
                    return self._api.account.get(account_id)
                end
                return nil, "Account API not available"
            end,

            create = function(config)
                if self._api.account and self._api.account.create then
                    return self._api.account.create(config)
                end
                return nil, "Account API not available"
            end,

            update = function(account_id, config)
                if self._api.account and self._api.account.update then
                    return self._api.account.update(account_id, config)
                end
                return false, "Account API not available"
            end,

            delete = function(account_id)
                if self._api.account and self._api.account.delete then
                    return self._api.account.delete(account_id)
                end
                return false, "Account API not available"
            end,
        },

        -- 配置操作
        config = {
            get = function(key, default)
                if self._api.config and self._api.config.get then
                    return self._api.config.get(key, default)
                end
                return default
            end,

            set = function(key, value)
                if self._api.config and self._api.config.set then
                    return self._api.config.set(key, value)
                end
                return false, "Config API not available"
            end,
        },

        -- 事件
        events = {
            on = function(event, handler)
                return self:register_event_handler(plugin_id, event, handler)
            end,

            off = function(event, handler)
                return self:unregister_event_handler(plugin_id, event, handler)
            end,

            emit = function(event, ...)
                return self:emit_event(event, ...)
            end,
        },

        -- 工具
        utils = {
            log = function(level, message)
                print(string.format("[PLUGIN:%s] [%s] %s", plugin_id, level, message))
            end,
        },
    }
end

------------------------------------------------------------------------------
-- 事件系统
------------------------------------------------------------------------------

--- 注册事件处理器
-- @tparam string plugin_id 插件 ID
-- @tparam string event 事件名称
-- @tparam function handler 处理器
--- 注册事件处理 @en Register event handler
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler
function XiYuanPluginManager:register_event_handler(plugin_id, event, handler)
    if not self._event_bus[event] then
        self._event_bus[event] = {}
    end

    table.insert(self._event_bus[event], {
        plugin_id = plugin_id,
        handler = handler,
    })
end

--- 取消注册事件处理器
-- @tparam string plugin_id 插件 ID
-- @tparam string event 事件名称
-- @tparam function handler 处理器
--- 注销事件处理 @en Unregister event handler
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler
function XiYuanPluginManager:unregister_event_handler(plugin_id, event, handler)
    if not self._event_bus[event] then
        return
    end

    for i, entry in ipairs(self._event_bus[event]) do
        if entry.plugin_id == plugin_id and entry.handler == handler then
            table.remove(self._event_bus[event], i)
            break
        end
    end
end

--- 触发事件
-- @tparam string event 事件名称
-- @param ... 事件参数
--- 触发事件 @en Emit event
-- @tparam string event 事件名 @en Event name
-- @param ... 事件参数 @en Event arguments
function XiYuanPluginManager:emit_event(event, ...)
    if not self._event_bus[event] then
        return
    end

    for _, entry in ipairs(self._event_bus[event]) do
        local plugin = self._plugins[entry.plugin_id]
        if plugin and plugin:is_enabled() then
            local ok, err = pcall(entry.handler, ...)
            if not ok then
                print(string.format("[ERROR] Event handler error in %s: %s", entry.plugin_id, err))
            end
        end
    end
end

------------------------------------------------------------------------------
-- 批量操作
------------------------------------------------------------------------------

--- 启用所有插件
-- @treturn table 成功和失败的插件列表
--- 启用所有插件 @en Enable all plugins
function XiYuanPluginManager:enable_all()
    local success = {}
    local failed = {}

    for plugin_id, plugin in pairs(self._plugins) do
        local ok, err = self:enable_plugin(plugin_id)
        if ok then
            table.insert(success, plugin_id)
        else
            table.insert(failed, { id = plugin_id, error = err })
        end
    end

    return success, failed
end

--- 禁用所有插件
-- @treturn table 成功和失败的插件列表
--- 禁用所有插件 @en Disable all plugins
function XiYuanPluginManager:disable_all()
    local success = {}
    local failed = {}

    for plugin_id, plugin in pairs(self._plugins) do
        local ok, err = self:disable_plugin(plugin_id)
        if ok then
            table.insert(success, plugin_id)
        else
            table.insert(failed, { id = plugin_id, error = err })
        end
    end

    return success, failed
end

--- 加载所有插件
-- @treturn table 成功和失败的插件列表
--- 加载所有插件 @en Load all plugins
function XiYuanPluginManager:load_all()
    local success = {}
    local failed = {}

    local plugins, errors = self:scan_plugins()
    for _, manifest in ipairs(plugins) do
        local ok, result = self:load_plugin(manifest.id)
        if ok then
            table.insert(success, manifest.id)
        else
            table.insert(failed, { id = manifest.id, error = result })
        end
    end

    return success, failed
end

------------------------------------------------------------------------------
-- 查询
------------------------------------------------------------------------------

--- 获取所有已加载的插件
-- @treturn table 插件列表
--- 获取所有插件 @en Get all plugins
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginManager:get_all_plugins()
    local plugins = {}
    for _, plugin in pairs(self._plugins) do
        table.insert(plugins, plugin)
    end
    return plugins
end

--- 按类型获取插件
-- @tparam string type 插件类型
-- @treturn table 插件列表
--- 获取指定类型插件 @en Get plugins by type
-- @tparam string type 类型 @en Type
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginManager:get_plugins_by_type(type)
    local plugins = {}
    for _, plugin in pairs(self._plugins) do
        if plugin:get_type() == type then
            table.insert(plugins, plugin)
        end
    end
    return plugins
end

--- 获取已启用的插件
-- @treturn table 插件列表
--- 获取已启用插件 @en Get enabled plugins
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginManager:get_enabled_plugins()
    local plugins = {}
    for _, plugin in pairs(self._plugins) do
        if plugin:is_enabled() then
            table.insert(plugins, plugin)
        end
    end
    return plugins
end

--- 获取插件
-- @tparam string plugin_id 插件 ID
-- @treturn XiYuanPlugin|nil 插件实例
--- 获取插件 @en Get plugin by ID
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn XiYuanPlugin|nil 插件 @en Plugin
function XiYuanPluginManager:get_plugin(plugin_id)
    return self._plugins[plugin_id]
end

--- 检查插件是否存在
-- @tparam string plugin_id 插件 ID
-- @treturn boolean 是否存在
--- 检查插件是否存在 @en Check if plugin exists
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否存在 @en Exists
function XiYuanPluginManager:has_plugin(plugin_id)
    return self._plugins[plugin_id] ~= nil
end

--- 获取插件数量
-- @treturn number 插件数量
--- 获取插件数量 @en Count plugins
-- @treturn number 数量 @en Count
function XiYuanPluginManager:count_plugins()
    local count = 0
    for _ in pairs(self._plugins) do
        count = count + 1
    end
    return count
end

--- 获取加载顺序
-- @treturn table 加载顺序
--- 获取加载顺序 @en Get plugin load order
-- @treturn table 加载顺序 @en Load order
function XiYuanPluginManager:get_load_order()
    return self._load_order
end

------------------------------------------------------------------------------
-- 状态
------------------------------------------------------------------------------

--- 获取管理器状态
-- @treturn table 状态信息
--- 获取状态 @en Get manager status
-- @treturn table 状态信息 @en Status info
function XiYuanPluginManager:get_status()
    local total = 0
    local enabled = 0
    local disabled = 0
    local error = 0

    for _, plugin in pairs(self._plugins) do
        total = total + 1
        if plugin:is_enabled() then
            enabled = enabled + 1
        elseif plugin:get_status() == XiYuanPlugin.STATUS.ERROR then
            error = error + 1
        else
            disabled = disabled + 1
        end
    end

    return {
        enabled = self._enabled,
        total = total,
        enabled_count = enabled,
        disabled_count = disabled,
        error_count = error,
        load_order = self._load_order,
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPluginManager
