--[[
    GUI Plugin System / GUI 插件系统
    Plugin management with lifecycle hooks, events, and UI extensions
    支持生命周期钩子、事件订阅、UI扩展的插件管理系统

    Author: Microbiosis (明微)
    Version: 2.0.0  -- Refactored for simplicity
]]
local _M = {}
-- 引入基础模块 / Import core modules
--============================================
-- 插件状态 / Plugin Status
--============================================
_M.PluginStatus = {
    UNLOADED = "unloaded",
    LOADING = "loading",
    LOADED = "loaded",
    ACTIVE = "active",
    INACTIVE = "inactive",
    UNLOADING = "unloading",
    ERROR = "error",
}
--============================================
-- 内部状态 / Internal State
--============================================
local plugins = {}              -- pluginId -> pluginInfo
local pluginOrder = {}          -- load order / 加载顺序
local extensions = {}           -- extPointId -> { extensions }
local pluginData = {}           -- pluginId -> userData
-- 生命周期钩子 / Lifecycle hooks
local hooks = {
    "beforeAppStart", "afterAppStart",
    "beforeAppExit", "afterAppExit",
    "beforeThemeChange", "afterThemeChange",
}
local callbacks = {}
for _, h in ipairs(hooks) do callbacks[h] = {} end
--============================================
-- 工具函数 / Utilities
--============================================
--- 检查插件是否已注册
local function isRegistered(id) return plugins[id] ~= nil end
--- 移除数组元素
local function remove(arr, val)
    for i, v in ipairs(arr) do
        if v == val then table.remove(arr, i); return true end
    end
    return false
end
--============================================
-- 插件基础 API / Core Plugin API
--============================================
--- 注册插件 / Register plugin
function _M.registerPlugin(desc)
    if not desc or not desc.id then return false, "Missing plugin id" end
    if isRegistered(desc.id) then return false, "Plugin already registered" end

    -- 检查依赖 / Check dependencies
    if desc.dependencies then
        for _, dep in ipairs(desc.dependencies) do
            if not isRegistered(dep) then
                return false, "Missing dependency: " .. dep
            end
        end
    end

    -- 创建插件信息 / Create plugin info
    local info = {
        id = desc.id,
        name = desc.name or desc.id,
        version = desc.version or "1.0.0",
        description = desc.description or "",
        author = desc.author or "",
        onLoad = desc.onLoad,
        onUnload = desc.onUnload,
        onActivate = desc.onActivate,
        onDeactivate = desc.onDeactivate,
        contributions = desc.contributions or {},
        status = _M.PluginStatus.UNLOADED,
    }

    plugins[desc.id] = info
    table.insert(pluginOrder, desc.id)

    -- 注册贡献点 / Register contributions
    if desc.contributions then
        for extId, ext in pairs(desc.contributions) do
            extensions[extId] = extensions[extId] or {}
            table.insert(extensions[extId], {pluginId = desc.id, data = ext})
        end
    end

    return true
end
--- 注销插件 / Unregister plugin
function _M.unregisterPlugin(id)
    local p = plugins[id]
    if not p then return false end

    -- 停用 / Deactivate
    if p.status == _M.PluginStatus.ACTIVE then
        _M.deactivatePlugin(id)
    end

    -- 卸载 / Unload
    if p.status == _M.PluginStatus.LOADED then
        _M.unloadPlugin(id)
    end

    -- 清理贡献点 / Remove contributions
    for _, list in pairs(extensions) do
        for i = #list, 1, -1 do
            if list[i].pluginId == id then table.remove(list, i) end
        end
    end

    pluginData[id] = nil
    plugins[id] = nil
    remove(pluginOrder, id)

    return true
end
--- 获取插件 / Get plugin
function _M.getPlugin(id) return plugins[id] end
--- 获取所有插件 / Get all plugins
function _M.getAllPlugins()
    local result = {}
    for _, id in ipairs(pluginOrder) do
        result[#result + 1] = plugins[id]
    end
    return result
end
--- 检查插件是否已注册 / Check if registered
_M.isPluginRegistered = isRegistered
--============================================
-- 加载/卸载 / Load/Unload
--============================================
--- 加载插件 / Load plugin
function _M.loadPlugin(id)
    local p = plugins[id]
    if not p then return false, "Plugin not found" end
    if p.status ~= _M.PluginStatus.UNLOADED then
        return false, "Plugin not in unloaded state"
    end

    p.status = _M.PluginStatus.LOADING

    -- 执行 onLoad 钩子
    if p.onLoad then
        local ok, err = pcall(p.onLoad)
        if not ok then
            p.status = _M.PluginStatus.ERROR
            p.errorMessage = err
            return false, err
        end
    end

    p.status = _M.PluginStatus.LOADED
    p.loadTime = os.time()

    return true
end
--- 卸载插件 / Unload plugin
function _M.unloadPlugin(id)
    local p = plugins[id]
    if not p then return false end
    if p.status == _M.PluginStatus.ACTIVE then
        _M.deactivatePlugin(id)
    end

    if p.onUnload then
        pcall(p.onUnload)
    end

    p.status = _M.PluginStatus.UNLOADED
    return true
end
--============================================
-- 激活/停用 / Activate/Deactivate
--============================================
--- 激活插件 / Activate plugin
function _M.activatePlugin(id)
    local p = plugins[id]
    if not p then return false, "Plugin not found" end
    if p.status ~= _M.PluginStatus.LOADED then
        return false, "Plugin not loaded"
    end

    p.status = _M.PluginStatus.ACTIVE

    if p.onActivate then
        local ok, err = pcall(p.onActivate)
        if not ok then
            p.status = _M.PluginStatus.ERROR
            p.errorMessage = err
            return false, err
        end
    end

    p.activationTime = os.time()
    return true
end
--- 停用插件 / Deactivate plugin
function _M.deactivatePlugin(id)
    local p = plugins[id]
    if not p or p.status ~= _M.PluginStatus.ACTIVE then return false end

    if p.onDeactivate then
        pcall(p.onDeactivate)
    end

    p.status = _M.PluginStatus.INACTIVE
    return true
end
--============================================
-- 扩展点 / Extension Points
--============================================
--- 获取扩展 / Get extensions for point
function _M.getExtensions(pointId)
    return extensions[pointId] or {}
end
--- 获取已激活的扩展 / Get active extensions
function _M.getActiveExtensions(pointId)
    local result = {}
    local list = extensions[pointId]
    if list then
        for _, ext in ipairs(list) do
            if plugins[ext.pluginId] and
               plugins[ext.pluginId].status == _M.PluginStatus.ACTIVE then
                result[#result + 1] = ext.data
            end
        end
    end
    return result
end
--- 注册扩展贡献 / Register extension contribution
function _M._registerContributions(id, contributions)
    for extId, data in pairs(contributions) do
        extensions[extId] = extensions[extId] or {}
        table.insert(extensions[extId], {pluginId = id, data = data})
    end
end
--- 注销扩展贡献 / Unregister extension contribution
function _M._unregisterContributions(id)
    for _, list in pairs(extensions) do
        for i = #list, 1, -1 do
            if list[i].pluginId == id then table.remove(list, i) end
        end
    end
end
--============================================
-- 生命周期钩子 / Lifecycle Hooks
--============================================
--- 注册生命周期回调 / Register lifecycle callback
function _M.registerLifecycleHook(hookName, callback, pluginId)
    if not callbacks[hookName] then return false end
    callbacks[hookName][#callbacks[hookName] + 1] = {
        callback = callback,
        pluginId = pluginId,
    }
    return true
end
--- 触发生命周期钩子 / Trigger lifecycle hook
function _M.triggerLifecycleHook(hookName, ...)
    local list = callbacks[hookName]
    if not list then return end
    for _, entry in ipairs(list) do
        pcall(entry.callback, ...)
    end
end
--============================================
-- 批量操作 / Batch Operations
--============================================
--- 批量加载插件 / Batch load plugins
function _M.loadAllPlugins()
    local results = {}
    for _, id in ipairs(pluginOrder) do
        local ok, err = _M.loadPlugin(id)
        results[id] = ok and "loaded" or err
    end
    return results
end
--- 批量激活插件 / Batch activate plugins
function _M.activateAllPlugins()
    local results = {}
    for _, id in ipairs(pluginOrder) do
        local p = plugins[id]
        if p and p.status == _M.PluginStatus.LOADED then
            local ok, err = _M.activatePlugin(id)
            results[id] = ok and "active" or err
        end
    end
    return results
end
--- 停用所有插件 / Deactivate all plugins
function _M.deactivateAllPlugins()
    for _, id in ipairs(pluginOrder) do
        _M.deactivatePlugin(id)
    end
end
--- 卸载所有插件 / Unload all plugins
function _M.unloadAllPlugins()
    -- 逆序卸载
    for i = #pluginOrder, 1, -1 do
        _M.unloadPlugin(pluginOrder[i])
    end
end
--============================================
-- 插件数据存储 / Plugin Data Storage
--============================================
--- 获取插件数据 / Get plugin data
function _M.getPluginData(id) return pluginData[id] end
--- 设置插件数据 / Set plugin data
function _M.setPluginData(id, key, value)
    pluginData[id] = pluginData[id] or {}
    pluginData[id][key] = value
end
--- 获取插件统计数据 / Get plugin statistics
function _M.getStats()
    local stats = {
        total = #pluginOrder,
        byStatus = {},
    }
    for _, p in pairs(plugins) do
        stats.byStatus[p.status] = (stats.byStatus[p.status] or 0) + 1
    end
    return stats
end
return _M
