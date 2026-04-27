--[[
    Degradation Strategy Module (Enhanced with Circuit Breaker)
    降级策略模块（增强熔断器模式）
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides graceful degradation when core services are unavailable,
    with cache fallback, protocol switching, status notifications,
    and standard circuit breaker pattern implementation.
    提供核心服务不可用时的优雅降级，包括缓存回退、协议切换、状态通知
    和标准熔断器模式实现。

    This is the main entry point that combines all submodules.
    这是组合所有子模块的主入口。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
pcall(require, "xiyuan.core.error_codes")
local ok, _logger = pcall(require, "xiyuan.core.logger")
if not ok then
    _logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Load Submodules / 加载子模块
-- ============================================================================
-- Load constants module / 加载常量模块
local constants = require("xiyuan.core.degradation.degradation_constants")
-- Load circuit breaker module / 加载熔断器模块
local circuit = require("xiyuan.core.degradation.degradation_circuit")
-- Load manager module / 加载管理器模块
local manager = require("xiyuan.core.degradation.degradation_manager")
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "2.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    Level = constants.DegradationLevel,
    Service = constants.ServiceType,
    Action = constants.DegradationAction,
    CircuitState = constants.CircuitState,
    CircuitEvent = constants.CircuitEvent,
    -- Export submodules / 导出子模块
    constants = constants,
    circuit = circuit,
    manager = manager
}
-- ============================================================================
-- Re-export API Functions / 重导出API函数
-- ============================================================================
-- Initialization / 初始化
_M.init = manager.init
-- Circuit breaker / 熔断器
_M.execute_with_circuit = circuit.execute_with_circuit
_M.get_circuit_status = circuit.get_circuit_status
_M.get_all_circuit_statuses = circuit.get_all_circuit_statuses
_M.reset_circuit = circuit.reset_circuit
_M.reset_all_circuits = circuit.reset_all_circuits
-- Service status / 服务状态
_M.report_service_status = manager.report_service_status
_M.record_failure = manager.record_failure
_M.record_success = manager.record_success
_M.get_status = manager.get_status
-- Degradation actions / 降级行为
_M.is_action_active = manager.is_action_active
_M.get_cached_credentials = manager.get_cached_credentials
_M.cache_credentials = manager.cache_credentials
_M.get_protocol_fallback = manager.get_protocol_fallback
_M.check_insecure_mode = manager.check_insecure_mode
_M.is_read_only = manager.is_read_only
_M.is_queue_only = manager.is_queue_only
-- Recovery / 恢复
_M.run_recovery_check = manager.run_recovery_check
-- Callbacks / 回调
_M.register_notify_callback = manager.register_notify_callback
_M.unregister_notify_callback = manager.unregister_notify_callback
-- Statistics / 统计
_M.get_stats = manager.get_stats
_M.get_history = manager.get_history
-- Configuration / 配置
_M.set_config = manager.set_config
_M.get_config = manager.get_config
-- Maintenance / 维护
_M.clear_cache = manager.clear_cache
_M.reset = manager.reset
-- Lifecycle / 生命周期
_M.shutdown = manager.shutdown
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
