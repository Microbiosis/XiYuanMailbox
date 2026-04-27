--[[
    xiyuan.platform.runtime
    运行时检测模块
    检测操作系统和依赖库可用性
]]
local _M = {}
-- 缓存检测结果
local _cache = {}
--- 检测操作系统
function _M.os()
    if _cache.os then return _cache.os end

    local raw_os = "Unknown"

    -- 优先使用 LuaJIT
    if jit and jit.os then
        raw_os = jit.os
    else
        -- Lua 5.3+: 通过文件系统特征判断
        -- 检查 /proc/version (Linux)
        local f = io.open("/proc/version", "r")
        if f then
            local content = f:read("*a")
            f:close()
            if content:match("Linux") then
                raw_os = "Linux"
            end
        end

        -- 检查 /etc/os-release (Linux/macOS)
        if raw_os == "Unknown" then
            f = io.open("/etc/os-release", "r")
            if f then
                local content = f:read("*a")
                f:close()
                if content:match("Darwin") or content:match("macOS") then
                    raw_os = "Darwin"
                elseif content:match("Ubuntu") or content:match("Debian") or
                       content:match("CentOS") or content:match("Red Hat") or
                       content:match("Fedora") or content:match("Alpine") then
                    raw_os = "Linux"
                end
            end
        end

        -- 检查 Windows 特有文件
        if raw_os == "Unknown" then
            f = io.open("C:\\Windows\\System32", "r")
            if f then
                f:close()
                raw_os = "Windows"
            end
        end

        -- 检查 macOS 特有文件
        if raw_os == "Unknown" then
            f = io.open("/System/Library/CoreServices", "r")
            if f then
                f:close()
                raw_os = "Darwin"
            end
        end

        -- 检查 PATH 环境变量
        if raw_os == "Unknown" then
            local path_env = os.getenv("PATH") or ""
            if path_env:match("linux") then
                raw_os = "Linux"
            elseif path_env:match("darwin") then
                raw_os = "Darwin"
            elseif path_env:match("windows") or path_env:match("System32") then
                raw_os = "Windows"
            end
        end
    end

    local os_map = {
        Windows = "windows",
        WindowsNT = "windows",
        Linux = "linux",
        BSD = "bsd",
        Mac = "macos",
        OSX = "macos",
        Darwin = "macos",
        POSIX = "linux",  -- 常见POSIX默认为linux
    }

    _cache.os = os_map[raw_os] or "unknown"
    return _cache.os
end
--- 检测 LuaFileSystem 是否可用
function _M.has_lfs()
    if _cache.has_lfs ~= nil then return _cache.has_lfs end

    local ok, lfs = pcall(require, "lfs")
    _cache.has_lfs = ok and lfs ~= nil
    return _cache.has_lfs
end
--- 检测 LuaLanes 是否可用
function _M.has_lanes()
    if _cache.has_lanes ~= nil then return _cache.has_lanes end

    local ok, lanes = pcall(require, "lanes")
    _cache.has_lanes = ok and lanes ~= nil
    return _cache.has_lanes
end
--- 检测是否为 Windows
function _M.is_windows()
    return _M.os() == "windows"
end
--- 检测是否为 Linux/macOS
function _M.is_unix()
    local os = _M.os()
    return os == "linux" or os == "macos" or os == "bsd"
end
--- 获取系统路径分隔符
function _M.path_sep()
    if _M.is_windows() then
        return "\\"
    end
    return "/"
end
--- 获取系统行尾符
function _M.line_ending()
    if _M.is_windows() then
        return "\r\n"
    end
    return "\n"
end
--- 强制安装缺失的依赖
function _M.require_lfs()
    if not _M.has_lfs() then
        error("请安装 LuaFileSystem:\n  luarocks install luafilesystem")
    end
    return require("lfs")
end
function _M.require_lanes()
    if not _M.has_lanes() then
        error("请安装 LuaLanes:\n  luarocks install lanes")
    end
    return require("lanes")
end
--- 打印诊断信息
function _M.diagnose()
    print("=== 运行时诊断 ===")
    print(string.format("操作系统: %s", _M.os()))
    print(string.format("LuaFileSystem: %s", _M.has_lfs() and "✓ 可用" or "✗ 缺失"))
    print(string.format("LuaLanes: %s", _M.has_lanes() and "✓ 可用" or "✗ 缺失"))
    print("==================")
end
return _M
