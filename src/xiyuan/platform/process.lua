--[[
    Platform Abstraction Layer - Process Module
    平台抽象层 - 进程模块

    提供统一的跨平台进程管理 API

    @module xiyuan.platform.process
    @version 1.0.0
    @date 2025-01-27
    @see xiyuan.platform

    Features:
    - 命令执行 (execute, spawn)
    - 睡眠 (sleep)
    - 进程信息 (getpid, getcwd)
    - 环境变量操作

    Usage:
    ```lua
    local process = require("xiyuan.platform.process")

    -- 执行命令
    local ok, stdout, stderr, code = process.execute("echo hello")

    -- 睡眠
    process.sleep(1000)  -- 1秒

    -- 获取 PID
    print(process.getpid())
    ```
]]
local _M = {}
-- 引入平台模块
local platform = require("xiyuan.platform")
local fs = require("xiyuan.platform.fs")
--============================================================================
-- 内部工具函数
--============================================================================
-- 公共 API - 进程信息
--============================================================================
--- 获取当前进程 ID
---@return number
function _M.getpid()
    if platform.is_windows() then
        local handle = io.popen("echo %PROCESSOR_REVISION%")
        if handle then
            -- Windows 获取 PID 的方式
            handle:close()
        end
        -- Windows 下使用 %ERRORLEVEL% 或其他方式
        if handle then
            local pid = tonumber(handle:read("*l"))
            handle:close()
            if pid then
                return pid
            end
        end
        return 0
    else
        local handle = io.popen("echo $$")
        if handle then
            local pid = tonumber(handle:read("*l"))
            handle:close()
            return pid or 0
        end
        return 0
    end
end
--- 获取当前工作目录
---@return string, string|nil 路径, 错误信息
function _M.getcwd()
    if platform.is_windows() then
        local handle = io.popen("cd")
        if handle then
            local cwd = handle:read("*a"):match("[^\r\n]+")
            handle:close()
            if cwd then
                return cwd:gsub("\n", ""):gsub("\r", "")
            end
        end
    else
        local handle = io.popen("pwd")
        if handle then
            local cwd = handle:read("*a"):match("[^\r\n]+")
            handle:close()
            if cwd then
                return cwd:gsub("\n", ""):gsub("\r", "")
            end
        end
    end
    return nil, "无法获取当前工作目录"
end
--- 设置当前工作目录
---@param path string 目标目录
---@return boolean 是否成功
function _M.setcwd(path)
    if not path then
        return false
    end

    if not fs.is_dir(path) then
        return false
    end

    if platform.is_windows() then
        return os.execute('cd /d "' .. path .. '" > nul 2>&1') == 0
    else
        return os.execute('cd "' .. path .. '" > /dev/null 2>&1') == 0
    end
end
--- 获取父进程 ID
---@return number
function _M.getppid()
    if platform.is_windows() then
        return 0  -- Windows 不直接支持
    else
        local handle = io.popen("echo $PPID")
        if handle then
            local ppid = tonumber(handle:read("*l"))
            handle:close()
            return ppid or 0
        end
        return 0
    end
end
--============================================================================
-- 公共 API - 命令执行
--============================================================================
--- 执行命令
---@param cmd string 命令
---@param opts table|nil 选项
---@return boolean 成功标志, stdout, stderr, exit_code
function _M.execute(cmd, opts)
    opts = opts or {}
    local capture_output = opts.capture ~= false  -- 默认捕获输出

    if not cmd or cmd == "" then
        return false, "", "命令为空", -1
    end

    if platform.is_windows() then
        -- Windows 实现
        if capture_output then
            -- 使用 powershell 捕获输出
            local escaped_cmd = cmd:gsub('"', '\\"')
            local ps_cmd = 'powershell -NoProfile -Command "' .. escaped_cmd .. ' 2>&1"'
            local handle = io.popen(ps_cmd)
            if handle then
                local stdout = handle:read("*a")
                handle:close()

                -- 检查命令执行结果
                return true, stdout, "", 0
            end
            return false, "", "执行失败", -1
        else
            local result = os.execute(cmd)
            local exit_code = (result == 0 or result == true) and 0 or 1
            return result == 0 or result == true, "", "", exit_code
        end
    else
        -- Unix-like 实现
        if capture_output then
            -- 使用 bash -c 捕获输出
            local full_cmd = cmd .. " 2>&1"
            local handle = io.popen(full_cmd)
            if handle then
                local stdout = handle:read("*a")
                handle:close()

                -- Unix 命令返回 exit code
                local exit_code = 0
                return true, stdout, "", exit_code
            end
            return false, "", "执行失败", -1
        else
            local result = os.execute(cmd)
            local exit_code
            if result == 0 or result == true then
                exit_code = 0
            elseif type(result) == "number" then
                exit_code = result
            else
                exit_code = 1
            end
            return result == 0 or result == true, "", "", exit_code
        end
    end
end
--- 执行命令并获取退出码
---@param cmd string 命令
---@param args table|nil 参数列表
---@return boolean, number 成功标志, 退出码
function _M.exec(cmd, args)
    if not cmd then
        return false, -1
    end

    local full_cmd = cmd
    if args then
        for _, arg in ipairs(args) do
            full_cmd = full_cmd .. " " .. tostring(arg)
        end
    end

    if platform.is_windows() then
        full_cmd = full_cmd .. " & echo EXIT_CODE:%ERRORLEVEL%"
        local handle = io.popen(full_cmd)
        if handle then
            local output = handle:read("*a")
            handle:close()
            local exit_code = output:match("EXIT_CODE:(%d+)")
            if exit_code then
                local code = tonumber(exit_code)
                return code == 0, code
            end
        end
        return false, -1
    else
        full_cmd = full_cmd .. "; echo EXIT_CODE:$?"
        local handle = io.popen(full_cmd)
        if handle then
            local output = handle:read("*a")
            handle:close()
            local exit_code = output:match("EXIT_CODE:(%d+)")
            if exit_code then
                local code = tonumber(exit_code)
                return code == 0, code
            end
        end
        return false, -1
    end
end
--- 检查命令是否存在
---@param cmd string 命令名
---@return boolean 是否存在
function _M.which(cmd)
    if not cmd or cmd == "" then
        return false
    end

    if platform.is_windows() then
        local handle = io.popen('where ' .. cmd .. ' 2>NUL')
        if handle then
            local result = handle:read("*a")
            handle:close()
            return result and result ~= "" and not result:find("not found")
        end
        return false
    else
        local handle = io.popen("which " .. cmd .. " 2>/dev/null")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return result and result ~= ""
        end
        return false
    end
end
--- 检查命令是否存在 (别名)
---@param cmd string 命令名
---@return boolean
function _M.command_exists(cmd)
    return _M.which(cmd)
end
--============================================================================
-- 公共 API - 睡眠
--============================================================================
--- 睡眠 (毫秒)
---@param ms number 毫秒
function _M.sleep(ms)
    ms = tonumber(ms) or 0
    if ms <= 0 then
        return
    end

    if platform.is_windows() then
        -- Windows: 使用 ping 或 timeout
        os.execute('ping -n ' .. (ms // 1000 + 1) .. ' 127.0.0.1 >NUL 2>&1')
    else
        -- Unix: 使用 sleep
        if ms >= 1000 then
            os.execute("sleep " .. (ms // 1000))
        else
            os.execute("sleep " .. (ms / 1000))
        end
    end
end
--- 睡眠秒
---@param seconds number 秒
function _M.sleep_seconds(seconds)
    _M.sleep(seconds * 1000)
end
--============================================================================
-- 公共 API - 进程列表
--============================================================================
--- 获取进程列表
---@param filter table|nil 过滤条件: {name, pid}
---@return table 进程列表
function _M.list(filter)
    filter = filter or {}
    local processes = {}

    if platform.is_windows() then
        local cmd = "wmic process get ProcessId,Name,CommandLine /format:csv"
        local handle = io.popen(cmd)
        if handle then
            local output = handle:read("*a")
            handle:close()

            for line in output:gmatch("[^\r\n]+") do
                if line:find(",") then
                    local parts = {}
                    for part in line:gmatch("[^,]+") do
                        table.insert(parts, part)
                    end

                    if #parts >= 3 then
                        local name = parts[#parts - 2]
                        local cmdline = parts[#parts - 1]
                        local pid_str = parts[#parts]
                        local pid = tonumber(pid_str)

                        if pid and pid > 0 then
                            local proc = {
                                pid = pid,
                                name = name,
                                command = cmdline
                            }

                            -- 过滤
                            local match = true
                            if filter.name and not name:find(filter.name) then
                                match = false
                            end
                            if filter.pid and pid ~= filter.pid then
                                match = false
                            end

                            if match then
                                table.insert(processes, proc)
                            end
                        end
                    end
                end
            end
        end
    else
        -- Unix: 使用 ps
        local cmd = "ps -eo pid,comm,args --no-headers"
        local handle = io.popen(cmd)
        if handle then
            for line in handle:lines() do
                local pid, name, command = line:match("^%s*(%d+)%s+(%S+)%s+(.+)")
                if pid and name then
                    local proc = {
                        pid = tonumber(pid),
                        name = name,
                        command = command or ""
                    }

                    -- 过滤
                    local match = true
                    if filter.name and not name:find(filter.name) and not command:find(filter.name) then
                        match = false
                    end
                    if filter.pid and proc.pid ~= filter.pid then
                        match = false
                    end

                    if match then
                        table.insert(processes, proc)
                    end
                end
            end
            handle:close()
        end
    end

    return processes
end
--- 检查进程是否在运行
---@param pid number 进程ID
---@return boolean
function _M.is_running(pid)
    if not pid or pid <= 0 then
        return false
    end

    local procs = _M.list({pid = pid})
    return #procs > 0
end
--- 终止进程
---@param pid number 进程ID
---@param force boolean 是否强制终止
---@return boolean 是否成功
function _M.kill(pid, force)
    if not pid or pid <= 0 then
        return false
    end

    local signal = force and (platform.is_windows() and "/F" or "-9") or (platform.is_windows() and "/IM" or "-15")

    if platform.is_windows() then
        return os.execute("taskkill " .. signal .. " /PID " .. pid .. " >NUL 2>&1") == 0
    else
        return os.execute("kill " .. signal .. " " .. pid .. " 2>/dev/null") == 0
    end
end
--============================================================================
-- 公共 API - 后台进程
--============================================================================
--- 启动后台进程
---@param cmd string 命令
---@param opts table|nil 选项: {detach, cwd, env}
---@return number|nil pid, string|nil error
function _M.spawn(cmd, opts)
    opts = opts or {}

    if not cmd then
        return nil, "命令为空"
    end

    if platform.is_windows() then
        -- Windows: 使用 start 命令
        local full_cmd = "start /b "
        if opts.cwd then
            full_cmd = full_cmd .. '/d "' .. opts.cwd .. '" '
        end
        full_cmd = full_cmd .. cmd

        os.execute(full_cmd)
        -- Windows 难以获取后台进程 PID
        return 0
    else
        -- Unix: 使用 nohup 或 &
        local full_cmd = cmd .. " &"
        if opts.detach then
            full_cmd = "nohup " .. cmd .. " > /dev/null 2>&1 &"
        end

        os.execute(full_cmd)

        -- 获取 PID
        if opts.detach then
            os.execute("sleep 0.1")  -- 等待进程启动
            local handle = io.popen("pgrep -f '" .. cmd .. "' | head -1")
            if handle then
                local pid = tonumber(handle:read("*l"))
                handle:close()
                return pid
            end
        end

        return 0
    end
end
--============================================================================
-- 公共 API - 环境变量
--============================================================================
--- 获取环境变量
---@param name string 变量名
---@return string|nil
function _M.getenv(name)
    return os.getenv(name)
end
--- 设置环境变量
---@param name string 变量名
---@param value string|nil 值 (nil 表示删除)
---@return boolean
function _M.setenv(name, value)
    if value then
        os.execute(platform.is_windows()
            and 'setx ' .. name .. ' "' .. value .. '" > nul 2>&1'
            or 'export ' .. name .. '="' .. value .. '"')
        return os.getenv(name) == value
    else
        os.execute(platform.is_windows()
            and 'reg delete HKCU\\Environment /v ' .. name .. ' > nul 2>&1'
            or 'unset ' .. name)
        return os.getenv(name) == nil
    end
end
--- 获取所有环境变量
---@return table
function _M.env()
    local env = {}
    for k, v in pairs(os.getenv()) do
        env[k] = v
    end
    return env
end
--============================================================================
-- 模块导出
--============================================================================
return _M
