--[[
    跨平台动态库加载器
    自动检测并加载最佳可用实现

    使用方式:
        local loader = require("xiyuan.libs.platform_loader")

        -- 加载网络库
        local socket = loader.load_socket()
        local ssl = loader.load_ssl()

        -- 检查平台支持
        print(loader.get_report())

    加载优先级:
        1. 内置动态库 (.so/.dll)
        2. 系统安装的库
        3. 纯 Lua 回退 (如有)
]]

local _M = {
    _VERSION = "v1.0.0",
}

--------------------------------------------------------------------------------
-- 平台检测
--------------------------------------------------------------------------------
local SEP = package.config:sub(1, 1)
local IS_WINDOWS = SEP == "\\"

function _M.is_windows()
    return IS_WINDOWS
end

function _M.is_linux()
    return not IS_WINDOWS
end

function _M.is_macos()
    if IS_WINDOWS then return false end
    local handle = io.popen("uname -s 2>/dev/null")
    if handle then
        local result = handle:read("*a"):match("^%s*(.-)%s*$")
        handle:close()
        return result == "Darwin"
    end
    return false
end

function _M.get_separator()
    return SEP
end

--------------------------------------------------------------------------------
-- 路径处理
--------------------------------------------------------------------------------
local function join_path(...)
    local parts = {...}
    local result = {}
    for _, part in ipairs(parts) do
        if part and part ~= "" then
            part = part:gsub("[\\/]+", SEP):gsub("[\\/]$", "")
            result[#result + 1] = part
        end
    end
    return table.concat(result, SEP)
end

function _M.join(...)
    return join_path(...)
end

--------------------------------------------------------------------------------
-- 动态库查找
--------------------------------------------------------------------------------
local function find_library(name)
    -- 搜索路径
    local search_paths = {
        -- 项目内置库
        "./src/xiyuan/libs",
        "./libs",
        -- LuaRocks 安装路径
        "/usr/local/share/lua/5.5",
        "/usr/share/lua/5.5",
        "/usr/local/share/lua/5.1",
        "/usr/share/lua/5.1",
        -- Windows LuaRocks
        os.getenv("LUA_ROCKS_PATH") or "",
        "C:\\Program Files\\LuaRocks\\share\\lua\\5.5",
        "C:\\Program Files\\LuaRocks\\share\\lua\\5.1",
    }

    -- Windows 和 Unix 的扩展名
    local extensions = IS_WINDOWS and {".dll", ".so"} or {".so", ".dll"}

    for _, ext in ipairs(extensions) do
        local lib_name = name .. ext

        -- 直接尝试 require
        local ok, mod = pcall(require, name)
        if ok and mod then
            return mod, name, "require"
        end

        -- 尝试带 core 后缀的
        ok, mod = pcall(require, name .. ".core")
        if ok and mod then
            return mod, name .. ".core", "require"
        end

        -- 搜索文件路径
        for _, base_path in ipairs(search_paths) do
            if base_path and base_path ~= "" then
                local full_path = join_path(base_path, lib_name)
                local f = io.open(full_path, "rb")
                if f then
                    f:close()
                    -- 尝试作为模块加载
                    local mod_path = base_path:gsub("[\\/]+", ".") .. "." .. name
                    mod_path = mod_path:gsub("^\\.+", ""):gsub("\\", ".")
                    ok, mod = pcall(require, mod_path)
                    if ok and mod then
                        return mod, mod_path, "path"
                    end
                end
            end
        end
    end

    return nil, name, "not_found"
end

--------------------------------------------------------------------------------
-- 库加载器
--------------------------------------------------------------------------------
local loaders = {}

-- LuaFileSystem
loaders.lfs = function()
    -- 先尝试系统 lfs（.so/.dll）
    local ok, lfs = pcall(require, "lfs")
    if ok and lfs then
        return lfs, "lfs", "system"
    end

    -- 回退到内置的纯 Lua 实现
    ok, lfs = pcall(require, "xiyuan.libs._lfs")
    if ok and lfs then
        return lfs, "xiyuan.libs._lfs", "lua_fallback"
    end

    return nil, "lfs", "not_found"
end

-- LuaSocket
loaders.socket = function()
    -- 直接尝试
    local ok, socket = pcall(require, "socket")
    if ok and socket then
        return socket, "socket", "builtin"
    end

    ok, socket = pcall(require, "socket.core")
    if ok and socket then
        return socket, "socket.core", "builtin"
    end

    return nil, "socket", "not_found"
end

-- LuaSec
loaders.ssl = function()
    local ok, ssl = pcall(require, "ssl")
    if ok and ssl then
        return ssl, "ssl", "builtin"
    end

    -- 尝试 ssl.core
    ok, ssl = pcall(require, "ssl.core")
    if ok and ssl then
        return ssl, "ssl.core", "builtin"
    end

    return nil, "ssl", "not_found"
end

-- MIME
loaders.mime = function()
    -- 先尝试系统 mime（.so/.dll）
    local ok, mime = pcall(require, "mime")
    if ok and mime then
        return mime, "mime", "builtin"
    end

    ok, mime = pcall(require, "mime.core")
    if ok and mime then
        return mime, "mime.core", "builtin"
    end

    -- 使用内置纯 Lua 实现
    ok, mime = pcall(require, "xiyuan.libs.mime")
    if ok and mime then
        return mime, "xiyuan.libs.mime", "lua_fallback"
    end

    return nil, "mime", "not_found"
end

-- LTN12
loaders.ltn12 = function()
    local ok, ltn12 = pcall(require, "ltn12")
    if ok and ltn12 then
        return ltn12, "ltn12", "builtin"
    end

    return nil, "ltn12", "not_found"
end

-- LuaLanes
loaders.lanes = function()
    local ok, lanes = pcall(require, "lanes")
    if ok and lanes then
        return lanes, "lanes", "system"
    end

    return nil, "lanes", "not_found"
end

--------------------------------------------------------------------------------
-- 公共接口
--------------------------------------------------------------------------------

-- 加载单个库
function _M.load(name)
    local loader = loaders[name]
    if not loader then
        return nil, "unknown_module", "not_found"
    end

    local mod, source, status = loader()
    return mod, source, status
end

-- 加载并返回详细信息
function _M.load_with_info(name)
    local mod, source, status = _M.load(name)
    return {
        name = name,
        module = mod,
        source = source,
        status = status,
        available = mod ~= nil,
        is_fallback = status == "lua_fallback",
        is_native = status == "builtin" or status == "system",
    }
end

-- 批量加载
function _M.load_all()
    local result = {}
    for name, _ in pairs(loaders) do
        result[name] = _M.load_with_info(name)
    end
    return result
end

-- 检查是否可用
function _M.is_available(name)
    local mod, _, _ = _M.load(name)
    return mod ~= nil
end

-- 获取报告
function _M.get_report()
    local platform = {
        os = IS_WINDOWS and "windows" or (os.getenv("OSTYPE") or "unknown"),
        arch = os.getenv("PROCESSOR_ARCHITECTURE") or "unknown",
        separator = SEP,
    }

    local lines = {
        "═══════════════════════════════════════════════════════",
        "  汐源邮箱 - 跨平台库加载报告",
        "═══════════════════════════════════════════════════════",
        "",
        "平台信息:",
        string.format("  操作系统: %s", platform.os),
        string.format("  架构: %s", platform.arch),
        string.format("  路径分隔符: %s", SEP),
        "",
        "库加载状态:",
        "───────────────────────────────────────────────────────",
    }

    local info = _M.load_all()
    for _, name in ipairs({"lfs", "socket", "ssl", "mime", "ltn12", "lanes"}) do
        local item = info[name]
        if item then
            local status_icon = item.available and "✓" or "✗"
            local status_text = item.available and item.source or "(不可用)"
            local note = ""
            if item.is_fallback then
                note = " [纯 Lua 回退]"
            elseif item.status == "not_found" then
                note = " [需要安装]"
            end
            lines[#lines + 1] = string.format(
                "  %s %-8s %-25s%s",
                status_icon, name, status_text, note
            )
        end
    end

    lines[#lines + 1] = ""
    lines[#lines + 1] = "───────────────────────────────────────────────────────"

    -- 统计
    local available = 0
    local total = 0
    for _, v in pairs(info) do
        total = total + 1
        if v.available then
            available = available + 1
        end
    end
    lines[#lines + 1] = string.format("  统计: %d/%d 库可用", available, total)

    if available < total then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "  提示: 使用 LuaRocks 安装缺失的库:"
        lines[#lines + 1] = "    luarocks install luafilesystem luasocket luasec"
    end

    lines[#lines + 1] = ""
    lines[#lines + 1] = "═══════════════════════════════════════════════════════"

    return table.concat(lines, "\n")
end

-- 便捷方法
function _M.load_socket()
    return _M.load("socket")
end

function _M.load_ssl()
    return _M.load("ssl")
end

function _M.load_lfs()
    return _M.load("lfs")
end

function _M.load_mime()
    return _M.load("mime")
end

function _M.load_lanes()
    return _M.load("lanes")
end

return _M
