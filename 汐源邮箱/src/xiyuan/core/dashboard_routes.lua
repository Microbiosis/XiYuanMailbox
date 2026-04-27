--[[
    Dashboard Routes & Request Handlers
    仪表盘路由与请求处理
    Part of dashboard.lua split
]]
-- ============================================================================
-- Route Handlers / 路由处理函数
-- ============================================================================
--[[
    Handler: Health check endpoint
    处理器：健康检查端点
    @return string Response body / 响应体
]]
local function handle_health()
    return '{"status": "healthy", "timestamp": ' .. os.time() .. '}'
end
--[[
    Handler: Dashboard index endpoint
    处理器：仪表盘首页端点
    @param state table Internal state / 内部状态
    @param render_json function JSON renderer / JSON渲染器
    @return string Response body / 响应体
]]
local function handle_dashboard(state, render_json, collect_all_data)
    local data = collect_all_data(state)
    return render_json(data)
end
--[[
    Handler: Summary statistics endpoint
    处理器：摘要统计端点
    @param state table Internal state / 内部状态
    @param render_json function JSON renderer / JSON渲染器
    @param get_summary_stats function Stats collector / 统计收集器
    @return string Response body / 响应体
]]
local function handle_summary(state, render_json, get_summary_stats)
    local summary = get_summary_stats(state)
    local data = {
        summary = summary,
        request_stats = {
            total_requests = state.request_stats.total_requests,
            successful_requests = state.request_stats.successful_requests,
            failed_requests = state.request_stats.failed_requests,
            average_response_time = state.request_stats.average_response_time
        },
        uptime = state.start_time and (os.time() - state.start_time) or 0,
        timestamp = os.time()
    }
    return render_json(data)
end
--[[
    Handler: List all modules endpoint
    处理器：模块列表端点
    @param get_modules function Get modules / 获取模块
    @param render_json function JSON renderer / JSON渲染器
    @return string Response body / 响应体
]]
local function handle_modules_list(get_modules, render_json)
    return render_json(get_modules())
end
--[[
    Handler: Get single module details endpoint
    处理器：单个模块详情端点
    @param module_name string Module name / 模块名称
    @param state table Internal state / 内部状态
    @param render_json function JSON renderer / JSON渲染器
    @return number Status code / 状态码
    @return string Response body / 响应体
]]
local function handle_module_detail(module_name, state, render_json)
    local info = state.modules[module_name]
    if info and info.module then
        local stats_ok, result = pcall(function()
            if info.module.get_stats then
                return info.module.get_stats()
            elseif info.module.stats then
                return info.module.stats()
            end
            return {}
        end)
        if stats_ok then
            return 200, render_json({
                name = module_name,
                category = info.category,
                status = "ok",
                data = result
            })
        else
            return 500, '{"error": "Failed to get module data"}'
        end
    else
        return 404, '{"error": "Module not found"}'
    end
end
--[[
    Handler: Request statistics endpoint
    处理器：请求统计端点
    @param state table Internal state / 内部状态
    @param render_json function JSON renderer / JSON渲染器
    @return string Response body / 响应体
]]
local function handle_stats(state, render_json)
    return render_json(state.request_stats)
end
--[[
    Handler: Configuration endpoint
    处理器：配置端点
    @param config table Current configuration / 当前配置
    @param render_json function JSON renderer / JSON渲染器
    @return string Response body / 响应体
]]
local function handle_config(config, render_json)
    return render_json({
        port = config.port,
        host = config.host,
        api_prefix = config.api_prefix,
        enable_cors = config.enable_cors,
        enable_auth = config.enable_auth
    })
end
--[[
    Handler: Web UI endpoint
    处理器：Web界面端点
    @param get_html function Get HTML / 获取HTML
    @return string Response body / 响应体
]]
local function handle_ui(get_html)
    return get_html()
end
--[[
    Handler: Not found (404)
    处理器：未找到
    @return number Status code / 状态码
    @return string Response body / 响应体
]]
local function handle_not_found()
    return 404, '{"error": "Not found"}'
end
--[[
    Handler: Custom registered handlers
    处理器：自定义处理程序
    @param method string HTTP method / HTTP方法
    @param path string Request path / 请求路径
    @param headers table Request headers / 请求头
    @param body string Request body / 请求体
    @param state table Internal state / 内部状态
    @param render_json function JSON renderer / JSON渲染器
    @return number Status code / 状态码
    @return string Response body / 响应体
    @return boolean Whether handled / 是否已处理
]]
local function handle_custom(method, path, headers, body, state, render_json)
    for pattern, handler in pairs(state.custom_handlers) do
        if path:match(pattern) then
            local success, result = pcall(function()
                return handler(method, path, headers, body)
            end)
            if success and result then
                return 200, render_json(result), true
            end
        end
    end
    return 404, '{"error": "Not found"}', false
end
-- ============================================================================
-- Route Dispatcher / 路由分发器
-- ============================================================================
--[[
    Route definitions with their handlers (Lua 5.5 const)
    路由定义与处理器映射
]]
local function create_routes(_config, handlers)
    return {
        -- Health check / 健康检查
        { pattern = "/health", handler = function(path, prefix)
            if path == prefix .. "/health" or path == "/health" then
                return 200, handlers.handle_health()
            end
            return nil
        end },

        -- Dashboard data / 仪表盘数据
        { pattern = "/dashboard", handler = function(path, prefix)
            if path == prefix .. "/dashboard" or path == "/dashboard" then
                return 200, handlers.handle_dashboard()
            end
            return nil
        end },

        -- Summary statistics / 摘要统计
        { pattern = "/summary", handler = function(path, prefix)
            if path == prefix .. "/summary" or path == "/summary" then
                return 200, handlers.handle_summary()
            end
            return nil
        end },

        -- Modules list / 模块列表
        { pattern = "/modules", handler = function(path, prefix)
            if path == prefix .. "/modules" or path == "/modules" then
                return 200, handlers.handle_modules_list()
            end
            -- Module detail (with name parameter) / 模块详情（含名称参数）
            local module_name = path:match("^" .. prefix .. "/modules/([^/]+)$")
            if module_name then
                return handlers.handle_module_detail(module_name)
            end
            return nil
        end },

        -- Request statistics / 请求统计
        { pattern = "/stats", handler = function(path, prefix)
            if path == prefix .. "/stats" or path == "/stats" then
                return 200, handlers.handle_stats()
            end
            return nil
        end },

        -- Configuration / 配置
        { pattern = "/config", handler = function(path, prefix)
            if path == prefix .. "/config" or path == "/config" then
                return 200, handlers.handle_config()
            end
            return nil
        end },

        -- Web UI / Web界面
        { pattern = "/ui", handler = function(path, prefix)
            if path == "/" or path == "/index.html" or path == prefix .. "/ui" then
                return 200, handlers.handle_ui()
            end
            return nil
        end },
    }
end
--[[
    Dispatch request to appropriate handler
    将请求分发到适当的处理器
    @param method string HTTP method / HTTP方法
    @param path string Request path / 请求路径
    @param headers table Request headers / 请求头
    @param body string Request body / 请求体
    @param config table Configuration / 配置
    @param state table Internal state / 内部状态
    @param handlers table Handler functions / 处理函数
    @return number Status code / 状态码
    @return string Response body / 响应体
]]
local function dispatch_request(method, path, headers, body, config, _state, handlers)
    local prefix = config.api_prefix

    -- Try each route / 尝试每个路由
    for _, route in ipairs(handlers.ROUTES) do
        local result = route.handler(path, prefix)
        if result then
            return result
        end
    end

    -- Try custom handlers / 尝试自定义处理程序
    local status, response, handled = handlers.handle_custom(method, path, headers, body)
    if handled then
        return status, response
    end

    -- Not found / 未找到
    return handlers.handle_not_found()
end
-- ============================================================================
-- Export functions and data
-- 导出函数和数据
-- ============================================================================
return {
    -- Handler functions
    handle_health = handle_health,
    handle_dashboard = handle_dashboard,
    handle_summary = handle_summary,
    handle_modules_list = handle_modules_list,
    handle_module_detail = handle_module_detail,
    handle_stats = handle_stats,
    handle_config = handle_config,
    handle_ui = handle_ui,
    handle_not_found = handle_not_found,
    handle_custom = handle_custom,
    -- Route creator
    create_routes = create_routes,
    -- Dispatcher
    dispatch_request = dispatch_request
}
