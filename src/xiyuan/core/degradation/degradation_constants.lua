--[[
    Degradation Constants Module - Constants & Enumerations
    降级策略常量模块 - 常量与枚举定义

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Contains all constants, enumerations for the degradation system.
    包含降级系统的所有常量和枚举。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
pcall(require, "xiyuan.core.error_codes")
pcall(require, "xiyuan.core.logger")
-- ============================================================================
-- Enumerations / 枚举定义
-- ============================================================================
-- Degradation levels / 降级级别
local DegradationLevel = {
    NORMAL = "normal",         -- Normal operation / 正常运行
    MILD = "mild",            -- Mild degradation / 轻度降级
    MODERATE = "moderate",    -- Moderate degradation / 中度降级
    SEVERE = "severe",        -- Severe degradation / 重度降级
    CRITICAL = "critical"     -- Critical degradation / 严重降级
}
-- Service types / 服务类型
local ServiceType = {
    AUTH = "auth",             -- Authentication service / 认证服务
    IMAP = "imap",             -- IMAP service / IMAP服务
    POP3 = "pop3",            -- POP3 service / POP3服务
    SMTP = "smtp",             -- SMTP service / SMTP服务
    SSL = "ssl",              -- SSL/TLS service / SSL/TLS服务
    STORAGE = "storage",       -- Storage service / 存储服务
    API = "api"               -- External API service / 外部API服务
}
-- Degradation actions / 降级行为
local DegradationAction = {
    CACHE_FALLBACK = "cache_fallback",     -- Use cached credentials / 使用缓存的凭据
    PROTOCOL_SWITCH = "protocol_switch",   -- Switch to alternative protocol / 切换到备用协议
    INSECURE_MODE = "insecure_mode",      -- Allow insecure connections / 允许不安全连接
    QUEUE_ONLY = "queue_only",            -- Queue only, no delivery / 仅队列，不投递
    DISABLE_FEATURE = "disable_feature",   -- Disable non-essential features / 禁用非核心功能
    READ_ONLY = "read_only"               -- Read-only mode / 只读模式
}
-- Circuit breaker states / 熔断器状态
local CircuitState = {
    CLOSED = "closed",           -- Normal operation, requests flow through / 正常运行，请求通过
    OPEN = "open",              -- Circuit is tripped, requests fail fast / 熔断器跳闸，请求快速失败
    HALF_OPEN = "half_open"     -- Testing if service recovered / 测试服务是否恢复
}
-- Circuit breaker events / 熔断器事件
local CircuitEvent = {
    FAILURE = "failure",         -- A failure occurred / 发生故障
    SUCCESS = "success",         -- A success occurred / 成功
    TIMEOUT = "timeout",         -- A timeout occurred / 发生超时
    RESET = "reset",            -- Manual reset / 手动重置
    STATE_CHANGE = "state_change" -- State changed / 状态变更
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "2.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    Level = DegradationLevel,
    Service = ServiceType,
    Action = DegradationAction,
    CircuitState = CircuitState,
    CircuitEvent = CircuitEvent
}
-- ============================================================================
-- Default Configuration / 默认配置
-- ============================================================================
local default_config = {
    -- Enable degradation / 启用降级
    enabled = true,

    -- Grace period before degradation (seconds) / 降级前的宽限期（秒）
    grace_period = 60,

    -- Thresholds for degradation levels / 降级级别的阈值
    thresholds = {
        mild = 0.25,        -- 25% service availability / 25%服务可用性
        moderate = 0.5,      -- 50% service availability / 50%服务可用性
        severe = 0.75,      -- 75% service availability / 75%服务可用性
        critical = 0.9       -- 90% service availability / 90%服务可用性
    },

    -- Cache settings / 缓存设置
    cache_enabled = true,
    cache_ttl = 3600,       -- Cache TTL in seconds / 缓存TTL（秒）

    -- Protocol fallback settings / 协议回退设置
    enable_imap_to_pop3 = true,      -- Allow IMAP to POP3 fallback / 允许IMAP到POP3回退
    enable_ssl_to_plain = true,      -- Allow SSL to plain fallback / 允许SSL到明文回退

    -- Notification settings / 通知设置
    notify_on_degradation = true,
    notify_on_recovery = true,
    notify_channel = "log",          -- log, email, webhook / 日志、邮件、webhook

    -- Auto recovery settings / 自动恢复设置
    enable_auto_recovery = true,
    recovery_check_interval = 60,    -- Recovery check interval (seconds) / 恢复检查间隔（秒）

    -- Circuit breaker settings / 熔断器设置
    circuit_breaker = {
        enabled = true,
        -- Failure threshold to open circuit / 打开熔断器的故障阈值
        failure_threshold = 5,
        -- Success threshold to close circuit / 关闭熔断器的成功阈值
        success_threshold = 3,
        -- Time window for counting failures (seconds) / 计数故障的时间窗口（秒）
        window_seconds = 60,
        -- Time to wait before trying half-open (seconds) / 尝试半开前等待的时间（秒）
        open_duration = 30,
        -- Timeout for half-open probe requests (seconds) / 半开探测请求超时（秒）
        half_open_timeout = 10,
        -- Enable automatic recovery probe / 启用自动恢复探测
        enable_recovery_probe = true,
        -- Volume threshold for opening circuit / 打开熔断器的量阈值
        volume_threshold = 10
    }
}
_M._M = _M
_M.DegradationLevel = DegradationLevel
_M.ServiceType = ServiceType
_M.DegradationAction = DegradationAction
_M.CircuitState = CircuitState
_M.CircuitEvent = CircuitEvent
_M.default_config = default_config

return _M