--[[
    Metrics Module - Monitoring and Alerting
    监控告警模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides metrics collection, error code tracking, retry monitoring,
    Prometheus export format, and custom alert rules.
    提供指标收集、错误码统计、重试监控、Prometheus导出格式和自定义告警规则。
]]
local _M = {}
-- ============================================================================
-- Dependencies
-- 依赖项
-- ============================================================================
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
local platform = require("xiyuan.lib.utils.platform")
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
-- Constants
-- 常量
-- ============================================================================
-- Metric types / 指标类型
local MetricType = {
    COUNTER = "counter",       -- Monotonically increasing value / 单调递增值
    GAUGE = "gauge",           -- Can go up or down / 可上下变化
    HISTOGRAM = "histogram",   -- Distribution of values / 值分布
    SUMMARY = "summary"        -- Aggregated quantiles / 聚合分位数
}
-- ============================================================================
-- Module State
-- 模块状态
-- ============================================================================
-- Counters / 计数器
local counters = {}
-- Gauges / 仪表
local gauges = {}
-- Histograms / 直方图
local histograms = {}
-- Error code tracking / 错误码统计
local error_codes = {}
-- Retry tracking / 重试统计
local retry_stats = {
    total_retries = 0,
    successful_retries = 0,
    failed_retries = 0,
    retry_by_operation = {}
}
-- Configuration / 配置
local config = {
    -- Enable metrics collection / 启用指标收集
    enabled = true,
    -- Metrics storage path / 指标存储路径
    storage_path = "./logs/metrics.json",
    -- Flush interval (seconds) / 刷新间隔（秒）
    flush_interval = 60,
    -- Enable Prometheus export / 启用Prometheus导出
    enable_prometheus = true,
    -- Prometheus metrics path / Prometheus指标路径
    prometheus_path = "./logs/metrics.prom",
    -- Alert rules / 告警规则
    alert_rules = {},
    -- Custom labels / 自定义标签
    custom_labels = {
        service = "xiyuan",
        component = "mail"
    }
}
-- Alert state / 告警状态
local alert_state = {
    last_alert_time = {},
    alert_cooldown = 300  -- 5 minutes / 5分钟
}
-- ============================================================================
-- Utility Functions
-- 工具函数
-- ============================================================================
local function get_timestamp()
    return os.date("%Y-%m-%d %H:%M:%S")
end
local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end
local function ensure_dir(filepath)
    local dir = filepath:match("^(.+)[/\\][^/\\]+$")
    if dir and dir ~= "" then
        -- Use platform.mkdir for cross-platform directory creation
        -- 使用 platform.mkdir 进行跨平台目录创建
        platform.mkdir(dir)
    end
end
-- ============================================================================
-- Counter Operations
-- 计数器操作
-- ============================================================================
--[[
    Increment a counter / 增加计数器
    @param name string Counter name / 计数器名称
    @param value number Value to add / 要增加的值
    @param labels table Optional labels / 可选标签
]]
local function increment_counter(name, value, labels)
    if not config.enabled then return end

    value = value or 1
    local key = name

    -- Add labels to key / 将标签添加到键
    if labels then
        local label_parts = {}
        for k, v in pairs(labels) do
            table.insert(label_parts, k .. "=" .. tostring(v))
        end
        if #label_parts > 0 then
            key = name .. "{" .. table.concat(label_parts, ",") .. "}"
        end
    end

    counters[key] = (counters[key] or 0) + value
    counters[name .. "_total"] = (counters[name .. "_total"] or 0) + value
end
--[[
    Get counter value / 获取计数器值
    @param name string Counter name / 计数器名称
    @return number Counter value / 计数器值
]]
local function get_counter(name)
    return counters[name] or counters[name .. "_total"] or 0
end
-- ============================================================================
-- Gauge Operations
-- 仪表操作
-- ============================================================================
--[[
    Set gauge value / 设置仪表值
    @param name string Gauge name / 仪表名称
    @param value number Value to set / 要设置的值
    @param labels table Optional labels / 可选标签
]]
local function set_gauge(name, value, labels)
    if not config.enabled then return end

    value = value or 0
    local key = name

    if labels then
        local label_parts = {}
        for k, v in pairs(labels) do
            table.insert(label_parts, k .. "=" .. tostring(v))
        end
        if #label_parts > 0 then
            key = name .. "{" .. table.concat(label_parts, ",") .. "}"
        end
    end

    gauges[key] = value
end
--[[
    Get gauge value / 获取仪表值
    @param name string Gauge name / 仪表名称
    @return number Gauge value / 仪表值
]]
local function get_gauge(name)
    return gauges[name] or 0
end
-- ============================================================================
-- Histogram Operations
-- 直方图操作
-- ============================================================================
--[[
    Observe a value for histogram / 记录直方图的值
    @param name string Histogram name / 直方图名称
    @param value number Value to observe / 要记录的值
    @param labels table Optional labels / 可选标签
]]
local function observe_histogram(name, value, labels)
    if not config.enabled then return end

    local key = name
    if labels then
        local label_parts = {}
        for k, v in pairs(labels) do
            table.insert(label_parts, k .. "=" .. tostring(v))
        end
        if #label_parts > 0 then
            key = name .. "{" .. table.concat(label_parts, ",") .. "}"
        end
    end

    if not histograms[key] then
        histograms[key] = {
            count = 0,
            sum = 0,
            buckets = {
                [0.005] = 0,
                [0.01] = 0,
                [0.025] = 0,
                [0.05] = 0,
                [0.1] = 0,
                [0.25] = 0,
                [0.5] = 0,
                [1] = 0,
                [2.5] = 0,
                [5] = 0,
                [10] = 0
            }
        }
    end

    local h = histograms[key]
    h.count = h.count + 1
    h.sum = h.sum + value

    for bucket, count in pairs(h.buckets) do
        if value <= bucket then
            h.buckets[bucket] = count + 1
        end
    end
end
-- ============================================================================
-- Error Code Tracking
-- 错误码统计
-- ============================================================================
--[[
    Record an error code occurrence / 记录错误码出现
    @param code string Error code / 错误码
    @param context table Optional context / 可选上下文
]]
local function record_error(code, context)
    if not config.enabled then return end

    if not error_codes[code] then
        error_codes[code] = {
            count = 0,
            first_seen = os.time(),
            last_seen = 0,
            contexts = {}
        }
    end

    error_codes[code].count = error_codes[code].count + 1
    error_codes[code].last_seen = os.time()

    -- Store context sample (limited) / 存储上下文样本（有限）
    if context then
    -- [REFACTOR: deep nesting detected, depth=5]
        local context_key = tostring(os.time()) .. "_" .. tostring(math.random(1000))
        error_codes[code].contexts[context_key] = deep_copy(context)

        -- Limit stored contexts / 限制存储的上下文
        local context_count = 0
        for _ in pairs(error_codes[code].contexts) do
            context_count = context_count + 1
        end
        if context_count > 10 then
        -- [REFACTOR: deep nesting detected, depth=4]
            -- Remove oldest / 删除最早的
            local oldest_key = nil
            local oldest_time = nil
            for k, _ in pairs(error_codes[code].contexts) do
                local t = tonumber(k:match("^(%d+)"))
                if not oldest_time or t < oldest_time then
                    oldest_time = t
                    oldest_key = k
                end
            end
            if oldest_key then
                error_codes[code].contexts[oldest_key] = nil
            end
        end
    end

    increment_counter("error_total", 1, {code = code})
end
--[[
    Get error code statistics / 获取错误码统计
    @param code string Error code / 错误码
    @return table Error code stats / 错误码统计
]]
local function get_error_stats(code)
    if code then
        return error_codes[code] or {
            count = 0,
            first_seen = nil,
            last_seen = nil
        }
    end
    return error_codes
end
-- ============================================================================
-- Retry Statistics
-- 重试统计
-- ============================================================================
--[[
    Record a retry attempt / 记录重试尝试
    @param operation string Operation name / 操作名称
    @param success boolean Whether retry succeeded / 重试是否成功
    @param attempt number Attempt number / 尝试次数
]]
local function record_retry(operation, success, attempt)
    if not config.enabled then return end

    retry_stats.total_retries = retry_stats.total_retries + 1

    if success then
        retry_stats.successful_retries = retry_stats.successful_retries + 1
    else
        retry_stats.failed_retries = retry_stats.failed_retries + 1
    end

    if not retry_stats.retry_by_operation[operation] then
        retry_stats.retry_by_operation[operation] = {
            total = 0,
            successful = 0,
            failed = 0,
            attempts = {}
        }
    end

    local op_stats = retry_stats.retry_by_operation[operation]
    op_stats.total = op_stats.total + 1

    if success then
        op_stats.successful = op_stats.successful + 1
    else
        op_stats.failed = op_stats.failed + 1
    end

    -- Track attempts distribution / 追踪尝试次数分布
    op_stats.attempts[attempt] = (op_stats.attempts[attempt] or 0) + 1

    increment_counter("retry_total", 1, {operation = operation, result = success and "success" or "failure"})
end
--[[
    Calculate retry success rate / 计算重试成功率
    @param operation string Optional operation name / 可选操作名称
    @return number Success rate (0-1) / 成功率(0-1)
]]
local function get_retry_success_rate(operation)
    if operation then
        local op_stats = retry_stats.retry_by_operation[operation]
        if op_stats and op_stats.total > 0 then
            return op_stats.successful / op_stats.total
        end
        return 0
    end

    local total = retry_stats.successful_retries + retry_stats.failed_retries
    if total > 0 then
        return retry_stats.successful_retries / total
    end
    return 0
end
-- ============================================================================
-- Alert Rules
-- 告警规则
-- ============================================================================
--[[
    Add an alert rule / 添加告警规则
    @param rule table Alert rule definition / 告警规则定义
    @return string Rule ID / 规则ID
]]
local function add_alert_rule(rule)
    local rule_id = "alert_" .. tostring(os.time()) .. "_" .. tostring(math.random(1000))

    rule.id = rule_id
    rule.enabled = rule.enabled ~= false
    rule.last_check = 0
    rule.last_triggered = 0

    table.insert(config.alert_rules, rule)

    logger.info("Alert rule added: " .. rule.name, "metrics")
    return rule_id
end
--[[
    Check alert rules / 检查告警规则
    @return table List of triggered alerts / 触发的告警列表
]]
local function check_alert_rules()
    if not config.enabled then return {} end

    local triggered = {}
    local now = os.time()

    for _, rule in ipairs(config.alert_rules) do
    -- [REFACTOR: deep nesting detected, depth=6]
        if not rule.enabled then goto continue end

        -- Check cooldown / 检查冷却时间
        if rule.last_triggered > 0 then
            local cooldown = rule.cooldown or alert_state.alert_cooldown
            if now - rule.last_triggered < cooldown then
                goto continue
            end
        end

        -- Evaluate rule / 评估规则
        local should_alert = false
        local alert_value = 0

        if rule.type == "threshold" then
        -- [REFACTOR: deep nesting detected, depth=4]
            -- Threshold-based alert / 基于阈值的告警
            local metric_value = 0
            if rule.metric_type == "counter" then
                metric_value = get_counter(rule.metric)
            elseif rule.metric_type == "gauge" then
                metric_value = get_gauge(rule.metric)
            elseif rule.metric_type == "error_rate" then
                local err = error_codes[rule.error_code]
                if err then
                    metric_value = err.count
                end
            elseif rule.metric_type == "retry_failure_rate" then
                metric_value = 1 - get_retry_success_rate(rule.operation)
            end

            alert_value = metric_value

            if rule.condition == "gt" and metric_value > rule.threshold then
                should_alert = true
            elseif rule.condition == "lt" and metric_value < rule.threshold then
                should_alert = true
            elseif rule.condition == "eq" and metric_value == rule.threshold then
                should_alert = true
            elseif rule.condition == "ge" and metric_value >= rule.threshold then
                should_alert = true
            elseif rule.condition == "le" and metric_value <= rule.threshold then
                should_alert = true
            end

        elseif rule.type == "change" then
            -- Rate of change alert / 变化率告警
            local current = get_counter(rule.metric)
            local change = current - (rule.last_value or 0)
            rule.last_value = current

            if math.abs(change) > rule.change_threshold then
                should_alert = true
                alert_value = change
            end
        end

        if should_alert then
            rule.last_triggered = now
            table.insert(triggered, {
                rule_id = rule.id,
                name = rule.name,
                severity = rule.severity or "warning",
                message = rule.message or "Alert triggered",
                value = alert_value,
                timestamp = get_timestamp(),
                metadata = rule.metadata
            })

            logger.warn("Alert triggered: " .. rule.name, "metrics", {value = alert_value})
        end

        rule.last_check = now

        ::continue::
    end

    return triggered
end
-- ============================================================================
-- Prometheus Export
-- Prometheus导出
-- ============================================================================
--[[
    Export metrics in Prometheus format / 以Prometheus格式导出指标
    @return string Prometheus formatted metrics / Prometheus格式的指标
]]
local function export_prometheus()
    local lines = {}

    -- Add help and type for each metric / 为每个指标添加帮助和类型

    -- Header with custom labels / 带自定义标签的头部
    table.insert(lines, "# HELP xiyuan_metrics_total Total metrics collected")
    table.insert(lines, "# TYPE xiyuan_metrics_total gauge")
    table.insert(lines, 'xiyuan_metrics_total{service="' .. config.custom_labels.service ..
                      '",component="' .. config.custom_labels.component .. '"} ' ..
                      tostring(#counters + #gauges + #histograms))

    -- Export counters / 导出计数器
    for name, value in pairs(counters) do
        if name:match("^[^%{]+$") then
            table.insert(lines, "# HELP xiyuan_" .. name .. " Counter metric")
            table.insert(lines, "# TYPE xiyuan_" .. name .. " counter")
        end
        table.insert(lines, "xiyuan_" .. name:gsub("[^%w]", "_") .. " " .. tostring(value))
    end

    -- Export gauges / 导出仪表
    for name, value in pairs(gauges) do
        if name:match("^[^%{]+$") then
            table.insert(lines, "# HELP xiyuan_" .. name .. " Gauge metric")
            table.insert(lines, "# TYPE xiyuan_" .. name .. " gauge")
        end
        table.insert(lines, "xiyuan_" .. name:gsub("[^%w]", "_") .. " " .. tostring(value))
    end

    -- Export histograms / 导出直方图
    for name, data in pairs(histograms) do
        local base_name = "xiyuan_" .. name:gsub("[^%w]", "_")
        table.insert(lines, "# HELP " .. base_name .. " Histogram metric")
        table.insert(lines, "# TYPE " .. base_name .. " histogram")

        for bucket, count in pairs(data.buckets) do
            table.insert(lines, base_name .. "_bucket{le=\"" .. tostring(bucket) .. "\"} " .. tostring(count))
        end
        table.insert(lines, base_name .. "_bucket{le=\"+Inf\"} " .. tostring(data.count))
        table.insert(lines, base_name .. "_sum " .. tostring(data.sum))
        table.insert(lines, base_name .. "_count " .. tostring(data.count))
    end

    -- Export error code stats / 导出错误码统计
    table.insert(lines, "# HELP xiyuan_error_codes_total Total error codes")
    table.insert(lines, "# TYPE xiyuan_error_codes_total counter")
    for code, data in pairs(error_codes) do
        table.insert(lines, 'xiyuan_error_codes_total{code="' .. code .. '"} ' .. tostring(data.count))
    end

    -- Export retry stats / 导出重试统计
    table.insert(lines, "# HELP xiyuan_retries_total Total retry attempts")
    table.insert(lines, "# TYPE xiyuan_retries_total counter")
    table.insert(lines, "xiyuan_retries_total " .. tostring(retry_stats.total_retries))
    table.insert(lines, "xiyuan_retries_successful_total " .. tostring(retry_stats.successful_retries))
    table.insert(lines, "xiyuan_retries_failed_total " .. tostring(retry_stats.failed_retries))
    table.insert(lines, "xiyuan_retry_success_rate " .. string.format("%.4f", get_retry_success_rate()))

    return table.concat(lines, "\n")
end
--[[
    Save Prometheus metrics to file / 保存Prometheus指标到文件
    @return boolean Success / 是否成功
]]
local function save_prometheus_metrics()
    if not config.enable_prometheus then return false end

    ensure_dir(config.prometheus_path)
    local f = io.open(config.prometheus_path, "w")
    if not f then return false end

    f:write(export_prometheus())
    f:close()

    return true
end
-- ============================================================================
-- Public API
-- 公共API
-- ============================================================================
--[[
    Initialize metrics module / 初始化监控模块
    @param options table Configuration options / 配置选项
]]
function _M.init(options)
    if options then
    -- [REFACTOR: deep nesting detected, depth=8]
        if options.enabled ~= nil then config.enabled = options.enabled end
        if options.storage_path then config.storage_path = options.storage_path end
        if options.flush_interval then config.flush_interval = options.flush_interval end
        if options.enable_prometheus ~= nil then config.enable_prometheus = options.enable_prometheus end
        if options.prometheus_path then config.prometheus_path = options.prometheus_path end
        if options.custom_labels then
            for k, v in pairs(options.custom_labels) do
                config.custom_labels[k] = v
            end
        end
    end

    -- Add default alert rules / 添加默认告警规则
    add_alert_rule({
        name = "high_error_rate",
        type = "threshold",
        metric_type = "counter",
        metric = "error_total",
        condition = "gt",
        threshold = 100,
        severity = "critical",
        message = "Error rate exceeds 100",
        cooldown = 300
    })

    add_alert_rule({
        name = "high_retry_failure_rate",
        type = "threshold",
        metric_type = "retry_failure_rate",
        condition = "gt",
        threshold = 0.5,
        severity = "warning",
        message = "Retry failure rate exceeds 50%",
        cooldown = 600
    })

    logger.info("Metrics module initialized", "metrics")
    return true
end
--[[
    Record a metric value / 记录指标值
    @param metric_type string Type of metric (counter, gauge, histogram) / 指标类型
    @param name string Metric name / 指标名称
    @param value number Metric value / 指标值
    @param labels table Optional labels / 可选标签
]]
function _M.record(metric_type, name, value, labels)
    if metric_type == MetricType.COUNTER then
        increment_counter(name, value, labels)
    elseif metric_type == MetricType.GAUGE then
        set_gauge(name, value, labels)
    elseif metric_type == MetricType.HISTOGRAM then
        observe_histogram(name, value, labels)
    end
end
-- Counter helpers / 计数器辅助函数
function _M.inc_counter(name, value, labels)
    increment_counter(name, value, labels)
end
function _M.get_counter(name)
    return get_counter(name)
end
-- Gauge helpers / 仪表辅助函数
function _M.set_gauge(name, value, labels)
    set_gauge(name, value, labels)
end
function _M.get_gauge(name)
    return get_gauge(name)
end
--[[
    Record request duration / 记录请求持续时间
    @param operation string Operation name / 操作名称
    @param duration number Duration in seconds / 持续时间（秒）
]]
function _M.record_duration(operation, duration)
    observe_histogram("request_duration_seconds", duration, {operation = operation})
    increment_counter("request_total", 1, {operation = operation})
end
--[[
    Record error / 记录错误
    @param code string Error code / 错误码
    @param context table Optional context / 可选上下文
]]
function _M.record_error(code, context)
    record_error(code, context)
end
--[[
    Record retry / 记录重试
    @param operation string Operation name / 操作名称
    @param success boolean Whether retry succeeded / 重试是否成功
    @param attempt number Attempt number / 尝试次数
]]
function _M.record_retry(operation, success, attempt)
    record_retry(operation, success, attempt)
end
--[[
    Get all metrics / 获取所有指标
    @return table All metrics data / 所有指标数据
]]
function _M.get_all_metrics()
    return {
        counters = deep_copy(counters),
        gauges = deep_copy(gauges),
        histograms = deep_copy(histograms),
        error_codes = deep_copy(error_codes),
        retry_stats = deep_copy(retry_stats),
        timestamp = get_timestamp()
    }
end
--[[
    Get error code statistics / 获取错误码统计
    @param code string Optional specific code / 可选特定代码
    @return table Error statistics / 错误统计
]]
function _M.get_error_stats(code)
    return get_error_stats(code)
end
--[[
    Get retry statistics / 获取重试统计
    @param operation string Optional specific operation / 可选特定操作
    @return table Retry statistics / 重试统计
]]
function _M.get_retry_stats(operation)
    if operation then
        return retry_stats.retry_by_operation[operation] or {
            total = 0,
            successful = 0,
            failed = 0,
            success_rate = 0
        }
    end
    return deep_copy(retry_stats)
end
--[[
    Get retry success rate / 获取重试成功率
    @param operation string Optional specific operation / 可选特定操作
    @return number Success rate / 成功率
]]
function _M.get_retry_success_rate(operation)
    return get_retry_success_rate(operation)
end
--[[
    Add custom alert rule / 添加自定义告警规则
    @param rule table Alert rule / 告警规则
    @return string Rule ID / 规则ID
]]
function _M.add_alert_rule(rule)
    return add_alert_rule(rule)
end
--[[
    Check all alert rules / 检查所有告警规则
    @return table Triggered alerts / 触发的告警
]]
function _M.check_alerts()
    return check_alert_rules()
end
--[[
    Export in Prometheus format / 导出为Prometheus格式
    @return string Prometheus formatted output / Prometheus格式输出
]]
function _M.export_prometheus()
    return export_prometheus()
end
--[[
    Save Prometheus metrics to file / 保存Prometheus指标到文件
    @return boolean Success / 是否成功
]]
function _M.save_prometheus()
    return save_prometheus_metrics()
end
--[[
    Reset all metrics / 重置所有指标
]]
function _M.reset()
    counters = {}
    gauges = {}
    histograms = {}
    error_codes = {}
    retry_stats = {
        total_retries = 0,
        successful_retries = 0,
        failed_retries = 0,
        retry_by_operation = {}
    }
    alert_state.last_alert_time = {}

    logger.info("Metrics reset", "metrics")
end
--[[
    Get module configuration / 获取模块配置
    @return table Configuration / 配置
]]
function _M.get_config()
    return deep_copy(config)
end
-- ============================================================================
-- Exported Constants
-- 导出的常量
-- ============================================================================
_M.MetricType = MetricType
return _M
