--[[
    统一库加载模块
    提供跨平台兼容性支持，自动检测并回退

    加载优先级:
    1. 内置 .so/.dll (高性能)
    2. 系统安装的库
    3. 纯 Lua 回退 (兼容性)
]]

local _M = {
    _VERSION = "v1.0.0",
}

--------------------------------------------------------------------------------
-- 模块级变量
--------------------------------------------------------------------------------
local cache = {}
local SEP = package.config:sub(1, 1)
local IS_WINDOWS = package.config:sub(1, 1) == "\\"

--------------------------------------------------------------------------------
-- 平台检测
--------------------------------------------------------------------------------
local function get_platform()
    if IS_WINDOWS then
        return "windows"
    end
    -- 检测 macOS
    local handle = io.popen("uname -s 2>/dev/null")
    if handle then
        local result = handle:read("*a"):match("^%s*(.-)%s*$")
        handle:close()
        if result == "Darwin" then
            return "macos"
        end
    end
    return "linux"
end

--------------------------------------------------------------------------------
-- 跨平台加载函数
--------------------------------------------------------------------------------
local function load_native(name)
    -- 尝试加载内置库
    local ok, mod = pcall(require, name)
    if ok and mod then
        return mod, "native", true
    end
    return nil, "native", false
end

local function load_from_path(name, paths)
    for _, path in ipairs(paths) do
        local full_path = path .. SEP .. name .. ".so"
        if IS_WINDOWS then
            full_path = path .. SEP .. name .. ".dll"
        end
        local f = io.open(full_path, "rb")
        if f then
            f:close()
            local ok, mod = pcall(require, path .. "." .. name)
            if ok and mod then
                return mod, "file", true
            end
        end
    end
    return nil, "file", false
end

--------------------------------------------------------------------------------
-- 纯 Lua 回退实现
--------------------------------------------------------------------------------

-- MIME 纯 Lua 实现
local function make_mime_lua()
    local _M = {}

    local base64_chars = {}
    for i = 0, 255 do
        local b = string.format("%02X", i)
        base64_chars[i] = b
    end

    function _M.b64(data)
        if not data or data == "" then
            return ""
        end
        local result = {}
        local i = 1
        while i <= #data do
            local b1, b2, b3 = string.byte(data, i, i + 2)
            if not b2 then b2 = 0 end
            if not b3 then b3 = 0 end

            local c1 = math.floor(b1 / 4)
            local c2 = math.floor((b1 % 4) * 16 + b2 / 16)
            local c3 = math.floor((b2 % 16) * 4 + b3 / 64)
            local c4 = b3 % 64

            result[#result + 1] = string.char(
                c1 < 10 and 48 + c1 or 55 + c1,
                c2 < 10 and 48 + c2 or 55 + c2,
                c3 < 10 and 48 + c3 or 55 + c3,
                c4 < 10 and 48 + c4 or 55 + c4
            )

            i = i + 3
        end

        local str = table.concat(result)
        local pad = (#data % 3)
        if pad > 0 then
            str = str:sub(1, -2 - pad) .. (pad == 1 and "==" or "=")
        end

        return str
    end

    function _M.unb64(data)
        if not data or data == "" then
            return ""
        end
        -- 移除 padding 和空白
        data = data:gsub("%s", ""):gsub("=+$", "")
        local result = {}
        local i = 1
        while i <= #data do
            local c1, c2, c3, c4 = string.byte(data, i, i + 3)
            -- 简化的解码（实际使用需要完整的 base64 表）
            local v1, v2, v3, v4
            if c1 >= 65 then v1 = c1 - 55 else v1 = c1 - 48 end
            if c2 >= 65 then v2 = c2 - 55 else v2 = c2 - 48 end
            if c3 then
                if c3 >= 65 then v3 = c3 - 55 else v3 = c3 - 48 end
            end
            if c4 then
                if c4 >= 65 then v4 = c4 - 55 else v4 = c4 - 48 end
            end

            local b1 = v1 * 4 + math.floor(v2 / 16)
            result[#result + 1] = string.char(b1)

            if c3 then
                local b2 = (v2 % 16) * 16 + math.floor(v3 / 4)
                result[#result + 1] = string.char(b2)
            end
            if c4 then
                local b3 = (v3 % 4) * 64 + v4
                result[#result + 1] = string.char(b3)
            end

            i = i + 4
        end
        return table.concat(result)
    end

    -- 行封装
    function _M.wrp(data, length)
        length = length or 76
        local lines = {}
        for i = 1, #data, length do
            lines[#lines + 1] = data:sub(i, i + length - 1)
        end
        return table.concat(lines, "\r\n")
    end

    return _M
end

-- 简单的纯 Lua socket 模拟（用于检测库是否可用）
local function make_socket_fallback()
    return {
        _VERSION = "fallback",
        _COPYRIGHT = "Pure Lua fallback (no network)",
        tcp = function()
            return nil, "Pure Lua mode: socket not available"
        end,
        udp = function()
            return nil, "Pure Lua mode: socket not available"
        end,
    }
end

--------------------------------------------------------------------------------
-- 模块加载器
--------------------------------------------------------------------------------
local loaders = {
    lfs = function()
        -- 先尝试内置
        local ok, lfs = pcall(require, "lfs")
        if ok and lfs then
            return lfs, "lfs (native)", true
        end
        -- 回退到内置的 LuaFileSystem
        ok, lfs = pcall(require, "xiyuan.libs._lfs")
        if ok and lfs then
            return lfs, "lfs (builtin)", true
        end
        -- 纯 Lua 回退
        return nil, "lfs", false
    end,

    lanes = function()
        local ok, lanes = pcall(require, "lanes")
        if ok and lanes then
            return lanes, "lanes (native)", true
        end
        return nil, "lanes", false
    end,

    socket = function()
        -- 尝试内置
        local ok, socket = pcall(require, "socket")
        if ok and socket then
            return socket, "socket (native)", true
        end
        -- 尝试 socket.core
        ok, socket = pcall(require, "socket.core")
        if ok and socket then
            return socket, "socket.core", true
        end
        -- 从 _vendors 目录加载
        ok, socket = pcall(require, "socket")
        if ok and socket then
            return socket, "socket (vendor)", true
        end
        return nil, "socket", false
    end,

    ssl = function()
        local ok, ssl = pcall(require, "ssl")
        if ok and ssl then
            return ssl, "ssl (native)", true
        end
        -- 从 _vendors 目录加载
        ok, ssl = pcall(require, "ssl")
        if ok and ssl then
            return ssl, "ssl (vendor)", true
        end
        return nil, "ssl", false
    end,

    mime = function()
        -- 尝试内置
        local ok, mime = pcall(require, "mime")
        if ok and mime then
            return mime, "mime (native)", true
        end
        -- 尝试 mime.core
        ok, mime = pcall(require, "mime.core")
        if ok and mime then
            return mime, "mime.core", true
        end
        -- 从 _vendors 目录加载
        ok, mime = pcall(require, "mime")
        if ok and mime then
            return mime, "mime (vendor)", true
        end
        -- 使用纯 Lua 回退
        return make_mime_lua(), "mime (lua fallback)", true
    end,

    ltn12 = function()
        local ok, ltn12 = pcall(require, "ltn12")
        if ok and ltn12 then
            return ltn12, "ltn12 (native)", true
        end
        -- 从 _vendors 目录加载
        ok, ltn12 = pcall(require, "ltn12")
        if ok and ltn12 then
            return ltn12, "ltn12 (vendor)", true
        end
        return nil, "ltn12", false
    end,
}

--------------------------------------------------------------------------------
-- 公共接口
--------------------------------------------------------------------------------

--[[
    加载库
    @param name string 库名
    @param required boolean 是否必需
    @return module, source, ok
]]
function _M.require(name, required)
    if cache[name] then
        return cache[name].module, cache[name].source, true
    end

    local loader = loaders[name]
    if not loader then
        if required then
            error("Unknown module: " .. name)
        end
        return nil, name, false
    end

    local mod, source, ok = loader()

    cache[name] = {
        module = mod,
        source = source,
        ok = ok,
    }

    if not ok and required then
        error("Required module not available: " .. name .. " (" .. source .. ")")
    end

    return mod, source, ok
end

--[[
    加载所有可选库
    @return table 已加载的库信息
]]
function _M.load_all()
    local result = {}
    for name, _ in pairs(loaders) do
        local mod, source, ok = _M.require(name)
        result[name] = {
            ok = ok,
            source = source,
            module = mod,
        }
    end
    return result
end

--[[
    获取平台信息
    @return table 平台信息
]]
function _M.platform()
    return {
        os = get_platform(),
        is_windows = IS_WINDOWS,
        is_linux = get_platform() == "linux",
        is_macos = get_platform() == "macos",
        separator = SEP,
    }
end

--[[
    检查库是否可用
    @param name string 库名
    @return boolean 是否可用
]]
function _M.available(name)
    local mod, source, ok = _M.require(name)
    return ok and mod ~= nil
end

--[[
    获取加载状态报告
    @return string 报告文本
]]
function _M.status()
    local platform = _M.platform()
    local lines = {
        "平台: " .. platform.os .. " (" .. (platform.is_windows and "Windows" or "Unix") .. ")",
        "分隔符: " .. SEP,
        "",
        "库加载状态:",
    }

    for name, _ in pairs(loaders) do
        local mod, source, ok = _M.require(name)
        local status = ok and "✓" or "✗"
        local note = ok and source or "(不可用)"
        lines[#lines + 1] = string.format("  %s %-10s %s", status, name, note)
    end

    return table.concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- 初始化时加载所有库
--------------------------------------------------------------------------------
_M.load_all()

-- 便捷访问器：libs.lfs() 等价于 libs.require("lfs")
for name, _ in pairs(loaders) do
    _M[name] = function()
        return _M.require(name)
    end
end

return _M
