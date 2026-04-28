--[[
    XiYuan Mail - Platform Detection Module
    汐源邮箱 - 平台检测模块

    Unified cross-platform compatibility layer.
    统一跨平台兼容层。

    Supports:
    - Linux
    - macOS
    - Windows
    - BSD variants

    Features:
    - Platform detection
    - Path utilities
    - File system operations
    - Process management
    - Network utilities

    Author: Microbiosis
    Version: 1.0
]]
local _M = {}
local _VERSION = "1.0"

-- ============================================================================
-- Platform Detection / 平台检测
-- ============================================================================

--- Detect current platform / 检测当前平台
--- @return string Platform name ("linux", "macos", "windows", "bsd") / 平台名称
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

--- Check if running on specific platform / 检查是否运行在特定平台
--- @param platform string Platform name / 平台名称
--- @return boolean Is platform / 是否为该平台
function _M.is(platform)
    return _M.detect() == platform
end

--- Shorthand platform checks / 简写平台检查
_M.is_linux = function() return _M.is("linux") end   -- Is Linux / 是否 Linux
_M.is_macos = function() return _M.is("macos") end   -- Is macOS / 是否 macOS
_M.is_windows = function() return _M.is("windows") end -- Is Windows / 是否 Windows
_M.is_bsd = function() return _M.is("bsd") end       -- Is BSD / 是否 BSD

-- ============================================================================
-- Path Utilities / 路径工具
-- ============================================================================

local sep = package.config:sub(1, 1)  -- Path separator / 路径分隔符
_M.sep = sep                         -- Export separator / 导出分隔符
_M.path_sep = sep == "\\" and ";" or ":"  -- Package path separator / 包路径分隔符

--- Normalize path separator / 标准化路径分隔符
--- @param path string Path to normalize / 要标准化的路径
--- @return string Normalized path / 标准化后的路径
function _M.normalize_path(path)
    if sep == "\\" then
        path = path:gsub("/", "\\")
    else
        path = path:gsub("\\", "/")
    end
    return path
end

--- Join path parts / 连接路径部分
--- @param ... string Path parts / 路径部分
--- @return string Joined path / 连接后的路径
function _M.join(...)
    local parts = {...}
    local result = table.concat(parts, sep)
    result = result:gsub(sep .. "+", sep)
    return result
end

--- Get home directory / 获取主目录
--- @return string Home path / 主目录路径
function _M.home()
    if sep == "\\" then
        return os.getenv("USERPROFILE") or os.getenv("HOME") or "C:\\"
    else
        return os.getenv("HOME") or "/root"
    end
end

--- Get config directory / 获取配置目录
--- @return string Config path / 配置目录路径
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

--- Get data directory / 获取数据目录
--- @return string Data path / 数据目录路径
function _M.data_dir()
    if sep == "\\" then
        return os.getenv("LOCALAPPDATA") or _M.home() .. "\\AppData\\Local"
    else
        return _M.home() .. "/.local/share"
    end
end

--- Get cache directory / 获取缓存目录
--- @return string Cache path / 缓存目录路径
function _M.cache_dir()
    if sep == "\\" then
        return os.getenv("LOCALAPPDATA") .. "\\Temp\\xiyuan"
    else
        return "/tmp/xiyuan"
    end
end

-- ============================================================================
-- File System / 文件系统
-- ============================================================================

--- Check if file exists / 检查文件是否存在
--- @param path string File path / 文件路径
--- @return boolean Exists / 是否存在
function _M.exists(path)
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

--- Read file content / 读取文件内容
--- @param path string File path / 文件路径
--- @return string|nil File content / 文件内容
function _M.read(path)
    local f = io.open(path, "r")
    if f then
        local content = f:read("*a")
        f:close()
        return content
    end
    return nil
end

--- Write content to file / 写入内容到文件
--- @param path string File path / 文件路径
--- @param content string Content to write / 要写入的内容
--- @return boolean Success / 是否成功
function _M.write(path, content)
    local f = io.open(path, "w")
    if f then
        f:write(content)
        f:close()
        return true
    end
    return false
end

--- Append content to file / 追加内容到文件
--- @param path string File path / 文件路径
--- @param content string Content to append / 要追加的内容
--- @return boolean Success / 是否成功
function _M.append(path, content)
    local f = io.open(path, "a")
    if f then
        f:write(content)
        f:close()
        return true
    end
    return false
end

--- Create directory / 创建目录
--- @param path string Directory path / 目录路径
--- @return boolean Success / 是否成功
function _M.mkdir(path)
    if sep == "\\" then
        return os.execute('mkdir "' .. path .. '" > nul 2>&1') == 0
    else
        return os.execute('mkdir -p "' .. path .. '"') == 0
    end
end

--- Remove file / 删除文件
--- @param path string File path / 文件路径
--- @return boolean Success / 是否成功
function _M.remove(path)
    return os.remove(path) ~= nil
end

--- Get file info / 获取文件信息
--- @param path string File path / 文件路径
--- @return table|nil File info / 文件信息
function _M.stat(path)
    local f = io.open(path, "r")
    if f then
        local info = f:seek("set")
        f:close()
        return {size = info}
    end
    return nil
end

-- ============================================================================
-- Process / 进程
-- ============================================================================

--- Sleep for seconds / 休眠指定秒数
--- @param sec number Seconds / 秒数
function _M.sleep(sec)
    if sep == "\\" then
        os.execute("ping -n " .. (sec + 1) .. " 127.0.0.1 > nul")
    else
        os.execute("sleep " .. sec)
    end
end

--- Get process ID / 获取进程 ID
--- @return number Process ID / 进程 ID
function _M.pid()
    if sep == "\\" then
        return tonumber(os.getenv("PID")) or 0
    else
        local f = io.popen("echo $PPID", "r")
        if f then
            local pid = tonumber(f:read("*a"):match("%d+"))
            f:close()
            return pid or 0
        end
        return 0
    end
end

--- Execute command / 执行命令
--- @param cmd string Command / 命令
--- @return number Exit code / 退出码
--- @return string Output / 输出
function _M.execute(cmd)
    local f = io.popen(cmd .. " 2>&1", "r")
    if f then
        local output = f:read("*a")
        f:close()
        return 0, output
    end
    return 1, ""
end

-- ============================================================================
-- Network / 网络
-- ============================================================================

--- Check network availability / 检查网络可用性
--- @return boolean Online / 是否在线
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

--- Get system information / 获取系统信息
--- @return table System info / 系统信息
function _M.info()
    return {
        platform = _M.detect(),           -- Platform / 平台
        separator = sep,                  -- Path separator / 路径分隔符
        lua_version = _VERSION,           -- Lua version / Lua 版本
        home = _M.home(),                 -- Home directory / 主目录
        config_dir = _M.config_dir(),     -- Config directory / 配置目录
        data_dir = _M.data_dir(),         -- Data directory / 数据目录
        online = _M.online(),             -- Online status / 在线状态
    }
end

return _M
