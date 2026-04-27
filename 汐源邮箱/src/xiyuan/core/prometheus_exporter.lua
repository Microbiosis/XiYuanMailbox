--[[
    Prometheus Metrics Exporter Module
    Prometheus指标导出模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides standard Prometheus text format metrics export,
    metric registry, HTTP /metrics endpoint, and custom metrics support.
    提供标准Prometheus文本格式指标导出、指标注册表、HTTP /metrics端点
    和自定义指标支持。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Error codes module / 错误码模块
local ok, logger = pcall(require, "xiyuan.core.logger")
if not ok then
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
-- Metric types / 指标类型
local MetricType = {
    COUNTER = "counter",           -- Counter - only increases / 计数器 - 只增不减
    GAUGE = "gauge",               -- Gauge - can go up or down / 仪表 - 可增可减
    HISTOGRAM = "histogram",       -- Histogram - distribution / 直方图 - 分布
    SUMMARY = "summary"            -- Summary - quantiles / 摘要 - 分位数
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    MetricType = MetricType
}
-- Current configuration / 当前配置
local config = {
    -- Metrics endpoint path / 指标端点路径
    endpoint = "/metrics",
    -- Include default metrics / 包含默认指标
    include_defaults = true,
    -- Default labels applied to all metrics / 应用于所有指标的默认标签
    default_labels = {},
    -- Enable HTTP server / 启用HTTP服务器
    enable_http = true,
    -- HTTP server port / HTTP服务器端口
    http_port = 9090
}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local state = {
    -- Is initialized / 是否已初始化
    initialized = false,
    -- Metric registry: name -> metric definition / 指标注册表：名称 -> 指标定义
    registry = {},
    -- Metric values: name -> current value / 指标值：名称 -> 当前值
    values = {},
    -- Histogram buckets / 直方图桶
    histograms = {},
    -- Counters for metrics / 指标计数器
    counter_info = {},
    -- Start time for uptime calculation / 运行时间计算的开始时间
    start_time = os.time()
}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Sanitize metric name for Prometheus
    清理Prometheus指标名称
    @param name string Original name / 原始名称
    @return string Sanitized name / 清理后的名称
]]
local function sanitize_name(name)
    return name:gsub("[^a-zA-Z0-9_]", "_")
end
-- ============================================================================
-- Metric Definition Functions / 指标定义函数
-- ============================================================================
--[[
    Register a new metric
    注册新指标
    @param name string Metric name / 指标名称
    @param metric_type string Metric type / 指标类型
    @param help string Help text / 帮助文本
    @param labels table Optional label names / 可选的标签名称
    @param options table Optional configuration / 可选配置
    @return boolean Success / 是否成功
]]
function _M.register(name, metric_type, help, labels, options)
    options = options or {}
    name = sanitize_name(name)

    if state.registry[name] then
        logger.warn("[PROM] Metric already registered: " .. name)
        return false
    end

    state.registry[name] = {
        name = name,
        type = metric_type,
        help = help or "",
        label_names = labels or {},
        description = options.description,
        unit = options.unit,
        buckets = options.buckets or {0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10}
    }

    -- Initialize value storage / 初始化值存储
    state.values[name] = {}
    if metric_type == MetricType.HISTOGRAM then
        state.histograms[name] = {
            count = 0,
            sum = 0,
            buckets = {}
        }
        for _, bucket in ipairs(state.registry[name].buckets) do
            state.histograms[name].buckets[bucket] = 0
        end
    end

    logger.debug("[PROM] Registered metric: " .. name .. " (" .. metric_type .. ")")
    return true
end
--[[
    Unregister a metric
    注销指标
    @param name string Metric name / 指标名称
    @return boolean Success / 是否成功
]]
function _M.unregister(name)
    name = sanitize_name(name)

    if not state.registry[name] then
        return false
    end

    state.registry[name] = nil
    state.values[name] = nil
    state.histograms[name] = nil

    return true
end
-- ============================================================================
-- Metric Operations / 指标操作
-- ============================================================================
--[[
    Set a gauge value
    设置仪表值
    @param name string Metric name / 指标名称
    @param value number New value / 新值
    @param labels table Optional labels / 可选的标签
    @return boolean Success / 是否成功
]]
function _M.set(name, value, labels)
    name = sanitize_name(name)
    labels = labels or {}

    local metric = state.registry[name]
    if not metric then
        logger.warn("[PROM] Metric not found: " .. name)
        return false
    end

    if metric.type ~= MetricType.GAUGE then
        logger.warn("[PROM] Cannot set non-gauge metric: " .. name)
        return false
    end

    local key = _M.make_label_key(labels)
    state.values[name][key] = tonumber(value) or 0

    return true
end
--[[
    Increment a counter
    增加计数器
    @param name string Metric name / 指标名称
    @param value number Optional value to add / 可选的要添加的值
    @param labels table Optional labels / 可选的标签
    @return boolean Success / 是否成功
]]
function _M.inc(name, value, labels)
    name = sanitize_name(name)
    labels = labels or {}
    value = tonumber(value) or 1

    local metric = state.registry[name]
    if not metric then
        logger.warn("[PROM] Metric not found: " .. name)
        return false
    end

    if metric.type ~= MetricType.COUNTER then
        logger.warn("[PROM] Cannot inc non-counter metric: " .. name)
        return false
    end

    local key = _M.make_label_key(labels)
    if not state.values[name][key] then
        state.values[name][key] = 0
    end
    state.values[name][key] = state.values[name][key] + value

    return true
end
--[[
    Decrement a counter
    减少计数器
    @param name string Metric name / 指标名称
    @param value number Optional value to subtract / 可选的要减去的值
    @param labels table Optional labels / 可选的标签
    @return boolean Success / 是否成功
]]
function _M.dec(name, value, labels)
    name = sanitize_name(name)
    labels = labels or {}
    value = tonumber(value) or 1

    return _M.inc(name, -value, labels)
end
--[[
    Observe a value for histogram or summary
    观察直方图或摘要的值
    @param name string Metric name / 指标名称
    @param value number Value to observe / 要观察的值
    @param labels table Optional labels / 可选的标签
    @return boolean Success / 是否成功
]]
function _M.observe(name, value, _)
    name = sanitize_name(name)

    local metric = state.registry[name]
    if not metric then
        logger.warn("[PROM] Metric not found: " .. name)
        return false
    end

    if metric.type == MetricType.HISTOGRAM then

        -- Initialize if needed / 需要时初始化
        if not state.histograms[name] then
            state.histograms[name] = {
                count = 0,
                sum = 0,
                buckets = {}
            }
            for _, bucket in ipairs(metric.buckets) do
                state.histograms[name].buckets[bucket] = 0
            end
        end
        if not state.histograms[name].buckets then
            state.histograms[name].buckets = {}
            for _, bucket in ipairs(metric.buckets) do
                state.histograms[name].buckets[bucket] = 0
            end
        end

        state.histograms[name].count = (state.histograms[name].count or 0) + 1
        state.histograms[name].sum = (state.histograms[name].sum or 0) + value

        -- Update buckets / 更新桶
        for _, bucket in ipairs(metric.buckets) do
            if value <= bucket then
                state.histograms[name].buckets[bucket] = (state.histograms[name].buckets[bucket] or 0) + 1
            end
        end

    elseif metric.type == MetricType.SUMMARY then
        -- Summary implementation would track quantiles
        -- 摘要实现会跟踪分位数
        logger.debug("[PROM] Summary observation recorded: " .. name)
    else
        logger.warn("[PROM] Cannot observe non-histogram/summary metric: " .. name)
        return false
    end

    return true
end
-- ============================================================================
-- Label Key Functions / 标签键函数
-- ============================================================================
--[[
    Make a unique key from labels
    从标签生成唯一键
    @param labels table Labels table / 标签表
    @return string Key / 键
]]
function _M.make_label_key(labels)
    if not labels or next(labels) == nil then
        return "_empty"
    end

    local parts = {}
    for k, v in pairs(labels) do
        table.insert(parts, sanitize_name(k) .. "=" .. tostring(v))
    end
    table.sort(parts)
    return table.concat(parts, "|")
end
-- ============================================================================
-- Default Metrics / 默认指标
-- ============================================================================
--[[
    Register default metrics
    注册默认指标
]]
local function register_default_metrics()
    -- Process metrics / 进程指标
    _M.register("process_start_time_seconds", MetricType.GAUGE,
        "Start time of the process since unix epoch in seconds.")

    _M.register("process_cpu_seconds_total", MetricType.COUNTER,
        "Total user and system CPU time spent in seconds.")

    _M.register("process_virtual_memory_bytes", MetricType.GAUGE,
        "Virtual memory size in bytes.")

    _M.register("process_resident_memory_bytes", MetricType.GAUGE,
        "Resident memory size in bytes.")

    -- Runtime metrics / 运行时指标
    _M.register("xiyuan_uptime_seconds", MetricType.GAUGE,
        "Uptime of the Xiyuan email system in seconds.")

    _M.register("xiyuan_info", MetricType.GAUGE,
        "Information about the Xiyuan email system.",
        {"version", "author"})

    -- Connection pool metrics / 连接池指标
    _M.register("xiyuan_connections_active", MetricType.GAUGE,
        "Number of active connections.")

    _M.register("xiyuan_connections_idle", MetricType.GAUGE,
        "Number of idle connections.")

    _M.register("xiyuan_connections_total", MetricType.COUNTER,
        "Total number of connections created.")

    -- Request metrics / 请求指标
    _M.register("xiyuan_requests_total", MetricType.COUNTER,
        "Total number of requests.",
        {"method", "endpoint", "status"})

    _M.register("xiyuan_request_duration_seconds", MetricType.HISTOGRAM,
        "HTTP request duration in seconds.",
        {"method", "endpoint"},
        {buckets = {0.001, 0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10}})

    -- Mail metrics / 邮件指标
    _M.register("xiyuan_mails_received_total", MetricType.COUNTER,
        "Total number of mails received.")

    _M.register("xiyuan_mails_sent_total", MetricType.COUNTER,
        "Total number of mails sent.")

    _M.register("xiyuan_mails_failed_total", MetricType.COUNTER,
        "Total number of failed mail operations.",
        {"reason"})

    _M.register("xiyuan_dlq_size", MetricType.GAUGE,
        "Current size of the dead letter queue.")

    _M.register("xiyuan_trash_size", MetricType.GAUGE,
        "Current size of the trash.")

    -- Circuit breaker metrics / 熔断器指标
    _M.register("xiyuan_circuit_breaker_state", MetricType.GAUGE,
        "Circuit breaker state (0=closed, 1=open, 2=half-open).",
        {"service"})

    _M.register("xiyuan_circuit_breaker_failures_total", MetricType.COUNTER,
        "Total number of circuit breaker failures.",
        {"service"})

    logger.info("[PROM] Default metrics registered")
end
--[[
    Update default metrics
    更新默认指标
]]
local function update_default_metrics()
    -- Update uptime / 更新运行时间
    if state.values["xiyuan_uptime_seconds"] then
        local key = "_empty"
        if state.values["xiyuan_uptime_seconds"][key] ~= nil then
            state.values["xiyuan_uptime_seconds"][key] = os.time() - state.start_time
        end
    end

    -- Update process info if available / 如果可用则更新进程信息
    pcall(function()
        -- This would typically read from /proc or similar
        -- 这通常会从/proc或类似地方读取
    end)
end
-- ============================================================================
-- Output Generation / 输出生成
-- ============================================================================
--[[
    Generate Prometheus text format output
    生成Prometheus文本格式输出
    @return string Prometheus formatted output / Prometheus格式的输出
]]
function _M.output()
    local lines = {}

    -- Update default metrics / 更新默认指标
    if config.include_defaults then
        update_default_metrics()
    end

    -- Add help and type for each metric / 为每个指标添加帮助和类型
    for name, metric in pairs(state.registry) do
        -- HELP line / HELP行
        if metric.help and metric.help ~= "" then
            table.insert(lines, "# HELP " .. name .. " " .. metric.help)
        end

        -- TYPE line / TYPE行
        table.insert(lines, "# TYPE " .. name .. " " .. metric.type)

        -- Values / 值
        if metric.type == MetricType.HISTOGRAM then
            local hist = state.histograms[name] or {count = 0, sum = 0, buckets = {}}
            local cumulative = 0

            for _, bucket in ipairs(metric.buckets) do
                cumulative = cumulative + (hist.buckets[bucket] or 0)
                table.insert(lines, string.format("%s_bucket{le=\"%g\"} %d",
                    name, bucket, cumulative))
            end

            -- +Inf bucket / +Inf桶
            table.insert(lines, string.format("%s_bucket{le=\"+Inf\"} %d",
                name, hist.count or 0))
            table.insert(lines, string.format("%s_sum %g", name, hist.sum or 0))
            table.insert(lines, string.format("%s_count %d", name, hist.count or 0))

        elseif metric.type == MetricType.SUMMARY then
            -- Summary would include quantile lines
            -- 摘要会包含分位线
            table.insert(lines, "# Summary metric: " .. name)

        else
            -- Counter and Gauge / 计数器和仪表
            for key, value in pairs(state.values[name] or {}) do
                if key == "_empty" then
                    table.insert(lines, string.format("%s %g", name, value))
                else
                    -- Parse key back to labels / 将键解析回标签
                    local labels_str = key:gsub("|", ","):gsub("=", "=\"") .. "\""
                    table.insert(lines, string.format("%s{%s} %g", name, labels_str, value))
                end
            end
        end
    end

    return table.concat(lines, "\n") .. "\n"
end
-- ============================================================================
-- HTTP Handler / HTTP处理程序
-- ============================================================================
--[[
    Handle HTTP request for metrics
    处理指标的HTTP请求
    @return number Status code / 状态码
    @return table Response headers / 响应头
    @return string Response body / 响应体
]]
function _M.handle_request()
    return 200, {
        ["Content-Type"] = "text/plain; version=0.0.4",
        ["Content-Length"] = #_M.output()
    }, _M.output()
end
-- ============================================================================
-- Helper Functions / 辅助函数
-- ============================================================================
--[[
    Record request metrics
    记录请求指标
    @param method string HTTP method / HTTP方法
    @param endpoint string Endpoint path / 端点路径
    @param status number HTTP status / HTTP状态
    @param duration number Duration in seconds / 持续时间（秒）
]]
function _M.record_request(method, endpoint, status, duration)
    method = sanitize_name(method)
    endpoint = sanitize_name(endpoint)

    -- Increment request counter / 增加请求计数器
    _M.inc("xiyuan_requests_total", 1, {
        method = method,
        endpoint = endpoint,
        status = tostring(status)
    })

    -- Record duration / 记录持续时间
    _M.observe("xiyuan_request_duration_seconds", duration, {
        method = method,
        endpoint = endpoint
    })
end
--[[
    Record mail operation
    记录邮件操作
    @param operation string Operation type / 操作类型
    @param success boolean Whether operation succeeded / 操作是否成功
    @param reason string Optional failure reason / 可选的失败原因
]]
function _M.record_mail(operation, success, reason)
    if operation == "receive" then
        _M.inc("xiyuan_mails_received_total")
    elseif operation == "send" then
        if success then
            _M.inc("xiyuan_mails_sent_total")
        else
            _M.inc("xiyuan_mails_failed_total", 1, {reason = reason or "unknown"})
        end
    end
end
--[[
    Update connection pool metrics
    更新连接池指标
    @param active number Active connections / 活跃连接数
    @param idle number Idle connections / 空闲连接数
    @param total number Total connections / 总连接数
]]
function _M.update_pool_metrics(active, idle, total)
    _M.set("xiyuan_connections_active", active)
    _M.set("xiyuan_connections_idle", idle)
    _M.inc("xiyuan_connections_total", total - (state.counter_info.total or 0))
    state.counter_info.total = total
end
--[[
    Update circuit breaker metrics
    更新熔断器指标
    @param service string Service name / 服务名称
    @param state_str string Circuit state / 熔断器状态
    @param failures number Failure count / 失败次数
]]
function _M.update_circuit_metrics(service, state_str, failures)
    local state_value
    if state_str == "closed" then
        state_value = 0
    elseif state_str == "open" then
        state_value = 1
    else
        state_value = 2
    end

    _M.set("xiyuan_circuit_breaker_state", state_value, {service = service})
    if failures > 0 then
        _M.inc("xiyuan_circuit_breaker_failures_total", failures, {service = service})
    end
end
-- ============================================================================
-- Initialization / 初始化
-- ============================================================================
--[[
    Initialize Prometheus exporter module
    初始化Prometheus导出模块
    @param user_config table Optional user configuration / 可选的用户配置
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function _M.init(user_config)
    -- Merge configuration / 合并配置
    if user_config then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end

    -- Set default labels / 设置默认标签
    if not config.default_labels or next(config.default_labels) == nil then
        config.default_labels = {
            service = "xiyuan-email",
            version = "2.0.0"
        }
    end

    -- Reset state / 重置状态
    state.start_time = os.time()

    -- Register default metrics / 注册默认指标
    if config.include_defaults then
        register_default_metrics()

        -- Set initial values / 设置初始值
        _M.set("xiyuan_uptime_seconds", 0)
        _M.set("xiyuan_info", 1, config.default_labels)
    end

    state.initialized = true

    logger.info("[PROM] Prometheus exporter initialized v" .. _M._VERSION)
    return true
end
--[[
    Configure exporter
    配置导出器
    @param new_config table New configuration / 新配置
]]
function _M.set_config(new_config)
    if new_config.endpoint then
        config.endpoint = new_config.endpoint
    end
    if new_config.include_defaults ~= nil then
        config.include_defaults = new_config.include_defaults
    end
    if new_config.default_labels then
        config.default_labels = new_config.default_labels
    end

    logger.info("[PROM] Configuration updated")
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
    Get registry info
    获取注册表信息
    @return table Registry info / 注册表信息
]]
function _M.get_registry()
    local result = {}
    for name, metric in pairs(state.registry) do
        table.insert(result, {
            name = name,
            type = metric.type,
            help = metric.help,
            label_names = metric.label_names
        })
    end
    return result
end
--[[
    Get current values
    获取当前值
    @return table Current values / 当前值
]]
function _M.get_values()
    return state.values
end
-- ============================================================================
-- Cleanup / 清理
-- ============================================================================
--[[
    Shutdown Prometheus exporter module
    关闭Prometheus导出模块
]]
function _M.shutdown()
    state.initialized = false
    logger.info("[PROM] Prometheus exporter shutdown")
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
