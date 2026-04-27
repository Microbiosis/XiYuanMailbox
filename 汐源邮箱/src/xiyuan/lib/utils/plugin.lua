--[[
    Plugin Management Module
    插件管理模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides plugin loading and management functionality
    提供插件加载和管理功能
]]
local _M = {}
-- Cross-platform module / 跨平台模块
local platform = require("xiyuan.lib.utils.platform")
-- LuaFileSystem module / LuaFileSystem 模块
local lfs_ok, _ = pcall(require, "lfs")
if not lfs_ok then
    lfs = nil
end
-- Security utilities module / 安全工具模块
local common = require("xiyuan.lib.utils.common")
local safe_loadfile = common.safe_loadfile
-- 已加载的插件
local plugins = {}
-- 插件配置
local plugin_config = {
    plugin_dir = "./plugins",
    auto_load = true
}
--[[
    插件类
]]
local Plugin = {}
Plugin.__index = Plugin
--[[
    创建新的插件
    @param name string 插件名称
    @param info table 插件信息
    @return table 插件对象
]]
function Plugin.new(name, info)
    local instance = setmetatable({}, Plugin)
    instance.name = name
    instance.version = info.version or "1.0.0"
    instance.author = info.author or "Unknown"
    instance.description = info.description or ""
    instance.dependencies = info.dependencies or {}
    instance.enabled = false
    instance.module = nil
    instance.hooks = {}
    return instance
end
--[[
    启用插件
    @return boolean 是否成功
]]
function Plugin.enable(self)
    if self.enabled then
        return true
    end

    -- 检查依赖
    for _, dep in ipairs(self.dependencies) do
        if not plugins[dep] or not plugins[dep].enabled then
            return false, "缺少依赖: " .. dep
        end
    end

    -- 调用启用钩子
    if self.module and self.module.on_enable then
        local success, err = pcall(self.module.on_enable)
        if not success then
            return false, err
        end
    end

    self.enabled = true
    return true
end
--[[
    禁用插件
]]
function Plugin.disable(self)
    if not self.enabled then
        return
    end

    -- 调用禁用钩子
    if self.module and self.module.on_disable then
        pcall(self.module.on_disable)
    end

    self.enabled = false
end
--[[
    调用插件钩子
    @param hook_name string 钩子名称
    @param ... 传递给钩子的参数
    @return any 钩子返回值
]]
function Plugin.call_hook(self, hook_name, ...)
    if not self.enabled then
        return nil
    end

    if self.module and self.module[hook_name] then
        return pcall(self.module[hook_name], ...)
    end

    return nil
end
--[[
    初始化插件系统
    @param config table 配置
]]
function _M.init(config)
    if config then
        for k, v in pairs(config) do
            plugin_config[k] = v
        end
    end

    -- 确保插件目录存在
    _M.ensure_plugin_dir()

    -- 自动加载插件
    if plugin_config.auto_load then
        _M.load_all()
    end
end
--[[
    确保插件目录存在
]]
function _M.ensure_plugin_dir()
    local dir = plugin_config.plugin_dir

    -- 创建目录（如果不存在）
    -- Use platform.mkdir for cross-platform directory creation
    -- 使用 platform.mkdir 进行跨平台目录创建
    platform.mkdir(dir)
end
--[[
    加载单个插件
    @param name string 插件名称
    @return boolean 是否成功
]]
function _M.load(name)
    if plugins[name] then
        return true
    end

    local sep = package.config:sub(1, 1)
    -- 尝试加载插件模块
    local ok, plugin_or_err = pcall(require, plugin_config.plugin_dir .. "." .. name)

    if not ok then
        -- 尝试从路径加载
        local path = plugin_config.plugin_dir .. sep .. name .. ".lua"
        ok, plugin_or_err = pcall(loadfile, path)

        if not ok then
            return false, plugin_or_err
        end
    end

    local plugin_info = plugin_or_err or {}
    local plugin = Plugin.new(name, plugin_info)

    -- 加载插件模块 (使用白名单安全验证)
    -- Load plugin module with whitelist protection
    -- @author Microbiosis (明微)
    if ok then
        local module_path = plugin_config.plugin_dir .. sep .. name .. ".lua"
        local chunk = safe_loadfile(module_path)
        if chunk then
            local exec_ok, module = pcall(chunk)
            if exec_ok and module then
                plugin.module = module
            end
        end
    end

    plugins[name] = plugin

    -- 自动启用
    local enable_ok = plugin:enable()
    -- luacheck: ignore 542
    if not enable_ok then
        -- 插件启用失败但继续运行，可记录日志
        -- logger:warn("plugin_enable_failed", {plugin = name})
    end

    return true
end
--[[
    卸载插件
    @param name string 插件名称
]]
function _M.unload(name)
    local plugin = plugins[name]
    if not plugin then
        return
    end

    plugin:disable()
    plugins[name] = nil
end
--[[
    加载所有插件
]]
function _M.load_all()

    -- Sanitize plugin directory / 清理插件目录
    local safe_plugin_dir = common.sanitize_path(plugin_config.plugin_dir)
    if not safe_plugin_dir or safe_plugin_dir == "" then
        return
    end

    -- List plugin files / 列出插件文件
    local plugin_files = platform.list_files(safe_plugin_dir)

    for _, full_path in ipairs(plugin_files) do
        local filename = full_path:match("([^/\\]+)$") or full_path
        if filename:match("%.lua$") and filename ~= "init.lua" then
            local name = filename:match("^(.+)%.lua$")
            if name then
                _M.load(name)
            end
        end
    end
end
--[[
    卸载所有插件
]]
function _M.unload_all()
    for name, _ in pairs(plugins) do
        _M.unload(name)
    end
end
--[[
    获取插件
    @param name string 插件名称
    @return table|nil 插件对象
]]
function _M.get(name)
    return plugins[name]
end
--[[
    获取所有插件
    @return table 插件列表
]]
function _M.get_all()
    return plugins
end
--[[
    调用所有插件的钩子
    @param hook_name string 钩子名称
    @param ... 传递给钩子的参数
    @return table 返回值列表
]]
function _M.call_hook(hook_name, ...)
    local results = {}

    for _, plugin in pairs(plugins) do
        if plugin.enabled then
            local result = plugin:call_hook(hook_name, ...)
            table.insert(results, {
                plugin = plugin.name,
                result = result
            })
        end
    end

    return results
end
--[[
    注册钩子
    @param plugin_name string 插件名称
    @param hook_name string 钩子名称
]]
function _M.register_hook(plugin_name, hook_name)
    local plugin = plugins[plugin_name]
    if plugin then
        plugin.hooks[hook_name] = true
    end
end
--[[
    检查插件是否已加载
    @param name string 插件名称
    @return boolean 是否已加载
]]
function _M.is_loaded(name)
    return plugins[name] ~= nil
end
--[[
    检查插件是否已启用
    @param name string 插件名称
    @return boolean 是否已启用
]]
function _M.is_enabled(name)
    local plugin = plugins[name]
    return plugin and plugin.enabled
end
return _M
