--[[
    运行时检测模块 / Runtime Detection Module

    自动检测操作系统、Lua 版本和可用库
    Auto-detect OS, Lua version and available libraries

    Lua 版本支持：
    - Lua 5.5: 标准兼容（推荐）
    - Lua 5.4/5.3/5.2/5.1: 标准兼容
    - LuaJIT: Lua 5.1 兼容

    Lua 5.5 特性使用：
    - math.tointeger() - 整数转换
    - math.type() - 类型检测
    - utf8.len() - UTF-8 长度
    - 位运算 (& | ~ << >>) - Lua 5.5 内置

    @module xiyuan.platform.runtime
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 平台信息
--------------------------------------------------------------------------------

local platform = {
    os = nil,           -- "linux", "macos", "windows", "bsd", "unknown"
    arch = nil,         -- "x64", "x86", "arm", "unknown"
    lua_version = nil,   -- "5.1", "5.2", "5.3", "5.4", "5.5"
    lua_jit = false,    -- LuaJIT 标志
    lua_numversion = 0,  -- 数值版本号 (505, 506, etc.)
    has_lfs = false,    -- LuaFileSystem
    has_lanes = false,  -- LuaLanes
    lanes_version = nil, -- LuaLanes 版本
    detected = false    -- 是否已检测
}

--------------------------------------------------------------------------------
-- 内部函数
--------------------------------------------------------------------------------

-- 检测操作系统
local function detect_os()
    local raw = _G.jit and _G.jit.os or nil
                  or os.getenv("OS")
                  or ""

    raw = raw:lower()

    if raw:match("windows") or raw:match("win32") then
        return "windows"
    elseif raw:match("linux") then
        return "linux"
    elseif raw:match("macos") or raw:match("darwin") or raw:match("osx") then
        return "macos"
    elseif raw:match("bsd") or raw:match("freebsd") then
        return "bsd"
    end

    -- 通过文件系统检测
    if package.config:sub(1,1) == "\\" then
        return "windows"
    elseif io and io.popen then
        local handle = io.popen("uname -s 2>/dev/null")
        if handle then
            local result = handle:read("*a"):lower()
            handle:close()
            if result:match("linux") then return "linux" end
            if result:match("darwin") then return "macos" end
            if result:match("bsd") then return "bsd" end
        end
    end

    return "unknown"
end

-- 检测架构
local function detect_arch()
    local raw = _G.jit and _G.jit.arch or ""
    raw = raw:lower()

    if raw:match("x64") or raw:match("x86_64") or raw:match("amd64") then
        return "x64"
    elseif raw:match("x86") or raw:match("i386") or raw:match("i686") then
        return "x86"
    elseif raw:match("arm") then
        return "arm"
    elseif raw:match("aarch64") then
        return "arm64"
    end

    return "unknown"
end

-- 检测 Lua 版本
local function detect_lua_version()
    -- LuaJIT 报告 _VERSION 为 Lua 5.1
    if _G.jit then
        local numversion = tonumber(_G.jit.version:match("(%d+%.%d+)")) or 5.1
        return "5.1", numversion, true
    end

    local version = _VERSION or "Unknown"
    local numversion = 0

    -- 解析版本号
    local major, minor = version:match("Lua (%d+)%.(%d+)")
    if major and minor then
        numversion = tonumber(major) * 100 + tonumber(minor)
    end

    -- Lua 版本处理
    if numversion >= 505 then
        return "5.5", numversion, false
    elseif numversion >= 504 then
        return "5.4", numversion, false
    elseif numversion >= 503 then
        return "5.3", numversion, false
    elseif numversion >= 502 then
        return "5.2", numversion, false
    else
        return "5.1", numversion, false
    end
end

-- 检测 LuaFileSystem
local function detect_lfs()
    -- 优先使用项目内 libs/_lfs.lua，兼容系统 lfs
    local ok, lfs = pcall(require, "_lfs")
    if not ok then
        ok, lfs = pcall(require, "lfs")
    end
    if ok and lfs then
        return true, lfs
    end
    return false, nil
end

-- 检测 LuaLanes
local function detect_lanes()
    -- 保存原始路径
    local orig_cpath = package.cpath
    local orig_path = package.path

    -- 设置 LuaLanes 路径
    local script_dir = debug.getinfo(1, "S").source:match("@(.*)")
    if script_dir then
        script_dir = script_dir:match("(.*/)") or "."
        package.cpath = script_dir .. "/?.so;" .. orig_cpath
        package.path = script_dir .. "/?.lua;" .. orig_path
    end

    local ok, lanes = pcall(require, "lanes")
    if not ok then
        package.cpath = orig_cpath
        package.path = orig_path
        return false, nil, nil
    end

    package.cpath = orig_cpath
    package.path = orig_path

    local version = lanes and lanes.version or "3.16.0"
    return true, lanes, version
end

--------------------------------------------------------------------------------
-- 公开函数
--------------------------------------------------------------------------------

--[[
    检测运行时环境
    @param force boolean 是否强制重新检测
]]
function _M.detect(force)
    if platform.detected and not force then
        return
    end

    platform.os = detect_os()
    platform.arch = detect_arch()
    platform.lua_version, platform.lua_numversion, platform.lua_jit = detect_lua_version()
    platform.has_lfs, _ = detect_lfs()
    platform.has_lanes, _, platform.lanes_version = detect_lanes()
    platform.detected = true
end

--[[
    获取操作系统
    @return string "linux", "macos", "windows", "bsd", "unknown"
]]
function _M.os()
    if not platform.detected then _M.detect() end
    return platform.os
end

--[[
    获取架构
    @return string "x64", "x86", "arm", "unknown"
]]
function _M.arch()
    if not platform.detected then _M.detect() end
    return platform.arch
end

--[[
    获取 Lua 版本字符串
    @return string "5.1", "5.2", "5.3", "5.4", "5.5"
]]
function _M.lua_version()
    if not platform.detected then _M.detect() end
    return platform.lua_version
end

--[[
    获取 Lua 数值版本
    @return number 505, 506, etc.
]]
function _M.lua_numversion()
    if not platform.detected then _M.detect() end
    return platform.lua_numversion
end

--[[
    检查是否使用 LuaJIT
    @return boolean
]]
function _M.has_jit()
    if not platform.detected then _M.detect() end
    return platform.lua_jit
end

--[[
    检查 Lua 版本 >= 5.5
    @return boolean
]]
function _M.is_lua55()
    if not platform.detected then _M.detect() end
    return platform.lua_numversion >= 505
end

--[[
    检查是否使用 LuaFileSystem
    @return boolean
]]
function _M.has_lfs()
    if not platform.detected then _M.detect() end
    return platform.has_lfs
end

--[[
    获取 LuaFileSystem 模块
    @return table|nil lfs 模块
]]
function _M.get_lfs()
    if not platform.detected then _M.detect() end
    if platform.has_lfs then
        -- 优先使用项目内 libs/_lfs.lua，兼容系统 lfs
        local ok, lfs = pcall(require, "_lfs")
        if not ok then
            ok, lfs = pcall(require, "lfs")
        end
        if ok then return lfs end
    end
    return nil
end

--[[
    检查是否使用 LuaLanes
    @return boolean
]]
function _M.has_lanes()
    if not platform.detected then _M.detect() end
    return platform.has_lanes
end

--[[
    获取 LuaLanes 版本
    @return string|nil 版本号
]]
function _M.lanes_version()
    if not platform.detected then _M.detect() end
    return platform.lanes_version
end

--[[
    获取 LuaLanes 模块
    @return table|nil lanes 模块
]]
function _M.get_lanes()
    if not platform.detected then _M.detect() end
    if platform.has_lanes then
        local orig_cpath = package.cpath
        local orig_path = package.path
        local script_dir = debug.getinfo(1, "S").source:match("@(.*)")
        if script_dir then
            script_dir = script_dir:match("(.*/)") or "."
            package.cpath = script_dir .. "/?.so;" .. orig_cpath
            package.path = script_dir .. "/?.lua;" .. orig_path
        end
        local ok, lanes = pcall(require, "lanes")
        package.cpath = orig_cpath
        package.path = orig_path
        if ok then return lanes end
    end
    return nil
end

--[[
    检查是否为 Windows
    @return boolean
]]
function _M.is_windows()
    if not platform.detected then _M.detect() end
    return platform.os == "windows"
end

--[[
    检查是否为 Unix/Linux/macOS/BSD
    @return boolean
]]
function _M.is_unix()
    if not platform.detected then _M.detect() end
    return platform.os ~= "windows" and platform.os ~= "unknown"
end

--[[
    检查是否为 macOS
    @return boolean
]]
function _M.is_macos()
    if not platform.detected then _M.detect() end
    return platform.os == "macos"
end

--[[
    检查是否为 Linux
    @return boolean
]]
function _M.is_linux()
    if not platform.detected then _M.detect() end
    return platform.os == "linux"
end

--[[
    检查是否为 BSD
    @return boolean
]]
function _M.is_bsd()
    if not platform.detected then _M.detect() end
    return platform.os == "bsd"
end

--[[
    获取路径分隔符
    @return string "/" 或 "\\"
]]
function _M.path_sep()
    if not platform.detected then _M.detect() end
    if platform.os == "windows" then
        return "\\"
    else
        return "/"
    end
end

--[[
    获取行结束符
    @return string "\n" 或 "\r\n"
]]
function _M.line_ending()
    if not platform.detected then _M.detect() end
    if platform.os == "windows" then
        return "\r\n"
    else
        return "\n"
    end
end

--[[
    获取环境变量
    @param name string 变量名
    @return string|nil 值
]]
function _M.getenv(name)
    return os.getenv(name)
end

--[[
    获取平台信息表
    @return table 完整信息
]]
function _M.info()
    if not platform.detected then _M.detect() end
    return {
        os = platform.os,
        arch = platform.arch,
        lua_version = platform.lua_version,
        lua_numversion = platform.lua_numversion,
        lua_jit = platform.lua_jit,
        has_lfs = platform.has_lfs,
        has_lanes = platform.has_lanes,
        lanes_version = platform.lanes_version,
        path_sep = _M.path_sep(),
        line_ending = _M.line_ending():gsub("\n", "\\n"):gsub("\r", "\\r")
    }
end

--[[
    获取 LuaFileSystem 对象
    @return userdata lfs 对象
]]
function _M.lfs()
    return _M.get_lfs()
end

--------------------------------------------------------------------------------
-- Lua 5.5 兼容辅助函数
--------------------------------------------------------------------------------

--[[
    检查值是否为整数 (Lua 5.5 math.type)
    @param v any 值
    @return boolean
]]
function _M.is_integer(v)
    return math.type(v) == "integer"
end

--[[
    检查值是否为浮点数 (Lua 5.5 math.type)
    @param v any 值
    @return boolean
]]
function _M.is_float(v)
    return math.type(v) == "float"
end

--[[
    安全转换为整数 (Lua 5.5 math.tointeger)
    @param v any 值
    @return number|nil 整数或 nil
]]
function _M.to_integer(v)
    return math.tointeger(v)
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
