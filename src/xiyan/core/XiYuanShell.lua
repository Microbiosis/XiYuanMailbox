--[[
XiYuanShell.lua — 跨平台系统调用抽象 (Rust ext.sys 优先 + Lua shell 降级)
汐源邮箱 - 潮汐之源，连接无限

架构:
  运行在 Rust 二进制内 → ext.sys (纯 Rust stdlib, 零 shell)
  独立 Lua 测试环境 → shell 命令降级

所有模块通过本模块执行系统调用。
]]

local Shell = {}

-- ══════════════════════════════════════════════
-- 后端选择 (模块加载时一次性)
-- ══════════════════════════════════════════════

local _sys = nil  -- ext.bindings.sys (Rust 后端) 或 nil

do
    local ok, mod = pcall(require, "ext.bindings.sys")
    if ok and mod then _sys = mod end
end

-- ══════════════════════════════════════════════
-- 平台检测
-- ══════════════════════════════════════════════

local _cached_os = nil

function Shell.os()
    if _cached_os then return _cached_os end
    if _sys then
        _cached_os = _sys:os_name()
    else
        local sep = package.config:sub(1, 1)
        if sep == "\\" then _cached_os = "windows"
        else
            local ok, h = pcall(io.popen, "uname -s 2>/dev/null", "r")
            if ok and h then
                local n = h:read("*l")
                h:close()
                if n then
                    n = n:lower()
                    if n == "darwin" then _cached_os = "macos"
                    elseif n == "linux" then
                        _cached_os = os.getenv("TERMUX_VERSION") and "android" or "linux"
                    else _cached_os = "linux" end
                else _cached_os = "linux" end
            else _cached_os = "linux" end
        end
    end
    return _cached_os
end

function Shell.is_windows() return Shell.os() == "windows" end
function Shell.is_macos()   return Shell.os() == "macos" end
function Shell.is_linux()   return Shell.os() == "linux" end
function Shell.is_android() return Shell.os() == "android" end
function Shell.is_unix()    return Shell.os() ~= "windows" end

-- ══════════════════════════════════════════════
-- 文件系统 (Rust 优先)
-- ══════════════════════════════════════════════

function Shell.file_size(path)
    if _sys then return _sys:file_size(path) or 0 end
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    local cmd = Shell.is_macos() and ("stat -f %%z " .. q) or ("stat -c %%s " .. q)
    local h = io.popen(cmd, "r")
    if h then local r = h:read("*l"); h:close(); return tonumber(r) or 0 end
    return 0
end

function Shell.file_mtime(path)
    if _sys then return _sys:file_mtime(path) or 0 end
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    local cmd = Shell.is_macos() and ("stat -f %%m " .. q) or ("stat -c %%Y " .. q)
    local h = io.popen(cmd, "r")
    if h then local r = h:read("*l"); h:close(); return tonumber(r) or 0 end
    return 0
end

function Shell.exists(path)
    if _sys then return _sys:exists(path) end
    local f = io.open(path, "r")
    if f then f:close(); return true end
    return false
end

function Shell.is_dir(path)
    if _sys then return _sys:is_dir(path) end
    local f = io.open(path, "r")
    if f then f:close() end
    if Shell.is_windows() then
        local h = io.popen('if exist "' .. path:gsub("/", "\\") .. '\\" (echo yes) else (echo no)', "r")
        if h then local r = h:read("*l"); h:close(); return r == "yes" end
    end
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    local h = io.popen("test -d " .. q .. " 2>/dev/null && echo yes || echo no", "r")
    if h then local r = h:read("*l"); h:close(); return r == "yes" end
    return false
end

function Shell.is_file(path)
    if _sys then return _sys:is_file(path) end
    local f = io.open(path, "r")
    if f then f:close(); return true end
    return false
end

function Shell.mkdir(path)
    if _sys then return _sys:mkdir(path) end
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    if Shell.is_windows() then
        os.execute('mkdir "' .. path .. '" 2>nul')
    else
        os.execute("mkdir -p " .. q .. " 2>/dev/null")
    end
end

function Shell.remove(path)
    if _sys then return _sys:remove(path) end
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    if Shell.is_windows() then
        os.execute('rmdir /s /q "' .. path .. '" 2>nul')
    else
        os.execute("rm -rf " .. q .. " 2>/dev/null")
    end
end

function Shell.list_dir(path)
    if _sys then
        local tbl = _sys:list_dir(path)
        local result = {}
        for i = 1, #tbl do result[i] = tbl[i] end
        return result
    end
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    local cmd = Shell.is_windows()
        and ('dir /b "%s" 2>nul'):format(path:gsub("/", "\\"))
        or ("ls -1 " .. q .. " 2>/dev/null")
    local h = io.popen(cmd, "r")
    if not h then return {} end
    local result = {}
    for line in h:lines() do result[#result + 1] = line end
    h:close()
    return result
end

-- ══════════════════════════════════════════════
-- 系统信息 (Rust 优先)
-- ══════════════════════════════════════════════

function Shell.home_dir()
    if _sys then return _sys:home_dir() end
    return os.getenv("HOME") or os.getenv("USERPROFILE") or "."
end

function Shell.temp_dir()
    if _sys then return _sys:temp_dir() end
    return os.getenv("TMPDIR") or os.getenv("TEMP") or "/tmp"
end

function Shell.cwd()
    if _sys then return _sys:cwd() end
    if Shell.is_windows() then
        local h = io.popen("cd", "r")
        if h then local r = h:read("*l"); h:close(); return r or "." end
    end
    local h = io.popen("pwd 2>/dev/null", "r")
    if h then local r = h:read("*l"); h:close(); return r or "." end
    return "."
end

function Shell.cpu_count()
    if _sys then return _sys:cpu_count() end
    return tonumber(os.getenv("NUMBER_OF_PROCESSORS")) or 1
end

function Shell.env(name)
    if _sys then return _sys:env(name) end
    return os.getenv(name)
end

-- ══════════════════════════════════════════════
-- Shell 命令 (仅降级用)
-- ══════════════════════════════════════════════

function Shell.null_redirect()
    return Shell.is_windows() and ">NUL 2>&1" or ">/dev/null 2>&1"
end

function Shell.quiet(cmd)
    return Shell.is_windows() and (cmd .. " >NUL 2>&1") or (cmd .. " >/dev/null 2>&1")
end

function Shell.exec(cmd)
    return os.execute(cmd) == 0
end

function Shell.exec_quiet(cmd)
    return Shell.exec(Shell.quiet(cmd))
end

function Shell.popen(cmd, mode)
    local ok, handle = pcall(io.popen, cmd, mode or "r")
    if ok and handle then return handle end
    return nil
end

function Shell.read_line(cmd)
    local h = Shell.popen(cmd)
    if not h then return nil end
    local r = h:read("*l")
    h:close()
    return r
end

return Shell
