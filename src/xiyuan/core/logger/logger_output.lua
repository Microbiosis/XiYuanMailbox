--[[
    Logger Output Module
    输出处理（文件、控制台、syslog）
]]
local _M = {}

-- ============================================================================
-- Dependencies / 依赖
-- ============================================================================
local logger_core = require("xiyuan.core.logger.logger_core")
local logger_formatter = require("xiyuan.core.logger.logger_formatter")

-- ============================================================================
-- State References / 状态引用
-- ============================================================================
local state = logger_core.state

-- ============================================================================
-- Log Output Function / 日志输出函数
-- ============================================================================
function _M.do_log(level, level_name, module, message, data)
    -- Format message
    local formatted_msg = logger_formatter.format_message(message, data)
    local timestamp = os.date("%Y-%m-%d %H:%M:%S")
    local log_line = string.format("[%s] [%s] [%s] %s", timestamp, level_name, module or "root", formatted_msg)

    -- Get config
    local config = state.config or {}

    -- Console output
    if config.console ~= false then
        local color = ""
        if level >= logger_core.LogLevel.ERROR then color = "\27[31m" -- red
        elseif level >= logger_core.LogLevel.WARN then color = "\27[33m" -- yellow
        elseif level >= logger_core.LogLevel.INFO then color = "\27[32m" -- green
        end
        local reset = "\27[0m"
        print(color .. log_line .. reset)
    end

    -- File output
    if config.file then
        local file_path = config.file
        if file_path then
            local ok, err = pcall(function()
                local f = io.open(file_path, "a")
                if f then
                    f:write(log_line .. "\n")
                    f:close()
                end
            end)
            if not ok then
                print("[Logger] File write error: " .. tostring(err))
            end
        end
    end
end

-- ============================================================================
-- Configure Logger / 配置日志
-- ============================================================================
function _M.configure(config)
    state.config = config or {}
end

-- ============================================================================
-- Close File Handles / 关闭文件句柄
-- ============================================================================
function _M.close()
    for _, handle in pairs(state.file_handles) do
        if handle and handle.close then
            pcall(handle.close, handle)
        end
    end
    state.file_handles = {}
end

return _M
