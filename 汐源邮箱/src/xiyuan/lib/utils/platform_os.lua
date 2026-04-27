--[[
    Platform - OS Detection Module
    平台 - 操作系统检测模块

    Lua 5.5 Features Used:
    - pcall - 安全命令执行

    操作系统和架构检测功能

    Author: Microbiosis (明微)
]]
local _M = {}
-- ============================================================================
-- OS Detection Functions / 操作系统检测函数
-- ============================================================================
--[[
    Get system architecture using LuaJIT's jit.arch (Security Enhancement)
    使用LuaJIT的jit.arch获取系统架构（安全增强）
    Falls back to uname on Unix systems with pcall protection
    在Unix系统上使用带pcall保护的uname命令作为回退

    @return string Architecture name / 架构名称
        - x86, x64, arm, arm64, mips, riscv, unknown

    Author: Microbiosis (明微)
]]
function _M.get_arch()
    -- Security Enhancement: First try LuaJIT's built-in architecture detection
    -- 安全增强：优先使用LuaJIT内置架构检测
    if jit and jit.arch then
        local arch = jit.arch:lower()

        if arch:find("x86") then
            return arch
        elseif arch:find("arm") then
            return arch
        elseif arch:find("mips") then
            return "mips"
        end
    end

    -- Fallback for Unix systems using uname with pcall protection
    -- 使用带pcall保护的uname命令作为回退
    local SEP = package.config:sub(1, 1)
    if SEP ~= "\\" then
        local ok, handle = pcall(io.popen, "uname -m 2>/dev/null")
        if ok and handle then
            local result = handle:read("*a"):lower():gsub("%s+", "")
            handle:close()

            if result:find("x86_64") or result:find("amd64") then
                return "x64"
            elseif result:find("i386") or result:find("i686") or result:find("x86") then
                return "x86"
            elseif result:find("arm64") or result:find("aarch64") then
                return "arm64"
            elseif result:find("arm") then
                return "arm"
            elseif result:find("mips") then
                return "mips"
            elseif result:find("riscv") then
                return "riscv"
            end
        end
    end

    -- Windows fallback using environment variables
    -- Windows使用环境变量回退
    if os.getenv("PROCESSOR_ARCHITECTURE") then
        local arch = os.getenv("PROCESSOR_ARCHITECTURE"):lower()
        if arch:find("amd64") or arch:find("x64") then
            return "x64"
        elseif arch:find("x86") or arch:find("i386") then
            return "x86"
        elseif arch:find("arm") then
            return "arm64"  -- Modern Windows ARM
        end
    end

    return "unknown"
end
--[[
    Get operating system name using cross-platform methods (Security Enhancement)
    使用跨平台方法获取操作系统名称（安全增强）

    @return string OS name / 操作系统名称
        - windows, linux, macos, bsd, unix, unknown

    Author: Microbiosis (明微)
]]
function _M.get_os()
    -- Security Enhancement: Try LuaJIT's jit.os first (most reliable)
    -- 安全增强：优先使用LuaJIT的jit.os（最可靠）
    if jit and jit.os then
        local os = jit.os:lower()

        if os:find("windows") then
            return "windows"
        elseif os:find("linux") then
            return "linux"
        elseif os:find("macosx") or os:find("osx") then
            return "macos"
        elseif os:find("bsd") then
            return "bsd"
        else
            return "unix"
        end
    end

    -- Security Enhancement: Use pcall to protect command execution
    -- 安全增强：使用pcall保护命令执行
    -- Try uname on Unix systems / Unix系统尝试uname
    local SEP = package.config:sub(1, 1)
    if SEP ~= "\\" then
        local ok, handle = pcall(io.popen, "uname -s 2>/dev/null")
        if ok and handle then
            local result = handle:read("*a"):lower()
            handle:close()

            if result:find("linux") then
                return "linux"
            elseif result:find("darwin") then
                return "macos"
            elseif result:find("bsd") then
                return "bsd"
            end
        end
    end

    -- Windows detection using environment variables
    -- 使用环境变量检测Windows
    if os.getenv("WINDIR") or os.getenv("windir") then
        return "windows"
    end

    return "unknown"
end
--[[
    判断是否是 Windows
    @return boolean 是否是 Windows
]]
function _M.is_windows()
    return _M.get_os() == "windows"
end
--[[
    判断是否是 Linux
    @return boolean 是否是 Linux
]]
function _M.is_linux()
    return _M.get_os() == "linux"
end
--[[
    判断是否是 macOS
    @return boolean 是否是 macOS
]]
function _M.is_macos()
    return _M.get_os() == "macos"
end
--[[
    判断是否是 Unix 系统
    @return boolean 是否是 Unix 系统
]]
function _M.is_unix()
    local os = _M.get_os()
    return os == "linux" or os == "macos" or os == "bsd" or os == "unix"
end
--[[
    获取空设备路径 (跨平台)
    @return string 空设备路径
        - Windows: NUL
        - Unix/Linux/macOS: /dev/null
]]
function _M.null_device()
    if _M.is_windows() then
        return "NUL"
    else
        return "/dev/null"
    end
end
--[[
    获取ping命令 (跨平台)
    @param count number ping次数
    @param host string 目标主机，默认为127.0.0.1
    @return string ping命令
]]
function _M.ping_cmd(count, host)
    host = host or "127.0.0.1"
    if _M.is_windows() then
        return "ping -n " .. count .. " " .. host .. " > NUL 2>&1"
    else
        return "ping -c " .. count .. " " .. host .. " > /dev/null 2>&1"
    end
end
--[[
    获取sleep命令 (跨平台)
    @param seconds number 秒数
    @return string sleep命令
]]
function _M.sleep_cmd(seconds)
    if _M.is_windows() then
        return "ping -n " .. (seconds + 1) .. " 127.0.0.1 > NUL 2>&1"
    else
        return "sleep " .. seconds
    end
end
--[[
    Cross-platform sleep function (Native Lua implementation)
    跨平台sleep函数（原生Lua实现）

    Uses os.execute with platform-specific commands to achieve sleep.
    Uses platform.sleep_cmd internally for cross-platform compatibility.

    @param seconds number Seconds to sleep / 睡眠秒数

    Author: Microbiosis (明微)
]]
function _M.sleep(seconds)
    -- Validate input / 验证输入
    if not seconds or type(seconds) ~= "number" or seconds <= 0 then
        return false
    end

    -- Use native sleep if available / 如果有原生sleep则使用
    local ok = pcall(os.execute, _M.sleep_cmd(seconds))
    return ok ~= false and ok ~= nil
end
--[[
    命令重定向到空设备 (跨平台)
    @return string 重定向字符串
]]
function _M.devnull_redirect()
    if _M.is_windows() then
        return "> NUL 2>&1"
    else
        return "> /dev/null 2>&1"
    end
end
--[[
    获取系统信息
    @return table 系统信息
]]
function _M.get_system_info()
    return {
        os = _M.get_os(),
        arch = _M.get_arch(),
        sep = package.config:sub(1, 1),
        eol = package.config:sub(1, 1) == "\\" and "\r\n" or "\n"
    }
end
--[[
    检查依赖是否存在
    @param cmd string 命令名
    @return boolean 是否存在
]]
function _M.command_exists(cmd)
    local check_cmd
    if _M.is_windows() then
        check_cmd = 'where ' .. cmd .. ' >nul 2>nul'
    else
        check_cmd = 'which ' .. cmd .. ' >/dev/null 2>&1'
    end

    local ok, result = pcall(os.execute, check_cmd)
    return ok and (result == 0)
end
--[[
    获取 Lua 版本
    @return string Lua 版本
]]
function _M.get_lua_version()
    return _VERSION or "Unknown"
end
--[[
    检查是否有 LuaJIT
    @return boolean 是否有 LuaJIT
]]
function _M.has_luajit()
    return jit ~= nil
end
--[[
    DNS 查询
    DNS lookup
    @param hostname string 主机名 / Hostname
    @return string IP 地址 / IP address
]]
function _M.dns_lookup(hostname)
    if _M.is_windows() then
        local output = _M.execute_silent('nslookup ' .. hostname)
        return output:match("Address:%s*([%d%.]+)") or ""
    else
        local output = _M.execute_silent('dig +short ' .. hostname)
        if output and output ~= "" then
            return output:match("^([%d%.]+)") or ""
        end
        -- Fallback to nslookup
        output = _M.execute_silent('nslookup ' .. hostname)
        return output:match("Address:%s*([%d%.]+)") or ""
    end
end
return _M
