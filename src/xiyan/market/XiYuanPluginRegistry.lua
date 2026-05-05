--[[
XiYuanPluginRegistry.lua - XiYuan 本地插件注册表

汐源邮箱 - 潮汐之源，连接无限

本地插件注册表，管理已安装插件的元数据和状态。
]]

local setmetatable = setmetatable
local pairs = pairs
local type = type
local pcall = pcall
local ipairs = ipairs
local table = table
local string = string
local os = os
local io = io

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPluginRegistry - 本地插件注册表类
-- @type XiYuanPluginRegistry
local XiYuanPluginRegistry = {}
XiYuanPluginRegistry.__index = XiYuanPluginRegistry
XiYuanPluginRegistry.__name = "XiYuanPluginRegistry"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 注册表配置文件名
XiYuanPluginRegistry.CONFIG_FILE = "plugins.json"

--- 默认配置
XiYuanPluginRegistry.DEFAULT_CONFIG = {
    plugins_dir = "./plugins",           -- 插件目录
    data_dir = "./data/plugins",        -- 插件数据目录
    auto_enable = true,                  -- 自动启用新安装的插件
    load_order = "alphabetical",        -- 加载顺序
    max_plugins = 100,                  -- 最大插件数量
}

--- 插件状态
XiYuanPluginRegistry.STATUS = {
    UNKNOWN = "unknown",
    ENABLED = "enabled",
    DISABLED = "disabled",
    ERROR = "error",
    LOADING = "loading",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建插件注册表实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanPluginRegistry 注册表实例 @en Create new instance
--- 创建插件注册表 @en Create plugin registry
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanPluginRegistry 注册表 @en Registry
function XiYuanPluginRegistry.new(options)
    local self = setmetatable({}, XiYuanPluginRegistry)

    -- 配置
    self._config = {}
    for k, v in pairs(XiYuanPluginRegistry.DEFAULT_CONFIG) do
        self._config[k] = (options and options[k]) or v
    end

    -- 插件存储: id -> plugin_info
    self._plugins = {}

    -- 插件实例: id -> plugin_instance
    self._instances = {}

    -- 按类型索引: type -> [plugin_ids]
    self._by_type = {}

    -- 加载顺序
    self._load_order = {}

    -- 事件处理器
    self._event_handlers = {
        plugin_registered = {},
        plugin_unregistered = {},
        plugin_enabled = {},
        plugin_disabled = {},
        plugin_loaded = {},
        plugin_unloaded = {},
    }

    -- 加载已有插件
    self:_load_registry()

    return self
end

------------------------------------------------------------------------------
-- 基础方法
------------------------------------------------------------------------------

--- 获取注册表版本 @en Get version
-- @treturn string 版本号
--- 获取版本 @en Get registry version
-- @treturn string 版本号 @en Version
function XiYuanPluginRegistry:get_version()
    return "3.3.0"
end

--- 获取插件数量
-- @treturn integer 插件数量
--- 获取数量 @en Get plugin count
-- @treturn number 数量 @en Count
function XiYuanPluginRegistry:count()
    local count = 0
    for _ in pairs(self._plugins) do
        count = count + 1
    end
    return count
end

--- 获取所有插件
-- @treturn table 插件列表
--- 获取所有插件 @en Get all plugins
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginRegistry:get_all()
    local result = {}
    for _, plugin_id in ipairs(self._load_order) do
        local info = self._plugins[plugin_id]
        if info then
            table.insert(result, self:_create_plugin_info(info))
        end
    end
    return result
end

--- 获取插件信息 @en Get
-- @tparam string plugin_id 插件 ID @en Get
-- @treturn table, string 插件信息和错误信息 @en Get
--- 获取插件 @en Get plugin by ID
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn table|nil 插件信息 @en Plugin info
function XiYuanPluginRegistry:get(plugin_id)
    local info = self._plugins[plugin_id]
    if not info then
        return nil, "Plugin not found: " .. plugin_id
    end
    return self:_create_plugin_info(info), nil
end

--- 创建插件信息对象
-- @tparam table info 原始信息
-- @treturn table 插件信息对象
--- 创建插件信息 @en Create plugin info
-- @tparam table info 原始信息 @en Raw info
-- @treturn table 插件信息 @en Plugin info
function XiYuanPluginRegistry:_create_plugin_info(info)
    return {
        id = info.id,
        name = info.name,
        version = info.version,
        description = info.description,
        author = info.author,
        category = info.category,
        path = info.path,
        status = info.status,
        enabled = info.enabled,
        loaded = info.loaded,
        dependencies = info.dependencies or {},
        created_at = info.created_at,
        updated_at = info.updated_at,
    }
end

--- 检查插件是否存在 @en Has
-- @tparam string plugin_id 插件 ID @en Has
-- @treturn boolean 是否存在 @en Has
--- 检查插件 @en Check if plugin exists
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否存在 @en Exists
function XiYuanPluginRegistry:has(plugin_id)
    return self._plugins[plugin_id] ~= nil
end

--- 获取插件类型
-- @tparam string plugin_type 插件类型
-- @treturn table 插件列表
--- 按类型获取 @en Get plugins by type
-- @tparam string plugin_type 插件类型 @en Plugin type
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginRegistry:get_by_type(plugin_type)
    local ids = self._by_type[plugin_type] or {}
    local result = {}
    for _, id in ipairs(ids) do
        local info = self._plugins[id]
        if info then
            table.insert(result, self:_create_plugin_info(info))
        end
    end
    return result
end

--- 获取已启用的插件
-- @treturn table 插件列表
--- 获取已启用插件 @en Get enabled plugins
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginRegistry:get_enabled()
    local result = {}
    for _, plugin_id in ipairs(self._load_order) do
        local info = self._plugins[plugin_id]
        if info and info.enabled then
            table.insert(result, self:_create_plugin_info(info))
        end
    end
    return result
end

--- 获取已加载的插件
-- @treturn table 插件列表
--- 获取已加载插件 @en Get loaded plugins
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginRegistry:get_loaded()
    local result = {}
    for plugin_id, info in pairs(self._plugins) do
        if info.loaded then
            table.insert(result, self:_create_plugin_info(info))
        end
    end
    return result
end

------------------------------------------------------------------------------
-- 插件注册
------------------------------------------------------------------------------

--- 注册插件 @en Register
-- @tparam table plugin_info 插件信息
-- @treturn boolean, string 是否成功和错误信息
--- 注册插件 @en Register plugin
-- @tparam table plugin_info 插件信息 @en Plugin info
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:register(plugin_info)
    local plugin_id = plugin_info.id
    if not plugin_id then
        return false, "Plugin ID is required"
    end

    -- 检查是否已存在
    if self._plugins[plugin_id] then
        return false, "Plugin already registered: " .. plugin_id
    end

    -- 检查数量限制
    if self:count() >= self._config.max_plugins then
        return false, "Maximum plugin count reached"
    end

    -- 添加插件
    self._plugins[plugin_id] = {
        id = plugin_id,
        name = plugin_info.name or plugin_id,
        version = plugin_info.version or "1.0.0",
        description = plugin_info.description or "",
        author = plugin_info.author or "",
        category = plugin_info.category or "other",
        path = plugin_info.path,
        status = XiYuanPluginRegistry.STATUS.DISABLED,
        enabled = self._config.auto_enable,
        loaded = false,
        dependencies = plugin_info.dependencies or {},
        created_at = os.time(),
        updated_at = os.time(),
    }

    -- 更新类型索引
    local category = plugin_info.category or "other"
    if not self._by_type[category] then
        self._by_type[category] = {}
    end
    table.insert(self._by_type[category], plugin_id)

    -- 更新加载顺序
    table.insert(self._load_order, plugin_id)

    -- 触发事件
    self:_emit("plugin_registered", plugin_id)

    -- 保存注册表
    self:_save_registry()

    return true, nil
end

--- 注销插件
-- @tparam string plugin_id 插件 ID @en Unregister
-- @tparam boolean force 强制注销
-- @treturn boolean, string 是否成功和错误信息
--- 注销插件 @en Unregister plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam boolean force 强制注销 @en Force
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:unregister(plugin_id, force)
    force = force or false

    local info = self._plugins[plugin_id]
    if not info then
        return false, "Plugin not found: " .. plugin_id
    end

    -- 如果插件已加载，需要先卸载
    if info.loaded and not force then
        return false, "Plugin is loaded, unload first"
    end

    -- 卸载插件实例
    if self._instances[plugin_id] then
        self._instances[plugin_id] = nil
    end

    -- 从类型索引中移除
    local category = info.category
    if self._by_type[category] then
        for i, id in ipairs(self._by_type[category]) do
            if id == plugin_id then
                table.remove(self._by_type[category], i)
                break
            end
        end
    end

    -- 从加载顺序中移除
    for i, id in ipairs(self._load_order) do
        if id == plugin_id then
            table.remove(self._load_order, i)
            break
        end
    end

    -- 移除插件
    self._plugins[plugin_id] = nil

    -- 触发事件
    self:_emit("plugin_unregistered", plugin_id)

    -- 保存注册表
    self:_save_registry()

    return true, nil
end

--- 移除插件（alias for unregister） @en Remove
-- @tparam string plugin_id 插件 ID @en Remove
-- @tparam boolean force 强制移除 @en Remove
-- @treturn boolean, string 是否成功和错误信息 @en Remove
--- 移除插件 @en Remove plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam boolean force 强制移除 @en Force
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:remove(plugin_id, force)
    return self:unregister(plugin_id, force)
end

------------------------------------------------------------------------------
-- 插件启用/禁用
------------------------------------------------------------------------------ @en Enable

--- 启用插件 @en Enable
-- @tparam string plugin_id 插件 ID @en Enable
-- @treturn boolean, string 是否成功和错误信息 @en Enable
--- 启用插件 @en Enable plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:enable(plugin_id)
    local info = self._plugins[plugin_id]
    if not info then
        return false, "Plugin not found: " .. plugin_id
    end

    if info.enabled then
        return true, nil
    end

    -- 检查依赖
    local ok, err = self:_check_dependencies(plugin_id)
    if not ok then
        return false, "Dependency check failed: " .. err
    end

    info.enabled = true
    info.updated_at = os.time()

    -- 触发事件
    self:_emit("plugin_enabled", plugin_id)

    -- 保存注册表
    self:_save_registry()

    return true, nil
end

--- 禁用插件 @en Disable
-- @tparam string plugin_id 插件 ID @en Disable
-- @treturn boolean, string 是否成功和错误信息 @en Disable
--- 禁用插件 @en Disable plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:disable(plugin_id)
    local info = self._plugins[plugin_id]
    if not info then
        return false, "Plugin not found: " .. plugin_id
    end

    if not info.enabled then
        return true, nil
    end

    info.enabled = false
    info.updated_at = os.time()

    -- 如果插件已加载，需要卸载
    if info.loaded then
        self:unload(plugin_id)
    end

    -- 触发事件
    self:_emit("plugin_disabled", plugin_id)

    -- 保存注册表
    self:_save_registry()

    return true, nil
end

--- 设置插件启用状态
-- @tparam string plugin_id 插件 ID
-- @tparam boolean enabled 是否启用
-- @treturn boolean, string 是否成功和错误信息
--- 设置启用状态 @en Set plugin enabled state
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam boolean enabled 是否启用 @en Enabled
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:set_enabled(plugin_id, enabled)
    if enabled then
        return self:enable(plugin_id)
    else
        return self:disable(plugin_id)
    end
end

--- 检查依赖
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 是否满足和错误信息
--- 检查依赖 @en Check plugin dependencies
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否满足 @en Satisfied
function XiYuanPluginRegistry:_check_dependencies(plugin_id)
    local info = self._plugins[plugin_id]
    if not info or not info.dependencies then
        return true, nil
    end

    for _, dep_id in ipairs(info.dependencies) do
        local dep_info = self._plugins[dep_id]
        if not dep_info then
            return false, "Missing dependency: " .. dep_id
        end
        if not dep_info.enabled then
            return false, "Dependency not enabled: " .. dep_id
        end
    end

    return true, nil
end

------------------------------------------------------------------------------
-- 插件加载/卸载
------------------------------------------------------------------------------ @en Load

--- 加载插件 @en Load
-- @tparam string plugin_id 插件 ID @en Load
-- @treturn boolean, string 是否成功和错误信息 @en Load
--- 加载插件 @en Load plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:load(plugin_id)
    local info = self._plugins[plugin_id]
    if not info then
        return false, "Plugin not found: " .. plugin_id
    end

    if info.loaded then
        return true, nil
    end

    if not info.enabled then
        return false, "Plugin is disabled"
    end

    -- 设置加载状态
    info.status = XiYuanPluginRegistry.STATUS.LOADING

    -- 加载插件逻辑
    -- 实际实现需要加载 .lua 文件并创建实例
    local ok, err = self:_load_plugin_code(plugin_id)
    if not ok then
        info.status = XiYuanPluginRegistry.STATUS.ERROR
        return false, "Load failed: " .. err
    end

    info.loaded = true
    info.status = XiYuanPluginRegistry.STATUS.ENABLED
    info.updated_at = os.time()

    -- 触发事件
    self:_emit("plugin_loaded", plugin_id)

    return true, nil
end

--- 加载插件代码
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 是否成功和错误信息
--- 加载插件代码 @en Load plugin code
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:_load_plugin_code(plugin_id)
    local info = self._plugins[plugin_id]
    if not info or not info.path then
        return false, "Plugin path not set"
    end

    -- 从插件路径加载主模块
    local main_file = info.path .. "/" .. (info.main or "main.lua")
    local ok, module = pcall(require, main_file:gsub("%.lua$", ""):gsub("/", "."))
    if ok then
        info._module = module
        info.loaded = true
        return true, nil
    end
    return false, "Failed to load plugin module: " .. tostring(module)
end

--- 卸载插件 @en Unload
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 是否成功和错误信息
--- 卸载插件 @en Unload plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginRegistry:unload(plugin_id)
    local info = self._plugins[plugin_id]
    if not info then
        return false, "Plugin not found: " .. plugin_id
    end

    if not info.loaded then
        return true, nil
    end

    -- 触发清理
    local instance = self._instances[plugin_id]
    if instance and instance.cleanup then
        pcall(instance.cleanup, instance)
    end

    -- 移除实例
    self._instances[plugin_id] = nil

    info.loaded = false
    info.updated_at = os.time()

    -- 触发事件
    self:_emit("plugin_unloaded", plugin_id)

    return true, nil
end

--- 加载所有已启用的插件
-- @treturn boolean, string 是否成功和错误信息
--- 加载所有插件 @en Load all plugins
function XiYuanPluginRegistry:load_all()
    local errors = {}
    for _, plugin_id in ipairs(self._load_order) do
        local info = self._plugins[plugin_id]
        if info and info.enabled and not info.loaded then
            local ok, err = self:load(plugin_id)
            if not ok then
                table.insert(errors, plugin_id .. ": " .. err)
            end
        end
    end

    if #errors > 0 then
        return false, table.concat(errors, "; ")
    end

    return true, nil
end

--- 卸载所有插件
--- 卸载所有插件 @en Unload all plugins
function XiYuanPluginRegistry:unload_all()
    for plugin_id in pairs(self._plugins) do
        self:unload(plugin_id)
    end
end

------------------------------------------------------------------------------
-- 插件实例管理
------------------------------------------------------------------------------

--- 获取插件实例
-- @tparam string plugin_id 插件 ID
-- @treturn table|nil 插件实例
--- 获取插件实例 @en Get plugin instance
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn table|nil 插件实例 @en Plugin instance
function XiYuanPluginRegistry:get_instance(plugin_id)
    return self._instances[plugin_id]
end

--- 设置插件实例
-- @tparam string plugin_id 插件 ID
-- @tparam table instance 插件实例
--- 设置插件实例 @en Set plugin instance
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam table instance 插件实例 @en Plugin instance
function XiYuanPluginRegistry:set_instance(plugin_id, instance)
    self._instances[plugin_id] = instance
end

------------------------------------------------------------------------------
-- 持久化
------------------------------------------------------------------------------

--- 加载注册表
--- 加载注册表 @en Load registry from file
function XiYuanPluginRegistry:_load_registry()
    local config_path = self:_get_config_path()
    local file = io.open(config_path, "r")
    if not file then
        return
    end

    local content = file:read("*a")
    file:close()

    local ok, data = pcall(function()
        return require("cjson").decode(content)
    end)

    if not ok or not data then
        -- 尝试 JSON 解析
        ok, data = pcall(function()
            -- 简单解析
            return {}
        end)
    end

    if data and data.plugins then
        for plugin_id, info in pairs(data.plugins) do
            self._plugins[plugin_id] = info
            table.insert(self._load_order, plugin_id)

            local category = info.category or "other"
            if not self._by_type[category] then
                self._by_type[category] = {}
            end
            table.insert(self._by_type[category], plugin_id)
        end
    end
end

--- 保存注册表
--- 保存注册表 @en Save registry to file
function XiYuanPluginRegistry:_save_registry()
    local config_path = self:_get_config_path()

    -- 确保目录存在（跨平台）
    local dir = config_path:match("^(.+)/[^/]+$")
    if dir then
        local is_win = package.config:sub(1,1) == "\\"
        local cmd = is_win and ('mkdir "' .. dir .. '" 2>nul') or ("mkdir -p '" .. dir .. "' 2>/dev/null")
        local result = os.execute(cmd)
        if result ~= 0 and result ~= true then
            return false
        end
    end

    local data = {
        version = self:get_version(),
        updated_at = os.time(),
        plugins = self._plugins,
    }

    local file = io.open(config_path, "w")
    if not file then
        return
    end

    -- 简单序列化
    local lines = { "{" }
    lines[#lines + 1] = '  "version": "' .. data.version .. '",'
    lines[#lines + 1] = '  "updated_at": ' .. data.updated_at .. ','
    lines[#lines + 1] = '  "plugins": {'
    local first = true
    for plugin_id, info in pairs(data.plugins) do
        if not first then
            lines[#lines + 1] = ","
        end
        first = false
        lines[#lines + 1] = '    "' .. plugin_id .. '": {'
        lines[#lines + 1] = '      "id": "' .. (info.id or "") .. '",'
        lines[#lines + 1] = '      "name": "' .. (info.name or "") .. '",'
        lines[#lines + 1] = '      "version": "' .. (info.version or "") .. '",'
        lines[#lines + 1] = '      "enabled": ' .. tostring(info.enabled) .. ','
        lines[#lines + 1] = '      "loaded": ' .. tostring(info.loaded) .. ','
        lines[#lines + 1] = '      "category": "' .. (info.category or "") .. '"'
        lines[#lines + 1] = "    }"
    end
    lines[#lines + 1] = "  }"
    lines[#lines + 1] = "}"

    file:write(table.concat(lines, "\n"))
    file:close()
end

--- 获取配置文件路径
-- @treturn string 配置文件路径
--- 获取配置路径 @en Get config path
-- @treturn string 配置文件路径 @en Config path
function XiYuanPluginRegistry:_get_config_path()
    return self._config.data_dir .. "/" .. XiYuanPluginRegistry.CONFIG_FILE
end

------------------------------------------------------------------------------
-- 事件处理
------------------------------------------------------------------------------ @en Register listener

--- 注册事件处理器 @en Register listener
-- @tparam string event 事件名称 @en Register listener
-- @tparam function handler 事件处理器 @en Register listener
--- 注册事件 @en Register event handler
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler
function XiYuanPluginRegistry:on(event, handler)
    if self._event_handlers[event] then
        table.insert(self._event_handlers[event], handler)
    end
end

--- 移除事件处理器 @en Remove listener
-- @tparam string event 事件名称 @en Remove listener
-- @tparam function handler 事件处理器 @en Remove listener
--- 注销事件 @en Unregister event handler
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler
function XiYuanPluginRegistry:off(event, handler)
    if self._event_handlers[event] then
        for i, h in ipairs(self._event_handlers[event]) do
            if h == handler then
                table.remove(self._event_handlers[event], i)
                break
            end
        end
    end
end

--- 触发事件
-- @tparam string event 事件名称
-- @param ... 事件参数
--- 触发事件 @en Emit event
-- @tparam string event 事件名 @en Event name
-- @param ... 事件参数 @en Event arguments
function XiYuanPluginRegistry:_emit(event, ...)
    if self._event_handlers[event] then
        for _, handler in ipairs(self._event_handlers[event]) do
            pcall(handler, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 搜索
------------------------------------------------------------------------------

--- 搜索插件
-- @tparam string query 搜索关键词 @en Search
-- @tparam table options 搜索选项
-- @treturn table 匹配的插件列表
--- 搜索插件 @en Search plugins
-- @tparam string query 查询 @en Query
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanPluginRegistry:search(query, options)
    options = options or {}
    local match_case = options.match_case or false

    local result = {}
    query = match_case and query or query:lower()

    for _, info in pairs(self._plugins) do
        local name = match_case and info.name or info.name:lower()
        local desc = match_case and info.description or (info.description or ""):lower()

        if name:find(query, 1, true) or desc:find(query, 1, true) then
            table.insert(result, self:_create_plugin_info(info))
        end
    end

    return result
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPluginRegistry
