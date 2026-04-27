--[[
    Audit Log Module - Security and Compliance Auditing
    审计日志模块 - 安全与合规审计
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流
    Provides comprehensive audit logging for login, email operations,
    configuration changes, with query API and compliance reporting.
    提供完整的审计日志功能，包括登录、邮件操作、配置变更，
    支持审计日志查询API和合规报告生成。
]]

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
pcall(require, "xiyuan.core.error_codes")  -- Load error_codes module if available

pcall(require, "xiyuan.core.logger")  -- Load logger module if available

-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
-- Audit event types / 审计事件类型
local EventType = {
    LOGIN = "login",           -- User login / 用户登录
    LOGOUT = "logout",         -- User logout / 用户登出
    LOGIN_FAILED = "login_failed", -- Failed login attempt / 登录失败
    SEND_EMAIL = "send_email",     -- Send email / 发送邮件
    RECEIVE_EMAIL = "receive_email", -- Receive email / 接收邮件
    DELETE_EMAIL = "delete_email",   -- Delete email / 删除邮件
    MOVE_EMAIL = "move_email",       -- Move email / 移动邮件
    READ_EMAIL = "read_email",       -- Read email / 读取邮件
    CONFIG_CHANGE = "config_change", -- Configuration change / 配置变更
    USER_CREATE = "user_create",     -- User creation / 创建用户
    USER_DELETE = "user_delete",     -- User deletion / 删除用户
    PASSWORD_CHANGE = "password_change", -- Password change / 密码变更
    ROLE_CHANGE = "role_change",     -- Role change / 角色变更
    QUARANTINE = "quarantine",       -- Email quarantine / 邮件隔离
    SPF_CHECK = "spf_check",         -- SPF verification / SPF验证
    RATE_LIMIT = "rate_limit",       -- Rate limit hit / 触发频率限制
    SYSTEM_START = "system_start",   -- System startup / 系统启动
    SYSTEM_STOP = "system_stop"      -- System shutdown / 系统停止
}

-- Audit event status / 审计事件状态
local EventStatus = {
    SUCCESS = "success",       -- Success / 成功
    FAILED = "failed",         -- Failed / 失败
    WARNING = "warning",       -- Warning / 警告
    PARTIAL = "partial"        -- Partial success / 部分成功
}

-- Log levels / 日志级别
local AuditLogLevel = {
    INFO = "info",           -- Informational / 信息
    WARNING = "warning",     -- Warning / 警告
    ERROR = "error",         -- Error / 错误
    CRITICAL = "critical"    -- Critical / 严重
}

-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    EventType = EventType,
    EventStatus = EventStatus,
    AuditLogLevel = AuditLogLevel
}

-- ============================================================================
-- Configuration / 配置
-- ============================================================================
-- Sensitive fields that should be masked in logs / 需要在日志中脱敏的敏感字段
local DEFAULT_SENSITIVE_FIELDS = {
    "password",
    "secret",
    "token",
    "access_token",
    "refresh_token",
    "api_key",
    "client_secret",
    "private_key",
    "secret_key",
    "credential",
    "auth_token"
}

local config = {
    sensitive_fields = DEFAULT_SENSITIVE_FIELDS
}

-- ============================================================================
-- State / 状态
-- ============================================================================
local state = {
    initialized = false,
    buffer = {},
    stats = {
        total_logs = 0,
        total_size = 0,
        flush_count = 0,
        error_count = 0
    }
}

-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function deep_copy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return setmetatable(copy, getmetatable(obj))
end

local function generate_id(prefix)
    local uuid = string.format("%04x%04x-%04x-%04x-%04x-%04x%04x%04x",
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff))
    return string.format("%s_%s", prefix or "audit", uuid)
end

local function format_timestamp(ts)
    return os.date("%Y-%m-%d %H:%M:%S", ts or os.time())
end

local function mask_sensitive(data, fields)
    if type(data) ~= "table" then return data end
    local result = deep_copy(data)
    for _, field in ipairs(fields or config.sensitive_fields or {}) do
        if result[field] then
            result[field] = "***"
        end
    end
    return result
end

local function sanitize_data(data)
    if type(data) ~= "table" then return data end
    local result = {}
    for k, v in pairs(data) do
        if type(v) == "string" then
            -- Remove control characters / 移除控制字符
            result[k] = v:gsub("[%c]", "")
        else
            result[k] = v
        end
    end
    return result
end

local function should_log(event_type, status)
    -- Check event type filter / 检查事件类型过滤器
    if config.event_types and #config.event_types > 0 then
        local found = false
        for _, t in ipairs(config.event_types) do
            if t == event_type then
                found = true
                break
            end
        end
        if not found then return false end
    end

    -- Check status filter / 检查状态过滤器
    if status == EventStatus.SUCCESS and not config.include_success then
        return false
    end
    if status == EventStatus.FAILED and not config.include_failure then
        return false
    end

    return true
end

-- ============================================================================
-- Storage Functions / 存储函数
-- ============================================================================
-- Placeholder for actual file writing / 实际文件写入的占位符

local function write_log_entry(entry)
    -- Placeholder for actual file writing / 实际文件写入的占位符
    -- In production, this would write to the log file / 在生产环境中，这会写入日志文件
    state.buffer[#state.buffer + 1] = entry

    if #state.buffer >= config.buffer_size then
        state.stats.flush_count = state.stats.flush_count + 1
        state.buffer = {}
    end
end

-- ============================================================================
-- Core Logging Functions / 核心日志函数
-- ============================================================================
local function create_log_entry(event_type, status, actor, target, details, level)
    local entry = {
        id = generate_id("log"),
        timestamp = os.time(),
        type = event_type,
        status = status,
        level = level or AuditLogLevel.INFO,
        actor = actor,
        target = target,
        details = details,
        metadata = {
            version = _M._VERSION,
            node = "local"
        }
    }

    -- Add compliance metadata / 添加合规元数据
    if config.enable_compliance then
        entry.metadata.compliance = {
            timestamp_iso = format_timestamp(entry.timestamp),
            retention_until = os.date("%Y-%m-%d",
                os.time() + (config.retention_days or 90) * 86400)
        }
    end

    return entry
end

local function log_event(event_type, status, actor, target, details, level)
    -- Check if should log / 检查是否应该记录
    if not should_log(event_type, status) then
        return nil
    end

    -- Sanitize and mask / 清理和脱敏
    local sanitized_details = sanitize_data(details or {})
    local masked_details = mask_sensitive(sanitized_details)

    -- Create entry / 创建条目
    local entry = create_log_entry(event_type, status, actor, target, masked_details, level)

    -- Write to storage / 写入存储
    write_log_entry(entry)

    -- Update stats / 更新统计
    state.stats.total_logs = state.stats.total_logs + 1

    return entry
end

-- ============================================================================
-- Convenience Logging Functions / 便捷日志函数
-- ============================================================================
function _M.log(event_type, status, actor, target, details)
    return log_event(event_type, status, actor, target, details)
end

function _M.login(user, success, ip_address, extra)
    return log_event(EventType.LOGIN,
        success and EventStatus.SUCCESS or EventStatus.FAILED,
        {user_id = user, ip = ip_address},
        {type = "session"},
        extra,
        success and AuditLogLevel.INFO or AuditLogLevel.WARNING)
end

function _M.email_sent(from, to, subject, success, details)
    return log_event(EventType.SEND_EMAIL,
        success and EventStatus.SUCCESS or EventStatus.FAILED,
        {email = from},
        {email = to, subject = subject},
        details)
end

function _M.email_received(to, from, subject, details)
    return log_event(EventType.RECEIVE_EMAIL,
        EventStatus.SUCCESS,
        {email = from},
        {email = to, subject = subject},
        details)
end

function _M.config_changed(actor, key, old_value, new_value)
    return log_event(EventType.CONFIG_CHANGE,
        EventStatus.SUCCESS,
        actor,
        {config_key = key, old = old_value, new = new_value})
end

function _M.security_event(event_type, severity, actor, details)
    return log_event(event_type,
        EventStatus.WARNING,
        actor,
        nil,
        details,
        severity or AuditLogLevel.WARNING)
end

-- ============================================================================
-- Query Functions / 查询函数
-- ============================================================================
local function matches_filter(entry, filter)
    if not filter then return true end

    -- Event type filter / 事件类型过滤器
    if filter.event_type and entry.type ~= filter.event_type then
        return false
    end

    -- Status filter / 状态过滤器
    if filter.status and entry.status ~= filter.status then
        return false
    end

    -- Actor filter / 参与者过滤器
    if filter.actor_id and entry.actor.user_id ~= filter.actor_id then
        return false
    end

    -- Time range filter / 时间范围过滤器
    if filter.start_time and entry.timestamp < filter.start_time then
        return false
    end
    if filter.end_time and entry.timestamp > filter.end_time then
        return false
    end

    -- Keyword filter / 关键词过滤器
    if filter.keyword then
        local found = false
        local keyword = filter.keyword:lower()
        for _, v in pairs(entry.details or {}) do
            if type(v) == "string" and v:lower():find(keyword) then
                found = true
                break
            end
        end
        if not found then return false end
    end

    return true
end

function _M.query(filter, options)
    options = options or {}
    local results = {}

    -- Simple in-memory query (in production, would query from storage)
    -- 简单的内存查询（生产环境中会从存储中查询）
    for _, entry in ipairs(state.buffer) do
        if matches_filter(entry, filter) then
            table.insert(results, entry)
        end
    end

    -- Sort by timestamp / 按时间戳排序
    table.sort(results, function(a, b)
        if options.order == "asc" then
            return a.timestamp < b.timestamp
        else
            return a.timestamp > b.timestamp
        end
    end)

    -- Pagination / 分页
    local page = options.page or 1
    local page_size = options.page_size or 50
    local start_idx = (page - 1) * page_size + 1
    local end_idx = math.min(start_idx + page_size - 1, #results)

    local paginated = {}
    for i = start_idx, end_idx do
        if results[i] then
            paginated[#paginated + 1] = results[i]
        end
    end

    return {
        results = paginated,
        total = #results,
        page = page,
        page_size = page_size,
        total_pages = math.ceil(#results / page_size)
    }
end

function _M.get_stats()
    return deep_copy(state.stats)
end

-- ============================================================================
-- Compliance Report Functions / 合规报告函数
-- ============================================================================
local function generate_json_report(logs)
    local lines = {"["}
    for i, entry in ipairs(logs) do
        if i > 1 then
            lines[#lines + 1] = ","
        end
        lines[#lines + 1] = '{"id":"' .. entry.id .. '",'
        lines[#lines + 1] = '"timestamp":"' .. format_timestamp(entry.timestamp) .. '",'
        lines[#lines + 1] = '"type":"' .. entry.type .. '",'
        lines[#lines + 1] = '"status":"' .. entry.status .. '",'
        lines[#lines + 1] = '"actor":' .. '{}'
        lines[#lines + 1] = '}'
    end
    lines[#lines + 1] = "]"
    return table.concat(lines)
end

local function generate_csv_report(logs)
    local lines = {"timestamp,type,status,actor_id,target_id"}
    for _, entry in ipairs(logs) do
        local actor_id = entry.actor and entry.actor.user_id or ""
        local target_id = entry.target and entry.target.email or ""
        lines[#lines + 1] = string.format("%s,%s,%s,%s,%s",
            format_timestamp(entry.timestamp),
            entry.type,
            entry.status,
            actor_id,
            target_id)
    end
    return table.concat(lines, "\n")
end

function _M.generate_report(format, filter)
    local query_result = _M.query(filter, {page_size = 10000})
    local logs = query_result.results

    if format == "json" then
        return generate_json_report(logs)
    elseif format == "csv" then
        return generate_csv_report(logs)
    else
        return nil, "Unsupported format: " .. format
    end
end

-- ============================================================================
-- Initialization / 初始化
-- ============================================================================
function _M.init(user_config)
    if user_config then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end

    state.initialized = true
    state.buffer = {}
    state.stats = {
        total_logs = 0,
        total_size = 0,
        flush_count = 0,
        error_count = 0
    }

    -- Log initialization / 记录初始化
    log_event(EventType.SYSTEM_START, EventStatus.SUCCESS,
        {system = "audit_logger"},
        {version = _M._VERSION})

    return _M
end

function _M.shutdown()
    if not state.initialized then
        return false
    end

    -- Flush remaining logs / 刷新剩余日志
    if #state.buffer > 0 then
        -- Would write to file here / 会在此处写入文件
        state.buffer = {}
    end

    -- Log shutdown / 记录关闭
    log_event(EventType.SYSTEM_STOP, EventStatus.SUCCESS,
        {system = "audit_logger"},
        nil)

    state.initialized = false
    return true
end

function _M.is_initialized()
    return state.initialized
end

function _M.get_config()
    return deep_copy(config)
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
