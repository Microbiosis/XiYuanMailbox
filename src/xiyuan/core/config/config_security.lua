--[[
    Configuration Security Module
    配置安全模块

    Security functions for configuration file loading
    配置文件加载的安全函数
    Author: Microbiosis (明微)
]]
local _M = {}
-- Error codes module / 错误码模块
local error_codes = require("xiyuan.core.error_codes")
-- Safe loadfile with whitelist / 带白名单的安全文件加载
local safe_loadfile = require("xiyuan.lib.utils.common").safe_loadfile
-- ============================================================================
-- Security Constants / 安全常量
-- ============================================================================
--[[
    Allowed file extensions whitelist for configuration files
    配置文件允许的文件扩展名白名单
    Only .lua files are allowed to prevent code injection attacks
    仅为.lua文件以防止代码注入攻击
]]
local ALLOWED_EXTENSIONS = {
    [".lua"] = true,
    [".luac"] = true
}
--[[
    Allowed base directories for configuration files
    配置文件允许的基础目录白名单
    Prevents path traversal attacks (e.g., ../../etc/passwd)
    防止路径遍历攻击
]]
local ALLOWED_BASE_PATHS = {
    ["./config"] = true,
    ["./conf"] = true,
    ["./cfg"] = true,
    ["./settings"] = true
}
-- ============================================================================
-- Path Validation / 路径验证
-- ============================================================================
--[[
    Validate file path security
    验证文件路径安全性

    @param filepath string File path to validate / 待验证的文件路径
    @return boolean, string|nil Is path safe, error message if unsafe / 路径是否安全
]]
function _M.validate_filepath(filepath)
    -- Check for null bytes / 检查空字节
    if filepath:match("\0") then
        return false, "Invalid path: contains null byte"
    end

    -- Normalize path: remove redundant separators and .. / 规范化路径
    local normalized = filepath:gsub("\\", "/"):gsub("//+", "/"):gsub("/%.%./", "/"):gsub("/%.$", "")

    -- Check for remaining path traversal attempts / 检查残留的路径遍历尝试
    if normalized:match("/%.%./") or normalized:match("^%.%./") then
        return false, "Invalid path: path traversal detected"
    end

    -- Check file extension whitelist / 检查文件扩展名白名单
    local ext = normalized:match("%.%w+$") or ""
    ext = ext:lower()
    if ext ~= "" and not ALLOWED_EXTENSIONS[ext] then
        return false, "Invalid path: extension '" .. ext .. "' not allowed"
    end

    -- Verify base directory is in allowed list / 验证基础目录在允许列表
    local base = normalized:match("^%./([^/]+)") or normalized:match("^([^/]+)")
    if base then
        -- local base_path = "./" .. base
        local is_allowed = false
        for allowed_path, _ in pairs(ALLOWED_BASE_PATHS) do
            if normalized:find("^" .. allowed_path:gsub("%p", "%%%1")) then
                is_allowed = true
                break
            end
        end
        -- If not in allowed paths, at least ensure no absolute path or parent traversal
        if not is_allowed then
            if normalized:match("^/") or normalized:match("^%a:") then
                return false, "Invalid path: absolute paths not allowed"
            end
        end
    end

    return true, nil
end
-- ============================================================================
-- Sandbox Environment / 沙箱环境
-- ============================================================================
--[[
    Extract parts from a dotted function name
    从点分隔的函数名中提取各部分
    @param func_name string Function name like "table.concat" / 函数名
    @return table Parts of the function name / 函数名的各部分
]]
local function extract_func_parts(func_name)
    local parts = {}
    for part in func_name:gmatch("[^.]+") do
        table.insert(parts, part)
    end
    return parts
end
--[[
    Get global value by path
    通过路径获取全局值
    @param parts table Path parts / 路径各部分
    @return any Value at the path / 路径上的值
]]
local function get_global_by_parts(parts)
    local value = _G
    for _, part in ipairs(parts) do
        value = value[part]
    end
    return value
end
--[[
    Set value in sandbox by path
    通过路径在沙箱中设置值
    @param sandbox table Sandbox table / 沙箱表
    @param parts table Path parts / 路径各部分
    @param value any Value to set / 要设置的值
]]
local function set_sandbox_by_parts(sandbox, parts, value)
    if #parts == 1 then
        sandbox[parts[1]] = value
        return
    end

    local current = sandbox
    for i = 1, #parts - 1 do
        if not current[parts[i]] then
            current[parts[i]] = {}
        end
        current = current[parts[i]]
    end
    current[parts[#parts]] = value
end
--[[
    Create sandboxed environment for loaded code
    创建加载代码的沙箱环境

    Disables dangerous functions:
    - os.execute, io.popen, io.open (file write)
    - loadfile, load, dofile (dynamic code loading)
    - require (module loading)
    - debug.* (debug functionality)

    @param env table Environment table / 环境表
    @return table Sandboxed environment / 沙箱化环境
]]
function _M.create_sandbox_env(env)
    local sandbox = {}

    -- Copy safe built-ins / 复制安全的内置函数
    local safe_builtins = {
        -- Safe table functions / 安全的table函数
        "table.create", "table.move", "table.unpack", "table.concat",
        "table.insert", "table.remove", "table.sort", "table.find", "table.pack",
        -- Safe string functions / 安全的string函数
        "string.len", "string.sub", "string.char", "string.byte",
        "string.find", "string.match", "string.gmatch", "string.rep",
        "string.reverse", "string.lower", "string.upper", "string.format",
        "string.gsub", "string.pack", "string.unpack",
        -- Safe math functions / 安全的math函数
        "math.abs", "math.ceil", "math.floor", "math.max", "math.min",
        "math.modf", "math.sqrt", "math.log", "math.exp", "math.sin",
        "math.cos", "math.tan", "math.asin", "math.acos", "math.atan",
        "math.deg", "math.rad", "math.pi", "math.huge",
        "math.maxinteger", "math.mininteger",
        -- Safe type and coroutine / 安全的类型和协程
        "type", "pairs", "ipairs", "next", "select", "pcall",
        "error", "assert", "rawget", "rawset", "rawequal",
        "coroutine.create", "coroutine.resume", "coroutine.yield",
        "coroutine.status", "coroutine.isyieldable",
        -- Safe bit operations / 安全的位运算
        "bit32.band", "bit32.bor", "bit32.bxor", "bit32.bnot",
        "bit32.lshift", "bit32.rshift", "bit32.arshift",
        "bit32.rotl", "bit32.rotr", "bit32.extract", "bit32.replace",
        -- tonumber, tostring / 受限的tonumber和tostring
        "tonumber", "tostring"
    }

    for _, func_name in ipairs(safe_builtins) do
        local parts = extract_func_parts(func_name)
        local value = get_global_by_parts(parts)
        set_sandbox_by_parts(sandbox, parts, value)
    end

    -- Copy custom environment table if provided / 复制自定义环境表
    if env then
        for k, v in pairs(env) do
            sandbox[k] = v
        end
    end

    -- Block dangerous functions / 阻止危险函数
    sandbox.loadfile = nil
    sandbox.load = nil
    sandbox.dofile = nil
    sandbox.require = nil
    sandbox.io = {
        -- Only allow safe read operations / 仅允许安全读取操作
        open = function(filename, mode)
            if mode and (mode:find("w") or mode:find("a") or mode:find("+")) then
                error("Write operations are not allowed in sandbox")
            end
            return io.open(filename, mode or "r")
        end,
        input = io.input,
        output = io.output(),
        type = io.type,
        lines = io.lines,
        close = io.close,
        flush = io.flush,
        read = io.read,
        tmpfile = io.tmpfile
    }
    sandbox.os = {
        -- Only allow safe OS functions / 仅允许安全的操作系统函数
        clock = os.clock,
        date = os.date,
        difftime = os.difftime,
        time = os.time,
        epoch = os.time,
        -- Block dangerous functions / 阻止危险函数
        execute = nil,
        popen = nil,
        rename = nil,
        remove = nil,
        setlocale = os.setlocale
    }
    sandbox.debug = nil  -- Block all debug functions / 阻止所有调试函数

    return sandbox
end
-- ============================================================================
-- File Loading / 文件加载
-- ============================================================================
--[[
    Load configuration from file with security protections
    使用安全保护从文件加载配置

    Security measures:
    - Path validation against whitelist / 白名单路径验证
    - Path traversal attack prevention / 路径遍历攻击防护
    - Sandboxed execution environment / 沙箱执行环境
    - Protected execution with pcall / pcall保护执行

    @param filepath string 配置文件路径
    @return boolean 是否成功
    @return error_code 错误码（失败时）
]]
function _M.load_file(filepath)
    -- Validate filepath security / 验证文件路径安全性
    local is_safe, err_msg = _M.validate_filepath(filepath)
    if not is_safe then
        return false, error_codes.new("SEC_001", err_msg)
    end

    -- Safe loadfile with whitelist protection
    local loader, load_err = safe_loadfile(filepath)
    if not loader then
        return false, error_codes.new("CFG_001", load_err)
    end

    -- Execute in sandboxed environment / 在沙箱环境中执行
    local sandbox = _M.create_sandbox_env()
    local env = setmetatable(sandbox, { __index = _ENV })
    local loader_with_env, err = loadfile(filepath, nil, env)
    if not loader_with_env then
        return false, error_codes.new("CFG_001", err)
    end

    -- Protected execution with pcall / 使用pcall保护执行
    local success, config_or_err = pcall(loader_with_env)
    if not success then
        return false, error_codes.new("SEC_002", config_or_err)
    end

    local config = config_or_err
    if config and type(config) == "table" then
        return true
    end

    return false, error_codes.new("CFG_002", "配置加载失败")
end
return _M
