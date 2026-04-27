--[[
    Dashboard Configuration & Module Management
    仪表盘配置与模块管理
    Part of dashboard.lua split
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local _, logger = pcall(require, "xiyuan.core.logger")
if not logger then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
local DashboardConfig = {
    -- Default port / 默认端口
    default_port = 8080,
    -- Default host / 默认主机
    default_host = "0.0.0.0",
    -- API prefix / API前缀
    api_prefix = "/api/v1",
    -- Enable CORS / 启用CORS
    enable_cors = true,
    -- Enable authentication / 启用认证
    enable_auth = false,
    -- API key for authentication / API认证密钥
    api_key = nil
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis"
}
-- Current configuration / 当前配置
local config = {
    port = DashboardConfig.default_port,
    host = DashboardConfig.default_host,
    api_prefix = DashboardConfig.api_prefix,
    enable_cors = DashboardConfig.enable_cors,
    enable_auth = DashboardConfig.enable_auth,
    api_key = DashboardConfig.api_key
}
-- Internal state / 内部状态
local state = {
    -- Is initialized / 是否已初始化
    initialized = false,
    -- Registered modules / 已注册模块
    modules = {},
    -- Server running / 服务器运行中
    server_running = false,
    -- Request statistics / 请求统计
    request_stats = {
        total_requests = 0,
        successful_requests = 0,
        failed_requests = 0,
        requests_by_endpoint = {},
        requests_by_method = {},
        average_response_time = 0,
        total_response_time = 0
    },
    -- System start time / 系统启动时间
    start_time = nil,
    -- Registered custom handlers / 已注册的自定义处理程序
    custom_handlers = {}
}
-- ============================================================================
-- Module Registration / 模块注册
-- ============================================================================
--[[
    Register a module for monitoring
    注册监控模块
    @param module_name string Module name / 模块名称
    @param module table Module instance / 模块实例
    @param options table Optional configuration / 可选配置
        - priority: number Display priority / 显示优先级
        - icon: string Icon name / 图标名称
        - category: string Category name / 类别名称
]]
function _M.register_module(module_name, module, options)
    options = options or {}

    state.modules[module_name] = {
        module = module,
        name = module_name,
        priority = options.priority or 100,
        icon = options.icon or "cog",
        category = options.category or "General",
        enabled = true
    }

    logger.info(string.format(
        "[DASHBOARD] Registered module: %s (category: %s)",
        module_name, options.category or "General"
    ))
end
--[[
    Unregister a module
    注销模块
    @param module_name string Module name / 模块名称
    @return boolean Success / 是否成功
]]
function _M.unregister_module(module_name)
    if state.modules[module_name] then
        state.modules[module_name] = nil
        logger.info(string.format("[DASHBOARD] Unregistered module: %s", module_name))
        return true
    end
    return false
end
--[[
    Get registered modules
    获取已注册的模块
    @return table Registered modules / 已注册的模块
]]
function _M.get_modules()
    local result = {}
    for name, info in pairs(state.modules) do
        table.insert(result, {
            name = name,
            category = info.category,
            priority = info.priority,
            icon = info.icon,
            enabled = info.enabled
        })
    end
    table.sort(result, function(a, b)
        return a.priority < b.priority
    end)
    return result
end
-- ============================================================================
-- Configuration Management / 配置管理
-- ============================================================================
--[[
    Initialize dashboard module
    初始化仪表盘模块
    @param user_config table Optional user configuration / 可选的用户配置
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function _M.init(user_config)
    -- Merge configuration / 合并配置
    for k, v in pairs(DashboardConfig) do
        config[k] = v
    end

    if user_config then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end

    -- Reset request stats / 重置请求统计
    state.request_stats = {
        total_requests = 0,
        successful_requests = 0,
        failed_requests = 0,
        requests_by_endpoint = {},
        requests_by_method = {},
        average_response_time = 0,
        total_response_time = 0
    }

    state.start_time = os.time()
    state.initialized = true

    logger.info("[DASHBOARD] Dashboard initialized on " .. config.host .. ":" .. config.port)
    return true
end
--[[
    Configure dashboard
    配置仪表盘
    @param new_config table New configuration / 新配置
]]
function _M.set_config(new_config)
    for k, v in pairs(new_config) do
        if k == "api_key" then
            config.enable_auth = true
        end
        config[k] = v
    end
    logger.info("[DASHBOARD] Configuration updated")
end
--[[
    Get current configuration
    获取当前配置
    @return table Current configuration / 当前配置
]]
function _M.get_config()
    return config
end
--[[
    Get request statistics
    获取请求统计
    @return table Request statistics / 请求统计
]]
function _M.get_stats()
    return state.request_stats
end
--[[
    Get dashboard status
    获取仪表盘状态
    @return table Dashboard status / 仪表盘状态
]]
function _M.get_status()
    return {
        initialized = state.initialized,
        server_running = state.server_running,
        modules_count = #_M.get_modules(),
        uptime = state.start_time and (os.time() - state.start_time) or 0,
        request_stats = state.request_stats
    }
end
-- ============================================================================
-- Cleanup / 清理
-- ============================================================================
--[[
    Shutdown dashboard module
    关闭仪表盘模块
]]
function _M.shutdown()
    state.server_running = false
    state.initialized = false
    logger.info("[DASHBOARD] Dashboard shutdown")
end
-- ============================================================================
-- Expose internals for other dashboard modules
-- 暴露内部状态供其他仪表盘子模块使用
-- ============================================================================
return {
    _M = _M,
    config = config,
    state = state,
    DashboardConfig = DashboardConfig
}
