--[[
    Exception Handler Module
    全局异常处理模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides global exception handling, alerting, state recovery,
    and exception log persistence.
    提供全局异常捕获、告警通知、状态恢复和异常日志持久化。
]]
local _M = {}
-- ============================================================================
-- Dependencies
-- 依赖项
-- ============================================================================
-- Error codes module / 错误码模块
local error_codes = require("xiyuan.core.error_codes")
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
local platform = require("xiyuan.lib.utils.platform")
-- Security utilities module / 安全工具模块
local common = require("xiyuan.lib.utils.common")
-- Lazy initialization for logger to avoid circular dependency
-- 延迟初始化logger模块以避免循环依赖
-- If logger is required directly at module load time, it may cause circular
-- dependency when logger itself needs other modules that depend on this module.
-- 在模块加载时直接require logger可能导致循环依赖，因为logger可能依赖
-- 此模块或其他有依赖关系的模块。使用延迟初始化确保logger只在首次使用时加载。
-- Author: Microbiosis (明微)
local logger_module = nil
local function get_logger()
    if not logger_module then
        local ok, mod = pcall(require, "xiyuan.core.logger")
        if ok and mod then
            logger_module = mod
        else
            -- Fallback no-op logger / 降级空操作logger
            logger_module = {
                debug = function() end,
                info = function() end,
                warn = function() end,
                error = function() end,
                fatal = function() end
            }
        end
    end
    return logger_module
end
-- Lazy initialization for metrics to avoid circular dependency
-- 延迟初始化metrics模块以避免循环依赖
-- Author: Microbiosis (明微)
local metrics_module = nil
local function get_metrics()
    if not metrics_module then
        local ok, mod = pcall(require, "xiyuan.core.metrics")
        if ok and mod then
            metrics_module = mod
        else
            -- Fallback no-op metrics / 降级空操作metrics
            metrics_module = {
                record_error = function() end,
                inc_counter = function() end
            }
        end
    end
    return metrics_module
end
-- ============================================================================
-- Constants
-- 常量
-- ============================================================================
local SEP = package.config:sub(1, 1)
-- Exception severity levels / 异常严重级别
local Severity = {
    LOW = "low",
    MEDIUM = "medium",
    HIGH = "high",
    CRITICAL = "critical"
}
-- Exception types / 异常类型
local ExceptionType = {
    RUNTIME = "runtime",           -- Runtime error / 运行时错误
    SYNTAX = "syntax",             -- Syntax error / 语法错误
    MEMORY = "memory",             -- Memory error / 内存错误
    IO = "io",                     -- I/O error / I/O错误
    NETWORK = "network",           -- Network error / 网络错误
    SECURITY = "security",         -- Security error / 安全错误
    UNKNOWN = "unknown"            -- Unknown error / 未知错误
}
-- ============================================================================
-- Module State
-- 模块状态
-- ============================================================================
local config = {
    -- Enable exception handling / 启用异常处理
    enabled = true,
    -- Log file path / 日志文件路径 (XDG兼容)
    log_path = nil,  -- nil = 使用 XDG 缓存路径 ~/.cache/xiyuan/logs/exceptions.log
    -- Maximum log file size / 最大日志文件大小
    max_log_size = 10 * 1024 * 1024,
    -- Number of backup files to keep / 保留的备份文件数
    max_backups = 5,
    -- Enable alerts / 启用告警
    enable_alerts = true,
    -- Alert cooldown (seconds) / 告警冷却时间（秒）
    alert_cooldown = 300,
    -- Enable state recovery / 启用状态恢复
    enable_recovery = true,
    -- Recovery callback / 恢复回调
    recovery_callback = nil,
    -- Alert callback / 告警回调
    alert_callback = nil,
    -- Enable exception persistence / 启用异常持久化
    enable_persistence = true,
    -- Persistence path / 持久化路径 (XDG兼容)
    persistence_path = nil,  -- nil = 使用 XDG 缓存路径 ~/.cache/xiyuan/logs/exception_store/
    -- Maximum exceptions to store / 最大存储异常数
    max_stored_exceptions = 1000,
    -- Custom labels / 自定义标签
    custom_labels = {
        service = "xiyuan",
        component = "exception_handler"
    }
}
--[[
    初始化配置
    Initialize configuration with XDG paths
    @return string, string 日志路径, 持久化路径
]]
local function resolve_paths()
    -- 使用 XDG 缓存目录作为基础
    local cache_dir = platform.get_cache_dir("xiyuan")
    local log_subdir = cache_dir .. platform.sep .. "logs"

    -- 确保目录存在
    platform.ensure_dir(log_subdir)
    platform.ensure_dir(log_subdir .. platform.sep .. "exception_store")

    return log_subdir .. platform.sep .. "exceptions.log",
           log_subdir .. platform.sep .. "exception_store"
end
--[[
    获取日志路径
    @return string 日志文件路径
]]
local function get_log_path()
    if config.log_path then
        return config.log_path
    end
    local log_path, _ = resolve_paths()
    return log_path
end
--[[
    获取持久化路径
    @return string 持久化目录路径
]]
local function get_persistence_path()
    if config.persistence_path then
        return config.persistence_path
    end
    local _, persist_path = resolve_paths()
    return persist_path
end
local state = {
    -- Exception counter / 异常计数器
    exception_count = 0,
    -- Last exception time / 上次异常时间
    last_exception_time = 0,
    -- Last alert time / 上次告警时间
    last_alert_time = 0,
    -- Recent exceptions / 最近异常
    recent_exceptions = {},
    -- Recovery attempts / 恢复尝试
    recovery_attempts = {},
    -- File handle / 文件句柄
    file_handle = nil
}
-- Recovery strategies / 恢复策略
local recovery_strategies = {}
-- ============================================================================
-- Utility Functions
-- 工具函数
-- ============================================================================
local function get_timestamp()
    return os.date("%Y-%m-%d %H:%M:%S")
end
local function get_timestamp_utc()
    return os.date("!%Y-%m-%dT%H:%M:%SZ")
end
local function ensure_dir(dir)
    if not dir or dir == "" then return true end

    local f = io.open(dir .. SEP .. ".test", "w")
    if f then
        f:close()
        os.remove(dir .. SEP .. ".test")
        return true
    end

    -- Use platform.mkdir for cross-platform directory creation
    -- 使用 platform.mkdir 进行跨平台目录创建
    return platform.mkdir(dir)
end
local function get_file_size(filepath)
    local f = io.open(filepath, "r")
    if f then
        local size = f:seek("end")
        f:close()
        return size or 0
    end
    return 0
end
local function format_traceback()
    local level = 2
    local trace = {}

    while true do
    -- [REFACTOR: deep nesting detected, depth=4]
        local info = debug.getinfo(level, "nSl")
        if not info then break end

        local line = ""
        if info.currentline and info.currentline > 0 then
            line = " line:" .. tostring(info.currentline)
        end

        table.insert(trace, string.format("  [%d] %s%s in %s",
            level - 1,
            info.name or "(unknown)",
            line,
            info.short_src or "?"
        ))

        level = level + 1
        if level > 20 then break end  -- Prevent infinite loops / 防止无限循环
    end

    return table.concat(trace, "\n")
end
local function get_memory_usage()
    -- Try to get memory usage / 尝试获取内存使用量
    if collectgarbage then
        collectgarbage("collect")
    end

    -- Basic estimation / 基本估算
    local status = debug.getregistry()
    return {
        timestamp = get_timestamp(),
        memory_estimate_kb = ((#tostring(status) or 0) // 1024)
    }
end
-- ============================================================================
-- Exception Classification
-- 异常分类
-- ============================================================================
--[[
    Classify exception type based on message / 根据消息分类异常类型
    @param message string Error message / 错误消息
    @return string Exception type / 异常类型
]]
local function classify_exception(message)
    if not message then return ExceptionType.UNKNOWN end

    message = tostring(message):lower()

    if message:match("syntax") or message:match("parse") then
        return ExceptionType.SYNTAX
    elseif message:match("memory") or message:match("allocation") or message:match("out of memory") then
        return ExceptionType.MEMORY
    elseif message:match("file") or message:match("open") or message:match("read") or message:match("write") then
        return ExceptionType.IO
    elseif message:match("socket") or message:match("connect")
        or message:match("timeout") or message:match("network") then
        return ExceptionType.NETWORK
    elseif message:match("security") or message:match("permission") or message:match("access denied") then
        return ExceptionType.SECURITY
    else
        return ExceptionType.RUNTIME
    end
end
--[[
    Determine exception severity / 确定异常严重级别
    @param exception table Exception data / 异常数据
    @return string Severity level / 严重级别
]]
local function determine_severity(exception)
    -- Check exception type / 检查异常类型
    if exception.type == ExceptionType.MEMORY then
        return Severity.CRITICAL
    elseif exception.type == ExceptionType.SECURITY then
        return Severity.HIGH
    elseif exception.type == ExceptionType.NETWORK then
        return Severity.MEDIUM
    elseif exception.type == ExceptionType.IO then
        return Severity.MEDIUM
    end

    -- Check frequency / 检查频率
    local now = os.time()
    if now - state.last_exception_time < 5 then
        -- Multiple exceptions in 5 seconds / 5秒内多个异常
        return Severity.HIGH
    elseif now - state.last_exception_time < 60 then
        return Severity.MEDIUM
    end

    return Severity.LOW
end
-- ============================================================================
-- Exception Logging
-- 异常日志
-- ============================================================================
--[[
    Write exception to log file / 将异常写入日志文件
    @param exception table Exception data / 异常数据
]]
local function write_exception_log(exception)
    if not config.enable_persistence then return end

    ensure_dir(get_log_path():match("^(.+)[/\\][^/\\]+$") or ".")

    local f = io.open(get_log_path(), "a")
    if not f then
        get_logger().error("Failed to open exception log file", "exception_handler")
        return
    end

    local log_entry = string.format(
        "[%s] %s | Type: %s | Severity: %s | Message: %s | Stack: %s | Context: %s\n",
        exception.timestamp,
        exception.id,
        exception.type,
        exception.severity,
        exception.message,
        exception.traceback or "N/A",
        exception.context and _M.dump_data(exception.context) or "{}"
    )

    f:write(log_entry)
    f:close()

    -- Check for rotation / 检查轮转
    local size = get_file_size(get_log_path())
    if size >= config.max_log_size then
        _M.rotate_logs()
    end
end
--[[
    Persist exception to store / 将异常持久化到存储
    @param exception table Exception data / 异常数据
]]
local function persist_exception(exception)
    if not config.enable_persistence then return end

    ensure_dir(get_persistence_path())

    local filename = get_persistence_path() .. "exception_" .. exception.id .. ".json"
    local f = io.open(filename, "w")
    if f then
        f:write(_M.dump_data_json(exception))
        f:close()
    end

    -- Cleanup old exceptions / 清理旧异常
    -- Sanitize path for command execution / 清理路径以执行命令
    local safe_path = common.sanitize_path(get_persistence_path())
    if not safe_path or safe_path == "" then
        return
    end

    local files = platform.list_files(safe_path)

    if #files > config.max_stored_exceptions then
        table.sort(files)
        for i = 1, #files - config.max_stored_exceptions do
            os.remove(get_persistence_path() .. files[i])
        end
    end
end
-- ============================================================================
-- Recovery Mechanisms
-- 恢复机制
-- ============================================================================
--[[
    Register a recovery strategy / 注册恢复策略
    @param exception_type string Exception type / 异常类型
    @param strategy function Recovery function / 恢复函数
    @param priority number Priority (higher = first) / 优先级（越高越先）
]]
local function register_recovery_strategy(exception_type, strategy, priority)
    priority = priority or 50

    if not recovery_strategies[exception_type] then
        recovery_strategies[exception_type] = {}
    end

    table.insert(recovery_strategies[exception_type], {
        strategy = strategy,
        priority = priority
    })

    -- Sort by priority / 按优先级排序
    table.sort(recovery_strategies[exception_type], function(a, b)
        return a.priority > b.priority
    end)
end
--[[
    Attempt to recover from exception / 尝试从异常中恢复
    @param exception table Exception data / 异常数据
    @return boolean Success / 是否成功
    @return string Result message / 结果消息
]]
local function attempt_recovery(exception)
    if not config.enable_recovery then
        -- EXC_001: Recovery is disabled / 恢复功能已禁用
        return false, error_codes.new("EXC_001", "Recovery disabled")
    end

    local strategies = recovery_strategies[exception.type] or {}

    -- Also try generic strategies / 也尝试通用策略
    for _, s in ipairs(recovery_strategies[ExceptionType.UNKNOWN] or {}) do
        table.insert(strategies, 1, s)
    end

    for _, item in ipairs(strategies) do
        local key = exception.type .. "_" .. tostring(os.time())

        if state.recovery_attempts[key] then
            -- Already tried this strategy / 已尝试过此策略
            goto continue
        end

        state.recovery_attempts[key] = {
            exception_id = exception.id,
            strategy = item,
            timestamp = os.time()
        }

        local success, result = pcall(item.strategy, exception)

        if success and result then
            return true, "Recovered using " .. exception.type .. " strategy"
        end

        ::continue::
    end

    -- Try global recovery callback / 尝试全局恢复回调
    if config.recovery_callback then
        local success, result = pcall(config.recovery_callback, exception)
        if success and result then
            return true, "Recovered using global callback"
        end
    end

    return false, "No suitable recovery strategy found"
end
-- ============================================================================
-- Alert System
-- 告警系统
-- ============================================================================
--[[
    Send exception alert / 发送异常告警
    @param exception table Exception data / 异常数据
]]
local function send_alert(exception)
    if not config.enable_alerts then return end

    local now = os.time()
    if now - state.last_alert_time < config.alert_cooldown then
        -- In cooldown / 在冷却中
        return
    end

    state.last_alert_time = now

    local alert = {
        timestamp = get_timestamp_utc(),
        severity = exception.severity,
        type = exception.type,
        message = exception.message,
        exception_id = exception.id,
        count = state.exception_count,
        labels = config.custom_labels
    }

    if config.alert_callback then
        local success, err = pcall(config.alert_callback, alert)
        if not success then
            get_logger().error("Alert callback failed: " .. tostring(err), "exception_handler")
        end
    else
        -- Default alert: log and record metric / 默认告警：记录日志和指标
        get_logger().error(string.format(
            "[ALERT] Exception: %s | Type: %s | Severity: %s | Count: %d",
            exception.message,
            exception.type,
            exception.severity,
            state.exception_count
        ), "exception_handler")
    end

    -- Record metric / 记录指标
    get_metrics().record_error("exception_" .. exception.type, {
        severity = exception.severity,
        exception_id = exception.id
    })
end
-- ============================================================================
-- Global Exception Handler
-- 全局异常处理器
-- ============================================================================
--[[
    Handle exception / 处理异常
    @param message string Error message / 错误消息
    @param context table Additional context / 额外上下文
    @return table Exception info / 异常信息
]]
local function handle_exception(message, context)
    if not config.enabled then
        error(message)
        return
    end

    state.exception_count = state.exception_count + 1
    state.last_exception_time = os.time()

    -- Create exception object / 创建异常对象
    local exception = {
        id = string.format("exc_%d_%s", state.exception_count, os.date("%Y%m%d%H%M%S")),
        timestamp = get_timestamp(),
        timestamp_utc = get_timestamp_utc(),
        message = tostring(message),
        type = classify_exception(message),
        traceback = format_traceback(),
        context = context or {},
        severity = Severity.LOW,
        recovered = false,
        memory = get_memory_usage()
    }

    -- Determine severity / 确定严重级别
    exception.severity = determine_severity(exception)

    -- Store in recent exceptions / 存储到最近异常
    table.insert(state.recent_exceptions, exception)
    if #state.recent_exceptions > 50 then
        table.remove(state.recent_exceptions, 1)
    end

    -- Write to log / 写入日志
    write_exception_log(exception)

    -- Persist exception / 持久化异常
    persist_exception(exception)

    -- Attempt recovery / 尝试恢复
    if config.enable_recovery then
        local recovered, result = attempt_recovery(exception)
        if recovered then
            exception.recovered = true
            exception.recovery_result = result
            get_logger().info("Exception recovered: " .. result, "exception_handler")
        end
    end

    -- Send alert / 发送告警
    send_alert(exception)

    return exception
end
-- ============================================================================
-- Public API
-- 公共API
-- ============================================================================
--[[
    Initialize exception handler / 初始化异常处理器
    @param options table Configuration options / 配置选项
]]
function _M.init(options)
    if options then
    -- [REFACTOR: deep nesting detected, depth=15]
        if options.enabled ~= nil then config.enabled = options.enabled end
        if options.log_path then config.log_path = options.log_path end
        if options.max_log_size then config.max_log_size = options.max_log_size end
        if options.max_backups then config.max_backups = options.max_backups end
        if options.enable_alerts ~= nil then config.enable_alerts = options.enable_alerts end
        if options.alert_cooldown then config.alert_cooldown = options.alert_cooldown end
        if options.enable_recovery ~= nil then config.enable_recovery = options.enable_recovery end
        if options.recovery_callback then config.recovery_callback = options.recovery_callback end
        if options.alert_callback then config.alert_callback = options.alert_callback end
        if options.enable_persistence ~= nil then config.enable_persistence = options.enable_persistence end
        if options.persistence_path then config.persistence_path = options.persistence_path end
        if options.max_stored_exceptions then config.max_stored_exceptions = options.max_stored_exceptions end
        if options.custom_labels then
            for k, v in pairs(options.custom_labels) do
                config.custom_labels[k] = v
            end
        end
    end

    -- Ensure directories exist / 确保目录存在
    ensure_dir(get_persistence_path())
    ensure_dir(get_log_path():match("^(.+)[/\\][^/\\]+$") or ".")

    -- Register default recovery strategies / 注册默认恢复策略
    register_recovery_strategy(ExceptionType.MEMORY, function(_)
        if collectgarbage then
            collectgarbage("collect")
            return true
        end
        return false
    end, 100)

    get_logger().info("Exception handler initialized", "exception_handler")
    return true
end
--[[
    Global exception handler (installs as error handler)
    全局异常处理器（安装为错误处理器）
    @param message string Error message / 错误消息
    @param context table Additional context / 额外上下文
    @return table Exception info / 异常信息
]]
function _M.handle(message, context)
    return handle_exception(message, context)
end
--[[
    Wrap a function with exception handling
    用异常处理包装函数
    @param func function Function to wrap / 要包装的函数
    @param options table Wrapping options / 包装选项
    @return function Wrapped function / 包装后的函数
]]
function _M.protect(func, options)
    options = options or {}

    return function(...)
        local args = {...}

        local success, result = pcall(function()
            return func(table.unpack(args))
        end)

        if not success then
            local context = {
                function_name = options.name or func.__name or "anonymous",
                args = options.log_args and args or nil
            }

            local exception = handle_exception(result, context)

            if options.on_error then
                return options.on_error(exception)
            end

            return nil, exception
        end

        return result
    end
end
--[[
    Register recovery strategy / 注册恢复策略
    @param exception_type string Exception type / 异常类型
    @param strategy function Recovery function / 恢复函数
    @param priority number Priority / 优先级
]]
function _M.register_recovery(exception_type, strategy, priority)
    register_recovery_strategy(exception_type, strategy, priority or 50)
end
--[[
    Get recent exceptions / 获取最近异常
    @param count number Number to return / 返回数量
    @return table Recent exceptions / 最近异常
]]
function _M.get_recent(count)
    count = count or 10
    local result = {}
    local start = math.max(1, #state.recent_exceptions - count + 1)

    for i = start, #state.recent_exceptions do
        table.insert(result, state.recent_exceptions[i])
    end

    return result
end
--[[
    Get exception statistics / 获取异常统计
    @return table Exception statistics / 异常统计
]]
function _M.get_stats()
    local stats = {
        total = state.exception_count,
        last_exception_time = state.last_exception_time,
        by_type = {},
        by_severity = {
            low = 0,
            medium = 0,
            high = 0,
            critical = 0
        },
        recent_count = #state.recent_exceptions
    }

    for _, exc in ipairs(state.recent_exceptions) do
        stats.by_type[exc.type] = (stats.by_type[exc.type] or 0) + 1
        stats.by_severity[exc.severity] = (stats.by_severity[exc.severity] or 0) + 1
    end

    return stats
end
--[[
    Clear recent exceptions / 清除最近异常
]]
function _M.clear_recent()
    state.recent_exceptions = {}
end
--[[
    Rotate exception logs / 轮转异常日志
    @return boolean Success / 是否成功
]]
function _M.rotate_logs()
    if state.file_handle then
        state.file_handle:close()
        state.file_handle = nil
    end

    for i = config.max_backups - 1, 1, -1 do
        local old_path = get_log_path() .. "." .. i
        local new_path = get_log_path() .. "." .. (i + 1)

        local f = io.open(old_path, "r")
        if f then
            f:close()
            os.remove(new_path)
            os.rename(old_path, new_path)
        end
    end

    local first_backup = get_log_path() .. ".1"
    os.remove(first_backup)
    os.rename(get_log_path(), first_backup)

    return true
end
--[[
    Load exceptions from persistence / 从持久化加载异常
    @param limit number Maximum to load / 最大加载数
    @return table Loaded exceptions / 加载的异常
]]
function _M.load_persisted(limit)
    limit = limit or 100
    local exceptions = {}
    local count = 0

    -- Sanitize path for command execution / 清理路径以执行命令
    local safe_path = common.sanitize_path(get_persistence_path())
    if not safe_path or safe_path == "" then
        return exceptions
    end

    local files = platform.list_files(safe_path)
    for _, filename in ipairs(files) do
    -- [REFACTOR: deep nesting detected, depth=5]
        if count >= limit then break end

        if filename:match("^exception_.*%.json$") then
            local f = io.open(safe_path .. filename, "r")
            if f then
                local content = f:read("*a")
                f:close()

                local success, exc = pcall(function()
                    -- Use safe JSON decoding instead of loadstring
                    -- 使用安全的 JSON 解码替代 loadstring
                    return common.safe_json_decode(content)
                end)

                if success and exc then
                    table.insert(exceptions, exc)
                    count = count + 1
                end
            end
        end
    end

    return exceptions
end
--[[
    Dump data to JSON-like string / 将数据转储为类JSON字符串
    @param data any Data to dump / 要转储的数据
    @return string JSON string / JSON字符串
]]
function _M.dump_data_json(data)
    local function escape_str(s)
        s = tostring(s)
        s = s:gsub('\\', '\\\\')
        s = s:gsub('"', '\\"')
        s = s:gsub('\n', '\\n')
        s = s:gsub('\r', '\\r')
        s = s:gsub('\t', '\\t')
        return '"' .. s .. '"'
    end

    local function format_value(v)
        if type(v) == "string" then
            return escape_str(v)
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "nil" then
            return "null"
        elseif type(v) == "table" then
            local items = {}
            local is_array = #v > 0
            for k, val in pairs(v) do
                local key_str = is_array and "" or escape_str(tostring(k)) .. ":"
                table.insert(items, key_str .. format_value(val))
            end
            return "{" .. table.concat(items, ",") .. "}"
        else
            return escape_str(tostring(v))
        end
    end

    return format_value(data)
end
--[[
    Get handler configuration / 获取处理器配置
    @return table Configuration / 配置
]]
function _M.get_config()
    local c = {}
    for k, v in pairs(config) do
        if type(v) ~= "function" then
            c[k] = v
        end
    end
    return c
end
-- ============================================================================
-- Exported Constants
-- 导出的常量
-- ============================================================================
_M.Severity = Severity
_M.ExceptionType = ExceptionType
return _M
