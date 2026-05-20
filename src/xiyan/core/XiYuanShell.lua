--[[
XiYuanShell.lua — XiYuan Mailbox 跨平台 Shell 抽象层 (唯一权威源)
汐源邮箱 - 潮汐之源，连接无限

所有模块通过本模块执行系统调用。禁止裸 io.popen / os.execute。

架构:
  模块 → Shell.exec / Shell.popen / Shell.stat → 平台自动适配

Source: AGENTS.md §2.1 — 跨平台开发规范
]]

local Shell = {}

-- ══════════════════════════════════════════════
-- 平台检测 (模块加载时缓存)
-- ══════════════════════════════════════════════

local _OS = nil  -- "windows" | "macos" | "linux" | "android"

local function detect_os()
    if _OS then return _OS end
    local sep = package.config:sub(1, 1)
    if sep == "\\" then _OS = "windows"; return _OS end

    -- Unix-like: 检测 macOS vs Linux
    local handle = io.popen("uname -s 2>/dev/null", "r")
    if handle then
        local name = handle:read("*l")
        handle:close()
        if name then
            name = name:lower()
            if name == "darwin" then _OS = "macos"; return _OS end
            if name == "linux" then
                -- 检测 Android (Termux)
                if os.getenv("TERMUX_VERSION") then _OS = "android"; return _OS end
                _OS = "linux"; return _OS
            end
        end
    end
    -- 回退
    local home = os.getenv("HOME") or ""
    if home:match("^/Users/") then _OS = "macos"; return _OS end
    _OS = "linux"
    return _OS
end

function Shell.os()       return detect_os() end
function Shell.is_windows() return detect_os() == "windows" end
function Shell.is_macos()   return detect_os() == "macos" end
function Shell.is_linux()   return detect_os() == "linux" end
function Shell.is_android() return detect_os() == "android" end
function Shell.is_unix()    return detect_os() ~= "windows" end

-- ══════════════════════════════════════════════
-- 命令构建 — 平台特定前缀/后缀
-- ══════════════════════════════════════════════

--- stderr 抑制重定向符
function Shell.null_redirect()
    if Shell.is_windows() then return "2>&1" end -- >NUL 不适用, 用 2>&1 兼容
    return "2>/dev/null"
end

--- 静默执行: 命令 + 抑制所有输出
function Shell.quiet(cmd)
    if Shell.is_windows() then return cmd .. " >NUL 2>&1" end
    return cmd .. " >/dev/null 2>&1"
end

-- ══════════════════════════════════════════════
-- 执行命令
-- ══════════════════════════════════════════════

--- 同步执行命令 (os.execute 封装, 自动平台适配)
--- @return boolean 是否成功
function Shell.exec(cmd)
    if Shell.is_windows() then
        -- Windows: 用 cmd /c 确保重定向生效
        return os.execute("cmd /c " .. cmd) == 0
    end
    return os.execute(cmd) == 0
end

--- 执行命令并静默 (自动抑制 stderr/stdout)
function Shell.exec_quiet(cmd)
    return Shell.exec(Shell.quiet(cmd))
end

--- 安全的 io.popen (pcall 保护 + 自动模式)
--- @return handle|nil
function Shell.popen(cmd, mode)
    mode = mode or "r"
    local ok, handle = pcall(io.popen, cmd, mode)
    if ok and handle then return handle end
    return nil
end

--- popen + 读取全部输出
--- @return string|nil
function Shell.read_all(cmd)
    local h = Shell.popen(cmd)
    if not h then return nil end
    local result = h:read("*a")
    h:close()
    return result
end

--- popen + 读取一行
function Shell.read_line(cmd)
    local h = Shell.popen(cmd)
    if not h then return nil end
    local result = h:read("*l")
    h:close()
    return result
end

-- ══════════════════════════════════════════════
-- 文件系统操作 (跨平台)
-- ══════════════════════════════════════════════

--- 文件大小
function Shell.file_size(path)
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    local cmd
    if Shell.is_windows() then
        cmd = 'dir /b "' .. path:gsub("/", "\\") .. '"'
    elseif Shell.is_macos() then
        cmd = "stat -f %z " .. q
    else
        cmd = "stat -c %s " .. q
    end
    local result = Shell.read_line(cmd)
    return tonumber(result) or 0
end

--- 文件修改时间
function Shell.file_mtime(path)
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    local cmd
    if Shell.is_windows() then
        cmd = 'for %I in ("' .. path .. '") do @echo %~tI'
    elseif Shell.is_macos() then
        cmd = "stat -f %m " .. q
    else
        cmd = "stat -c %Y " .. q
    end
    local result = Shell.read_line(cmd)
    return tonumber(result) or 0
end

--- 检查路径是否存在
function Shell.exists(path)
    local f = io.open(path, "r")
    if f then f:close(); return true end
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    local result = Shell.read_line("test -d " .. q .. " " .. Shell.null_redirect() .. " && echo yes || echo no")
    return result == "yes"
end

--- 检查是否为目录
function Shell.is_dir(path)
    local ok_lfs, lfs = pcall(require, "lfs")
    if ok_lfs and lfs and lfs.attributes then
        local attr = lfs.attributes(path)
        if attr then return attr.mode == "directory" end
    end
    if Shell.is_windows() then
        return Shell.read_line('if exist "' .. path:gsub("/", "\\") .. '\\" (echo yes) else (echo no)') == "yes"
    end
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    return Shell.read_line("test -d " .. q .. " " .. Shell.null_redirect() .. " && echo yes || echo no") == "yes"
end

--- 创建目录
function Shell.mkdir(path)
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    if Shell.is_windows() then
        return Shell.exec_quiet('mkdir "' .. path .. '"')
    end
    return Shell.exec_quiet("mkdir -p " .. q)
end

--- 列出目录内容
function Shell.list_dir(path)
    local q = "'" .. path:gsub("'", "'\\''") .. "'"
    local cmd = Shell.is_windows()
        and ('dir /b "%s" 2>nul'):format(path:gsub("/", "\\"))
        or ("ls -1 %s " .. Shell.null_redirect()):format(q)
    return Shell.read_all(cmd)
end

--- 获取 CPU 核心数
function Shell.cpu_count()
    if Shell.is_windows() then
        local n = tonumber(os.getenv("NUMBER_OF_PROCESSORS")) or 1
        return n
    elseif Shell.is_macos() then
        return tonumber(Shell.read_line("sysctl -n hw.ncpu " .. Shell.null_redirect())) or 1
    else
        return tonumber(Shell.read_line("nproc " .. Shell.null_redirect())) or 1
    end
end

--- 获取总内存 (KB)
function Shell.total_memory()
    if Shell.is_windows() then
        return 0  -- Windows 需 WMI, 暂不支持
    elseif Shell.is_macos() then
        local mem = Shell.read_line("sysctl -n hw.memsize " .. Shell.null_redirect())
        return mem and math.floor(tonumber(mem) / 1024) or 0
    else
        local line = Shell.read_line("cat /proc/meminfo " .. Shell.null_redirect() .. " | head -1")
        if line then
            local kb = line:match("(%d+)")
            return tonumber(kb) or 0
        end
        return 0
    end
end

--- 获取当前工作目录
function Shell.cwd()
    if Shell.is_windows() then
        return Shell.read_line("cd") or "."
    end
    return Shell.read_line("pwd " .. Shell.null_redirect()) or "."
end

return Shell
