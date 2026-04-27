--[[
    Logger Module - Main Entry
    日志模块 - 主入口
    Provides advanced logging with file persistence, rotation, compression,
    remote logging (syslog), structured JSON format, and delayed alerts.
    提供带有文件持久化、轮转、压缩、远程日志(syslog)、
    结构化JSON格式和延迟告警的增强日志功能。

    Submodules:
    - logger_core: Core constants, utilities, and state
    - logger_formatter: Message formatting (JSON, template)
    - logger_output: Output handling (file, console, syslog)
    - logger_config: Configuration management
]]
-- ============================================================================
-- Load submodules / 加载子模块
-- ============================================================================
local logger_core = require("xiyuan.core.logger.logger_core")
local logger_formatter = require("xiyuan.core.logger.logger_formatter")
local logger_output = require("xiyuan.core.logger.logger_output")
local logger_config = require("xiyuan.core.logger.logger_config")
-- ============================================================================
-- Re-export core functions / 重导出核心函数
-- ============================================================================
local _M = {
    _VERSION = logger_core._VERSION,
    _AUTHOR = logger_core._AUTHOR,
    LogLevel = logger_core.LogLevel,
    LevelName = logger_core.LevelName
}
-- Copy all exported functions from core
for k, v in pairs(logger_core) do
    _M[k] = v
end
-- ============================================================================
-- Logging Methods / 日志方法
-- ============================================================================
local LogLevel = logger_core.LogLevel
function _M.debug(message, module, data)
    logger_output.do_log(LogLevel.DEBUG, "DEBUG", module, message, data)
end
function _M.info(message, module, data)
    logger_output.do_log(LogLevel.INFO, "INFO", module, message, data)
end
function _M.warn(message, module, data)
    logger_output.do_log(LogLevel.WARN, "WARN", module, message, data)
end
function _M.warning(message, module, data)
    _M.warn(message, module, data)
end
function _M.error(message, module, data)
    logger_output.do_log(LogLevel.ERROR, "ERROR", module, message, data)
end
function _M.fatal(message, module, data)
    logger_output.do_log(LogLevel.FATAL, "FATAL", module, message, data)
end
-- ============================================================================
-- Utility Methods / 工具方法
-- ============================================================================
_M.json_value = logger_formatter.json_value
_M.dump_data = logger_core.dump_data
function _M.get_logger(module_name)
    return {
        debug = function(msg, data) _M.debug(msg, module_name, data) end,
        info = function(msg, data) _M.info(msg, module_name, data) end,
        warn = function(msg, data) _M.warn(msg, module_name, data) end,
        warning = function(msg, data) _M.warn(msg, module_name, data) end,
        error = function(msg, data) _M.error(msg, module_name, data) end,
        fatal = function(msg, data) _M.fatal(msg, module_name, data) end
    }
end
-- ============================================================================
-- Configuration Methods / 配置方法
-- ============================================================================
_M.configure = logger_output.configure
_M.load_config = logger_config.load
_M.validate_config = logger_config.validate
_M.merge_config = logger_config.merge

return _M
