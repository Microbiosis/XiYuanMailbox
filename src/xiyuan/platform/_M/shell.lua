--[[
    xiyuan.platform._M.shell
    跨平台Shell命令执行工具
    安全封装 os.execute / io.popen

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}

-- ============================================================================
-- Platform Detection / 平台检测
-- ============================================================================
local IS_WINDOWS = package.config:sub(1, 1) == "\\"

-- ============================================================================
-- Safe Command Execution / 安全命令执行
-- ============================================================================
--- 检查命令是否存在
function _M.which(cmd)
    if IS_WINDOWS then
        local handle = io.popen('where ' .. cmd .. " 2>NUL")
        if handle then
            local result = handle:read("*a")
            handle:close()
            return result ~= "" and result:gsub("%s+$", "") or nil
        end
    else
        local handle = io.popen("which " .. cmd .. " 2>/dev/null")
        if handle then
            local result = handle:read("*a")
            handle:close()
            return result ~= "" and result:gsub("%s+$", "") or nil
        end
    end
    return nil
end

function _M.command_exists(cmd)
    return _M.which(cmd) ~= nil
end

-- ============================================================================
-- Command Execution / 命令执行
-- ============================================================================
--- 执行命令，返回输出和退出码
function _M.exec(cmd)
    local handle = io.popen(cmd .. " 2>&1")
    if not handle then
        return nil, -1
    end

    local output = handle:read("*a")
    local status = handle:close()

    -- 清理输出
    output = output and output:gsub("%s+$", "") or ""

    -- 简化：返回输出和成功状态
    return output, status and 0 or 1
end

--- 执行命令，仅返回成功/失败
function _M.run(cmd)
    local result = os.execute(cmd)
    return result == 0 or result == true
end

--- 执行命令，静默模式
function _M.quiet(cmd)
    if IS_WINDOWS then
        return os.execute(cmd .. " > NUL 2>&1") == 0
    else
        return os.execute(cmd .. " > /dev/null 2>&1") == 0
    end
end

-- ============================================================================
-- Shell-specific Commands / Shell特定命令
-- ============================================================================
--- 获取Shell类型
function _M.get_shell()
    if IS_WINDOWS then
        return "cmd"
    end

    -- 检查当前Shell
    local shell = os.getenv("SHELL") or ""
    if shell:match("bash") then
        return "bash"
    elseif shell:match("zsh") then
        return "zsh"
    elseif shell:match("sh") then
        return "sh"
    end

    return "sh"
end

--- 执行Shell脚本
function _M.run_script(script, interpreter)
    interpreter = interpreter or (IS_WINDOWS and "cmd" or "bash")
    local cmd

    if interpreter == "cmd" then
        cmd = script
    else
        cmd = interpreter .. ' -c "' .. script:gsub('"', '\\"') .. '"'
    end

    return _M.run(cmd)
end

-- ============================================================================
-- Process Control / 进程控制
-- ============================================================================
--- 获取进程ID
function _M.getpid()
    if IS_WINDOWS then
        return tonumber(os.getenv("PID")) or 0
    else
        local handle = io.popen("echo $$")
        if handle then
            local pid = handle:read("*a"):match("%d+")
            handle:close()
            return tonumber(pid) or 0
        end
    end
    return 0
end

--- 获取父进程ID
function _M.getppid()
    if IS_WINDOWS then
        return 0
    else
        local handle = io.popen("echo $PPID")
        if handle then
            local pid = handle:read("*a"):match("%d+")
            handle:close()
            return tonumber(pid) or 0
        end
    end
    return 0
end

--- Sleep
function _M.sleep(seconds)
    if IS_WINDOWS then
        os.execute("timeout /t " .. seconds .. " /nobreak > NUL 2>&1")
    else
        os.execute("sleep " .. seconds)
    end
end

--- 毫秒级Sleep
function _M.usleep(microseconds)
    if IS_WINDOWS then
        os.execute("ping -n 2 127.0.0.1 > NUL 2>&1")
    else
        os.execute("usleep " .. microseconds)
    end
end

-- ============================================================================
-- Environment Variables / 环境变量
-- ============================================================================
--- 获取所有环境变量
function _M.getenv_all()
    local env = {}

    if IS_WINDOWS then
        local handle = io.popen("set")
        if handle then
            for line in handle:lines() do
                local key, value = line:match("^([^=]+)=(.*)$")
                if key then
                    env[key] = value
                end
            end
            handle:close()
        end
    else
        local handle = io.popen("env")
        if handle then
            for line in handle:lines() do
                local key, value = line:match("^([^=]+)=(.*)$")
                if key then
                    env[key] = value
                end
            end
            handle:close()
        end
    end

    return env
end

--- 设置环境变量
function _M.setenv(key, value)
    if not key then
        return false
    end

    if value then
        if IS_WINDOWS then
            return _M.quiet('setx ' .. key .. ' "' .. value .. '"')
        else
            return _M.run('export ' .. key .. '="' .. value .. '"')
        end
    else
        return _M.unsetenv(key)
    end
end

--- 取消设置环境变量
function _M.unsetenv(key)
    if not key then
        return false
    end

    if IS_WINDOWS then
        return _M.quiet('reg delete HKCU\\Environment /v ' .. key .. ' 2>NUL')
    else
        return _M.run("unset " .. key)
    end
end

-- ============================================================================
-- System Information / 系统信息
-- ============================================================================
--- 获取CPU核心数
function _M.cpu_count()
    if IS_WINDOWS then
        local handle = io.popen("echo %NUMBER_OF_PROCESSORS%")
        if handle then
            local count = handle:read("*a"):match("%d+")
            handle:close()
            return tonumber(count) or 1
        end
    else
        local handle = io.popen("nproc 2>/dev/null || echo 1")
        if handle then
            local count = handle:read("*a"):match("%d+")
            handle:close()
            return tonumber(count) or 1
        end
    end
    return 1
end

--- 获取主机名
function _M.hostname()
    if IS_WINDOWS then
        local handle = io.popen("hostname")
        if handle then
            local name = handle:read("*a"):match("[^%s]+")
            handle:close()
            return name
        end
    else
        local handle = io.popen("hostname")
        if handle then
            local name = handle:read("*a"):match("[^%s]+")
            handle:close()
            return name
        end
    end
    return "unknown"
end

--- 获取用户名
function _M.username()
    if IS_WINDOWS then
        return os.getenv("USERNAME") or "unknown"
    else
        return os.getenv("USER") or os.getenv("LOGNAME") or "unknown"
    end
end

-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M
