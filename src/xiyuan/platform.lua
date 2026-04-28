--[[
    XiYuan Mail - Platform Detection
    汐源邮箱 - 平台检测

    Unified cross-platform compatibility layer.
    统一跨平台兼容层。
]]
local _M = {}
local _VERSION = "1.0"

-- ============================================================================
-- Platform Detection / 平台检测
-- ============================================================================

--- Detect current platform
--- @return string "linux", "macos", "windows", "bsd"
function _M.detect()
    local uname = io.popen("uname -s 2>/dev/null", "r"):read("*a") or ""
    uname = uname:gsub("%s+", ""):lower()

    if uname:find("linux") then
        return "linux"
    elseif uname:find("darwin") then
        return "macos"
    elseif uname:find("mingw") or uname:find("msys") or uname:find("windows") then
        return "windows"
    elseif uname:find("bsd") then
        return "bsd"
    else
        return "unknown"
    end
end

--- Check if running on specific platform
--- @param platform string Platform name
--- @return boolean Is platform
function _M.is(platform)
    return _M.detect() == platform
end

--- Shorthand checks
_M.is_linux = function() return _M.is("linux") end
_M.is_macos = function() return _M.is("macos") end
_M.is_windows = function() return _M.is("windows") end
_M.is_bsd = function() return _M.is("bsd") end

-- ============================================================================
-- Path Utilities / 路径工具
-- ============================================================================

local sep = package.config:sub(1, 1)
_M.sep = sep
_M.path_sep = sep == "\\" and ";" or ":"

--- Normalize path separator
--- @param path string Path
--- @return string Normalized path
function _M.normalize_path(path)
    if sep == "\\" then
        path = path:gsub("/", "\\")
    else
        path = path:gsub("\\", "/")
    end
    return path
end

--- Join path parts
--- @param ... string Path parts
--- @return string Joined path
function _M.join(...)
    local parts = {...}
    local result = table.concat(parts, sep)
    result = result:gsub(sep .. "+", sep)
    return result
end

--- Get home directory
--- @return string Home path
function _M.home()
    if sep == "\\" then
        return os.getenv("USERPROFILE") or os.getenv("HOME") or "C:\\"
    else
        return os.getenv("HOME") or "/root"
    end
end

--- Get config directory
--- @return string Config path
function _M.config_dir()
    local name = "xiyuan"
    if sep == "\\" then
        return _M.home() .. "\\AppData\\Local\\" .. name
    elseif _M.is("macos") then
        return _M.home() .. "/Library/Application Support/" .. name
    else
        return _M.home() .. "/.config/" .. name
    end
end

--- Get data directory
--- @return string Data path
function _M.data_dir()
    if sep == "\\" then
        return os.getenv("LOCALAPPDATA") or _M.home() .. "\\AppData\\Local"
    else
        return _M.home() .. "/.local/share"
    end
end

-- ============================================================================
-- File System / 文件系统
-- ============================================================================

--- Check if file exists
--- @param path string File path
--- @return boolean Exists
function _M.exists(path)
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

--- Read file
--- @param path string File path
--- @return string|nil Content
function _M.read(path)
    local f = io.open(path, "r")
    if f then
        local content = f:read("*a")
        f:close()
        return content
    end
    return nil
end

--- Write file
--- @param path string File path
--- @param content string Content
--- @return boolean Success
function _M.write(path, content)
    local f = io.open(path, "w")
    if f then
        f:write(content)
        f:close()
        return true
    end
    return false
end

--- Create directory
--- @param path string Directory path
--- @return boolean Success
function _M.mkdir(path)
    if sep == "\\" then
        return os.execute('mkdir "' .. path .. '" > nul 2>&1') == 0
    else
        return os.execute('mkdir -p "' .. path .. '"') == 0
    end
end

-- ============================================================================
-- Process / 进程
-- ============================================================================

--- Sleep for seconds
--- @param sec number Seconds
function _M.sleep(sec)
    if sep == "\\" then
        os.execute("ping -n " .. (sec + 1) .. " 127.0.0.1 > nul")
    else
        os.execute("sleep " .. sec)
    end
end

--- Get PID
--- @return number Process ID
function _M.pid()
    if sep == "\\" then
        return tonumber(os.getenv("PID")) or 0
    else
        return tonumber(os.execute("echo $PPID"))
    end
end

-- ============================================================================
-- Network / 网络
-- ============================================================================

--- Check network availability
--- @return boolean Online
function _M.online()
    if sep == "\\" then
        return os.execute("ping -n 1 8.8.8.8 > nul 2>&1") == 0
    else
        return os.execute("ping -c 1 8.8.8.8 > /dev/null 2>&1") == 0
    end
end

-- ============================================================================
-- System Info / 系统信息
-- ============================================================================

--- Get system info
--- @return table System info
function _M.info()
    return {
        platform = _M.detect(),
        separator = sep,
        lua_version = _VERSION,
        home = _M.home(),
        config_dir = _M.config_dir(),
        data_dir = _M.data_dir(),
        online = _M.online(),
    }
end

return _M
