---
--- 汐源邮箱日志级别定义
---

local xiyuan_log_level = {}

-- ============================================
-- 日志级别常量
-- ============================================

local LEVELS = {
    TRACE = 0,
    DEBUG = 1,
    INFO = 2,
    WARN = 3,
    ERROR = 4,
    FATAL = 5,
    OFF = 6,
}

xiyuan_log_level.LEVELS = LEVELS

-- ============================================
-- 级别名称映射
-- ============================================

local LEVEL_NAMES = {
    [0] = "TRACE",
    [1] = "DEBUG",
    [2] = "INFO",
    [3] = "WARN",
    [4] = "ERROR",
    [5] = "FATAL",
    [6] = "OFF",
}

local LEVEL_COLORS = {
    TRACE = "\27[90m",   -- 灰色
    DEBUG = "\27[36m",   -- 青色
    INFO = "\27[32m",    -- 绿色
    WARN = "\27[33m",    -- 黄色
    ERROR = "\27[31m",   -- 红色
    FATAL = "\27[35m",   -- 紫色
    OFF = "\27[0m",       -- 重置
}

local COLOR_RESET = "\27[0m"

-- ============================================
-- 级别工具函数
-- ============================================

--- 获取级别的数值
function xiyuan_log_level.value(level_name)
    local name = type(level_name) == "string" and level_name:upper() or nil
    return LEVELS[name] or LEVELS.INFO
end

--- 获取级别的名称
function xiyuan_log_level.name(level_value)
    return LEVEL_NAMES[level_value] or "INFO"
end

--- 获取级别的颜色代码
function xiyuan_log_level.color(level_name)
    local name = type(level_name) == "string" and level_name:upper() or "INFO"
    return LEVEL_COLORS[name] or ""
end

--- 获取颜色重置代码
function xiyuan_log_level.color_reset()
    return COLOR_RESET
end

--- 检查级别是否应该被记录
function xiyuan_log_level.should_log(level_name, min_level_name)
    local level = xiyuan_log_level.value(level_name)
    local min_level = xiyuan_log_level.value(min_level_name)
    return level >= min_level
end

--- 解析大小字符串为字节数
function xiyuan_log_level.parse_size(size_str)
    if type(size_str) == "number" then
        return size_str
    end

    size_str = size_str or "0"
    local num = tonumber(size_str:match("^%d+")) or 0
    local unit = size_str:upper():match("[A-Z]+$") or ""

    local multipliers = {
        B = 1,
        KB = 1024,
        MB = 1024 * 1024,
        GB = 1024 * 1024 * 1024,
    }

    return num * (multipliers[unit] or 1)
end

--- 格式化字节数为可读字符串
function xiyuan_log_level.format_size(bytes)
    if bytes < 1024 then
        return bytes .. "B"
    elseif bytes < 1024 * 1024 then
        return string.format("%.2fKB", bytes / 1024)
    elseif bytes < 1024 * 1024 * 1024 then
        return string.format("%.2fMB", bytes / (1024 * 1024))
    else
        return string.format("%.2fGB", bytes / (1024 * 1024 * 1024))
    end
end

return xiyuan_log_level
