--[[
    Monitoring Dashboard Module
    监控仪表盘模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides HTTP API endpoints for system monitoring,
    status queries, and real-time statistics.
    提供系统监控的HTTP API端点、状态查询和实时统计。

    Split into sub-modules:
    - dashboard_config.lua  : 模块定义、配置、注册/注销
    - dashboard_data.lua   : 数据收集与统计函数
    - dashboard_routes.lua  : 路由定义与请求处理器
    - dashboard_web.lua    : Web UI、HTML模板与渲染
]]
-- ============================================================================
-- Load Sub-modules / 加载子模块
-- ============================================================================
local config_mod = require("xiyuan.core.dashboard_config")
local data_mod = require("xiyuan.core.dashboard_data")
local routes_mod = require("xiyuan.core.dashboard_routes")
local web_mod = require("xiyuan.core.dashboard_web")

-- Extract from config module
local _M = config_mod._M
local config = config_mod.config
local state = config_mod.state

-- Extract data functions
local collect_all_data = data_mod.collect_all_data
local get_summary_stats = data_mod.get_summary_stats

-- Extract web functions
local render_json = web_mod.render_json
local get_html = web_mod.get_html

-- ============================================================================
-- HTTP API Handlers / HTTP API处理程序
-- ============================================================================
--[[
    Handle HTTP request (Main entry point)
    处理HTTP请求（主入口）
    @param method string HTTP method / HTTP方法
    @param path string Request path / 请求路径
    @param headers table Request headers / 请求头
    @param body string Request body / 请求体
    @return number Status code / 状态码
    @return table Response headers / 响应头
    @return string Response body / 响应体
]]
function _M.handle_request(method, path, headers, body)
    -- Check initialization / 检查初始化状态
    if not state.initialized then
        return 500, {}, '{"error": "Dashboard not initialized"}'
    end

    -- Initialize response / 初始化响应
    local status_code = 200
    local response_body = ""

    -- Authentication check / 认证检查
    if config.enable_auth and config.api_key then
        local provided_key = headers["x-api-key"] or headers["Authorization"]
        if provided_key and provided_key:sub(1, 7) == "Bearer " then
            provided_key = provided_key:sub(8)
        end
        if provided_key ~= config.api_key then
            status_code = 401
            response_body = '{"error": "Unauthorized"}'
        end
    end

    -- Route handling / 路由处理
    if status_code == 200 then
        -- Create route handlers with injected dependencies
        local handlers = {
            handle_health = function() return routes_mod.handle_health() end,
            handle_dashboard = function() return routes_mod.handle_dashboard(state, render_json, collect_all_data) end,
            handle_summary = function() return routes_mod.handle_summary(state, render_json, get_summary_stats) end,
            handle_modules_list = function() return routes_mod.handle_modules_list(_M.get_modules, render_json) end,
            handle_module_detail = function(name) return routes_mod.handle_module_detail(name, state, render_json) end,
            handle_stats = function() return routes_mod.handle_stats(state, render_json) end,
            handle_config = function() return routes_mod.handle_config(config, render_json) end,
            handle_ui = function() return routes_mod.handle_ui(get_html) end,
            handle_not_found = function() return routes_mod.handle_not_found() end,
            handle_custom = function(m, p, h, b) return routes_mod.handle_custom(m, p, h, b, state, render_json) end,
        }
        handlers.ROUTES = routes_mod.create_routes(config, handlers)

        status_code, response_body = routes_mod.dispatch_request(method, path, headers, body, config, state, handlers)
    end

    return status_code, {}, response_body
end
--[[
    Register custom request handler
    注册自定义请求处理程序
    @param pattern string URL pattern (Lua pattern) / URL模式（Lua模式）
    @param handler function Handler function(method, path, headers, body) / 处理程序函数
]]
function _M.register_handler(pattern, handler)
    state.custom_handlers[pattern] = handler
end
--[[
    Render data as JSON
    将数据渲染为JSON
    @param data table Data to render / 要渲染的数据
    @return string JSON string / JSON字符串
]]
function _M.render_json(data)
    return render_json(data)
end
--[[
    Get dashboard HTML
    获取仪表盘HTML
    @return string HTML content / HTML内容
]]
function _M.get_html()
    return get_html()
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
