--[[
    进程管理模块 / Process Management Module

    提供跨平台的进程管理接口
    Cross-platform process management

    @module xiyuan.platform.process
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 内部引用
--------------------------------------------------------------------------------

local runtime = require("xiyuan.platform.runtime")

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

local WINDOWS = runtime.is_windows()

--------------------------------------------------------------------------------
-- 进程信息
--------------------------------------------------------------------------------

--[[
    获取当前进程 ID
    @return number 进程 ID
]]
function _M.getpid()
    if WINDOWS then
        local handle = io.popen("echo %PROCESSOR_IDENTIFIER%")
        if handle then
            handle:close()
        end
        -- Windows: 使用系统调用
        return tonumber(os.getenv("PROCESSOR_IDENTIFIER") or "0"):match("%d+") or 0
    else
        -- Unix: 使用 pid
        local handle = io.popen("echo $PPID")
        if handle then
            local pid = handle:read("*a"):match("%d+")
            handle:close()
            return tonumber(pid) or 0
        end
        return 0
    end
end

--[[
    获取父进程 ID
    @return number 父进程 ID
]]
function _M.getppid()
    if WINDOWS then
        return 0
    else
        local handle = io.popen("echo $PPID")
        if handle then
            local pid = handle:read("*a"):match("%d+")
            handle:close()
            return tonumber(pid) or 0
        end
        return 0
    end
end

--[[
    获取当前进程的环境变量
    @return table 环境变量表
]]
function _M.env()
    return os.getenv or {}
end

--[[
    检查进程是否运行
    @param pid number 进程 ID
    @return boolean 是否运行
]]
function _M.is_running(pid)
    if not pid then return false end
    pid = tonumber(pid)
    if not pid or pid <= 0 then return false end

    if WINDOWS then
        local cmd = 'tasklist /FI "PID eq ' .. pid .. '" 2>nul'
        local handle = io.popen(cmd)
        if not handle then return false end
        local output = handle:read("*a")
        handle:close()
        return output:match(tostring(pid)) ~= nil
    else
        local cmd = "kill -0 " .. pid .. " 2>/dev/null"
        return os.execute(cmd) == 0
    end
end

--[[
    睡眠（秒，支持小数）
    @param seconds number 秒数
]]
function _M.sleep(seconds)
    if WINDOWS then
        os.execute("ping -n " .. (seconds + 1) .. " 127.0.0.1 >nul 2>&1")
    else
        os.execute("sleep " .. seconds)
    end
end

--[[
    高精度睡眠（纳秒，仅 Unix）
    @param nanoseconds number 纳秒数
]]
function _M.nsleep(nanoseconds)
    if WINDOWS then
        _M.sleep(nanoseconds / 1e9)
    else
        -- 使用 timespec
        local sec = math.floor(nanoseconds / 1e9)
        local nsec = nanoseconds % 1e9
        os.execute("sleep " .. string.format("%d.%09d", sec, nsec))
    end
end

--[[
    获取系统运行时间
    @return number 秒数
]]
function _M.uptime()
    if WINDOWS then
        local handle = io.popen("systeminfo | findstr /C:\"System Up Time\"")
        if not handle then return 0 end
        local output = handle:read("*a")
        handle:close()
        local minutes = output:match("(%d+)")
        return (tonumber(minutes) or 0) * 60
    else
        local handle = io.popen("cat /proc/uptime 2>/dev/null")
        if not handle then return 0 end
        local output = handle:read("*a")
        handle:close()
        local uptime = output:match("([^%s]+)")
        return tonumber(uptime) or 0
    end
end

--[[
    获取系统负载（仅 Unix）
    @return table {1min, 5min, 15min}
]]
function _M.loadavg()
    if WINDOWS then
        return {0, 0, 0}
    else
        local handle = io.popen("cat /proc/loadavg 2>/dev/null")
        if not handle then return {0, 0, 0} end
        local output = handle:read("*a")
        handle:close()
        local l1, l5, l15 = output:match("([^%s]+)%s+([^%s]+)%s+([^%s]+)")
        return {
            tonumber(l1) or 0,
            tonumber(l5) or 0,
            tonumber(l15) or 0
        }
    end
end

--[[
    获取内存使用情况
    @return table {total, used, free}
]]
function _M.memory()
    if WINDOWS then
        local handle = io.popen("systeminfo | findstr /C:\"Physical Memory\"")
        if not handle then return {total = 0, used = 0, free = 0} end
        local output = handle:read("*a")
        handle:close()
        -- 解析 Windows 内存信息
        local total = output:match("Total:%s*([%d,]+)")
        local avail = output:match("Available:%s*([%d,]+)")
        total = tonumber((total or "0"):gsub(",", "")) or 0
        local avail = tonumber((avail or "0"):gsub(",", "")) or 0
        return {
            total = total,
            used = total - avail,
            free = avail
        }
    else
        local handle = io.popen("cat /proc/meminfo 2>/dev/null")
        if not handle then return {total = 0, used = 0, free = 0} end
        local output = handle:read("*a")
        handle:close()
        local total = output:match("MemTotal:%s+([%d]+)")
        local free = output:match("MemAvailable:%s+([%d]+)")
        total = tonumber(total) or 0
        free = tonumber(free) or 0
        return {
            total = total * 1024,  -- KB to bytes
            used = (total - free) * 1024,
            free = free * 1024
        }
    end
end

return _M
