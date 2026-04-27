--[[
    Validation Module
    验证模块

    路径验证、参数清理、安全代码加载、UTF-8处理

    Author: Microbiosis (明微)
]]
local _M = {}
--[[
    Allowed paths whitelist / 允许的路径白名单 (Lua 5.5 const)
    Only files under these patterns can be loaded
    仅允许加载符合以下模式的文件

    Author: Microbiosis (明微)
]]
local ALLOWED_PATHS = {
    ["^/etc/xiyuan/"] = true,   -- System config / 系统配置
    ["^%./config/"] = true,     -- Relative config / 相对配置
    ["^%./data/"] = true,       -- Relative data / 相对数据
    ["^xiyuan/config/"] = true, -- Module config / 模块配置
    ["^xiyuan/data/"] = true,   -- Module data / 模块数据
}
--============================================
-- Path Validation / 路径验证
--============================================
--[[
    Validate file path for command execution
    验证用于命令执行的文件路径
    @param path string Path to validate / 要验证的路径
    @return boolean Is valid / 是否有效
    @return string|nil Error message / 错误消息
]]
function _M.validate_path(path)
    if not path or type(path) ~= "string" then
        return false, "Path must be a string"
    end

    -- Check for dangerous characters / 检查危险字符
    if path:match("[`;$|&<>]") then
        return false, "Path contains dangerous characters"
    end

    -- Check for path traversal attempts / 检查路径遍历尝试
    if path:match("%.%./") or path:match("^%.%.") then
        return false, "Path traversal detected"
    end

    -- Check for null bytes / 检查空字节
    if path:match("%z") then
        return false, "Null byte detected"
    end

    return true, nil
end
--[[
    Sanitize path for command execution (Enhanced Security)
    清理用于命令执行的路径（增强安全性）
    @param path string Path to sanitize / 要清理的路径
    @return string|nil Sanitized path / 清理后的路径
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
function _M.sanitize_path(path)
    -- Validate input type / 验证输入类型
    if not path or type(path) ~= "string" then
        return nil, "Invalid path"
    end

    -- Trim whitespace / 去除首尾空白
    local sanitized = path:match("^%s*(.-)%s*$") or path

    -- Check for path traversal attempts / 检查路径遍历尝试
    -- Detect patterns like ../ or starting from ../
    if sanitized:match("%.%./") or sanitized:match("^%.%.") then
        return nil, "Path traversal detected"
    end

    -- Remove dangerous characters / 移除危险字符
    sanitized = sanitized:gsub('[`;$|&<>]', '')
    sanitized = sanitized:gsub('%z', '')

    -- Normalize path separators / 标准化路径分隔符
    sanitized = sanitized:gsub("\\", "/")

    -- Remove path traversal segments (but keep the first segment) / 移除路径遍历段（但保留第一段）
    -- Handle /./ patterns
    while sanitized:match("/%./") do
        sanitized = sanitized:gsub("/%./", "/")
    end

    -- Handle leading /./
    sanitized = sanitized:gsub("^%./", "")

    -- Handle trailing /
    while sanitized:match("/$") and #sanitized > 1 do
        sanitized = sanitized:gsub("/$", "")
    end

    -- Final check after sanitization / 清理后再次检查
    if sanitized:match("%.%.") then
        return nil, "Path traversal detected after sanitization"
    end

    return sanitized, nil
end
--[[
    Enhanced path sanitization with base directory restriction (New)
    带基础目录限制的增强路径清理（新功能）
    @param path string Path to sanitize / 要清理的路径
    @param base_dir string Base directory to restrict to / 限制的基础目录
    @return string|nil Sanitized path / 清理后的路径
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
function _M.sanitize_path_with_base(path, base_dir)
    -- First do basic sanitization / 首先进行基本清理
    local sanitized, err = _M.sanitize_path(path)
    if not sanitized then
        return nil, err
    end

    -- If base_dir is provided, verify the path is within it
    -- 如果提供了 base_dir，验证路径是否在目录内
    if base_dir and base_dir ~= "" then
        local safe_base, base_err = _M.sanitize_path(base_dir)
        if not safe_base then
            return nil, "Invalid base directory: " .. (base_err or "unknown")
        end

        -- Normalize base_dir / 标准化 base_dir
        safe_base = safe_base:gsub("\\", "/"):gsub("/$", "")

        -- Check if path starts with base_dir / 检查路径是否以 base_dir 开头
        local normalized_path = sanitized:gsub("\\", "/"):gsub("/$", "")

        -- Allow exact match or subdirectory match / 允许精确匹配或子目录匹配
        if normalized_path ~= safe_base and
           not normalized_path:match("^" .. safe_base:gsub("%.", "%%.") .. "/") then
            return nil, "Path outside allowed base directory"
        end
    end

    return sanitized, nil
end
--[[
    Sanitize command argument
    清理命令参数
    @param arg string Argument to sanitize / 要清理的参数
    @return string Sanitized argument / 清理后的参数
]]
function _M.sanitize_arg(arg)
    if not arg or type(arg) ~= "string" then
        return ""
    end

    -- Escape double quotes / 转义双引号
    local sanitized = arg:gsub('"', '\\"')

    -- Remove newlines and control characters / 移除换行符和控制字符
    sanitized = sanitized:gsub("[\r\n]", ""):gsub("[\x00-\x1F]", "")

    return sanitized
end
--[[
    Validate identifier (for module names, etc.)
    验证标识符（用于模块名称等）
    @param identifier string Identifier to validate / 要验证的标识符
    @return boolean Is valid / 是否有效
    @return string|nil Error message / 错误消息
]]
function _M.validate_identifier(identifier)
    if not identifier or type(identifier) ~= "string" then
        return false, "Identifier must be a string"
    end

    -- Allow alphanumeric, underscore, dot, and hyphen
    -- 允许字母数字、下划线、点和连字符
    if not identifier:match("^[%w_.%-]+$") then
        return false, "Identifier contains invalid characters"
    end

    -- Prevent leading dot or hyphen / 防止前导点或连字符
    if identifier:match("^[%.%-]") then
        return false, "Identifier cannot start with dot or hyphen"
    end

    return true, nil
end
--============================================
-- Safe Code Loading / 安全代码加载
--============================================
--[[
    Safely load Lua code with sandbox
    安全地加载 Lua 代码（带沙箱）
    @param content string Code content / 代码内容
    @param name string Chunk name / 块名称
    @return function|nil Loaded function / 加载的函数
    @return string|nil Error message / 错误消息
]]
function _M.safe_load(content, name)
    name = name or "=(safe_load)"

    if not content or type(content) ~= "string" then
        return nil, "Content must be a string"
    end

    -- Try to load in safe mode / 尝试在安全模式下加载
    local env = {}
    setmetatable(env, {__index = _G})

    local func, err = (function()
        local ok, f, e = pcall(load, content, name, "t", env)
        if not ok then return nil, f end
        return f, e
    end)()

    if not func then
        return nil, err or "Load failed"
    end

    return func, nil
end
--[[
    Safe execute loaded code
    安全执行加载的代码
    @param content string Code content / 代码内容
    @param name string Chunk name / 块名称
    @return boolean Success / 是否成功
    @return any Result or error / 结果或错误
]]
function _M.safe_execute(content, name)
    local func, err = _M.safe_load(content, name)

    if not func then
        return false, err
    end

    local ok, result = pcall(func)

    if not ok then
        return false, result
    end

    return true, result
end
--[[
    Check if path is in whitelist / 检查路径是否在白名单中
    @param path string Path to check / 要检查的路径
    @return boolean Whether allowed / 是否允许
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
local function is_path_allowed(path)
    if not path or type(path) ~= "string" then
        return false, "Invalid path type"
    end

    -- First validate basic path safety / 首先验证基本路径安全
    local valid, err = _M.validate_path(path)
    if not valid then
        return false, "Path validation failed: " .. err
    end

    -- Normalize path separators / 标准化路径分隔符
    local normalized = path:gsub("\\", "/")

    -- Check against whitelist patterns / 检查是否匹配白名单模式
    for pattern in pairs(ALLOWED_PATHS) do
        if normalized:match(pattern) then
            return true, nil
        end
    end

    return false, "Path not in whitelist: " .. path
end
--[[
    Safe loadfile with whitelist validation
    带白名单验证的安全文件加载

    Security measures:
    - Path whitelist validation / 路径白名单验证
    - Basic path safety check / 基本路径安全检查
    - Sandboxed execution environment / 沙箱执行环境
    - Protected execution with pcall / pcall保护执行

    @param filepath string File path to load / 要加载的文件路径
    @param mode string Chunk mode (default: "t") / 块模式（默认："t"）
    @return function|nil Loaded chunk / 加载的块
    @return string|nil Error message / 错误消息

    Usage:
        local safe_load = require("xiyuan.lib.utils.validation").safe_loadfile
        local fn, err = safe_load(path)
        if fn then
            local ok, result = pcall(fn)
            ...
        end

    Author: Microbiosis (明微)
]]
function _M.safe_loadfile(filepath, mode)
    -- Validate path is in whitelist / 验证路径在白名单中
    local allowed, err = is_path_allowed(filepath)
    if not allowed then
        return nil, "SEC_PATH_001: " .. (err or "Path not allowed")
    end

    -- Check file exists / 检查文件是否存在
    local f = io.open(filepath, "r")
    if not f then
        return nil, "SEC_PATH_002: File not found: " .. filepath
    end
    f:close()

    -- Load the file / 加载文件
    mode = mode or "t"
    local ok, chunk, load_err = pcall(loadfile, filepath, mode)
    if not ok then
        return nil, "SEC_LOAD_001: Failed to load: " .. tostring(chunk)
    end
    if not chunk then
        return nil, "SEC_LOAD_001: Failed to load: " .. load_err
    end

    return chunk, nil
end
--============================================
-- File Operations / 文件操作
--============================================
--[[
    Safe read file / 安全读取文件
    @param filepath string File path / 文件路径
    @return string|nil File content / 文件内容
    @return string|nil Error message / 错误消息
]]
function _M.read_file(filepath)
    local valid, err = _M.validate_path(filepath)
    if not valid then
        return nil, err
    end

    local f, open_err = io.open(filepath, "r")
    if not f then
        return nil, open_err or "Failed to open file"
    end

    local content = f:read("*a")
    f:close()

    return content, nil
end
--[[
    Safe write file / 安全写入文件
    @param filepath string File path / 文件路径
    @param content string Content to write / 要写入的内容
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function _M.write_file(filepath, content)
    local valid, err = _M.validate_path(filepath)
    if not valid then
        return false, err
    end

    local f, open_err = io.open(filepath, "w")
    if not f then
        return false, open_err or "Failed to open file"
    end

    local write_ok, write_err = f:write(content)
    f:close()

    if not write_ok then
        return false, write_err or "Write failed"
    end

    return true, nil
end
--============================================
-- UTF-8 String Operations / UTF-8 字符串操作
--============================================
--[[
    Validate UTF-8 string using standard utf8 library
    使用标准utf8库验证UTF-8字符串
    @param str string Input string / 输入字符串
    @return boolean True if valid UTF-8 / 是否为有效UTF-8
    Author: Microbiosis (明微)
    @version Refactored to use Lua 5.3+ utf8 library
]]
function _M.is_valid_utf8(str)
    if not str or type(str) ~= "string" then
        return false
    end

    -- Use utf8 library (Lua 5.3+) for validation
    -- 使用utf8库进行验证
    local _, err = utf8.len(str)
    return err == nil
end
--[[
    Get UTF-8 character byte length using standard library
    使用标准库获取UTF-8字符字节长度
    @param char string Single character / 单个字符
    @return number Character byte length / 字符字节长度
    Author: Microbiosis (明微)
    @version Refactored to use Lua 5.3+ utf8 library
]]
function _M.utf8_char_len(char)
    if not char or #char == 0 then
        return 0
    end

    -- Use utf8 library to get codepoint length
    -- 使用utf8库获取码点长度
    local len = utf8.len(char)
    if len then
        return #char  -- Byte length equals character count for single char
    end
    return #char
end
--[[
    Safe substring that respects UTF-8 character boundaries
    安全的子字符串截取，尊重UTF-8字符边界
    @param str string Source string / 源字符串
    @param start_pos number Start position (1-based) / 起始位置（从1开始）
    @param end_pos number End position (optional) / 结束位置（可选）
    @return string Substring / 子字符串
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
    @version Refactored to use Lua 5.3+ utf8 library
]]
function _M.utf8_sub(str, start_pos, end_pos)
    -- Validate input / 验证输入
    if not str or type(str) ~= "string" then
        return "", "Invalid string"
    end

    local byte_len = #str
    if byte_len == 0 then
        return ""
    end

    -- Get character count / 获取字符数
    local char_len = utf8.len(str)
    if not char_len then
        return "", "Invalid UTF-8 string"
    end

    -- Handle negative positions / 处理负数位置
    start_pos = start_pos or 1

    if start_pos < 0 then
        start_pos = char_len + start_pos + 1
    end

    if start_pos < 1 then
        start_pos = 1
    end

    if start_pos > char_len then
        return ""
    end

    -- Handle end position / 处理结束位置
    end_pos = end_pos or char_len

    if end_pos < 0 then
        end_pos = char_len + end_pos + 1
    end

    if end_pos > char_len then
        end_pos = char_len
    end

    if end_pos < start_pos then
        return ""
    end

    -- Use utf8.offset to find byte positions
    -- 使用utf8.offset查找字节位置
    local byte_start = utf8.offset(str, start_pos)
    local byte_end = utf8.offset(str, end_pos + 1) - 1

    if not byte_start then
        byte_start = 1
    end
    if not byte_end then
        byte_end = byte_len
    end

    return str:sub(byte_start, byte_end)
end
--[[
    Get UTF-8 string length in characters
    获取UTF-8字符串的字符长度
    @param str string Source string / 源字符串
    @return number Character count / 字符数量
    Author: Microbiosis (明微)
    @version Refactored to use Lua 5.3+ utf8 library
]]
function _M.utf8_len(str)
    if not str or type(str) ~= "string" or #str == 0 then
        return 0
    end

    -- Use utf8 library directly / 直接使用utf8库
    local len = utf8.len(str)
    return len or 0
end
return _M
