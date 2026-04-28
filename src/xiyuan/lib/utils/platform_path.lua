--[[
    Platform - Path Module
    平台 - 路径处理模块

    跨平台路径处理功能

    Author: Microbiosis (明微)
]]
local _M = {}
-- Get platform_os for OS detection
local platform_os = require("xiyuan.lib.utils.platform_os")
local sep = package.config:sub(1, 1)
-- ============================================================================
-- Path Utilities / 路径工具
-- ============================================================================
--[[
    路径拼接
    @param ... string 路径部分
    @return string 完整路径
]]
function _M.join(...)
    local parts = {...}
    local result = {}

    for i, part in ipairs(parts) do
        if part and part ~= "" then
            part = part:gsub("^[" .. sep .. "/]+", "")
            part = part:gsub("[" .. sep .. "/]+$", "")

            if i > 1 and result[#result] and result[#result]:sub(-1) ~= sep then
                table.insert(result, sep)
            end

            table.insert(result, part)
        end
    end

    return table.concat(result)
end
--[[
    获取当前工作目录 (跨平台)
    Get current working directory (cross-platform)
    @return string 当前工作目录路径
]]
function _M.get_cwd()
    -- Try LuaFileSystem first / 优先使用 LuaFileSystem
    -- 优先项目内 libs/_lfs.lua，兼容系统 lfs
    local lfs_loaded, lfs = pcall(require, "_lfs")
    if not lfs_loaded then
        lfs_loaded, lfs = pcall(require, "lfs")
    end
    if lfs_loaded and lfs then
        local cwd = lfs.currentdir()
        if cwd then
            return cwd
        end
    end

    -- Fallback to shell commands / 回退到 shell 命令
    local cwd
    if platform_os.is_windows() then
        local ok, handle = pcall(io.popen, 'cd 2>nul')
        if ok and handle then
            cwd = handle:read("*a"):gsub("%s+$", ""):gsub("%s", "")
            handle:close()
        end
    else
        local ok, handle = pcall(io.popen, "pwd 2>/dev/null")
        if ok and handle then
            cwd = handle:read("*a"):gsub("%s+$", "")
            handle:close()
        end
    end

    return cwd or ""
end
--[[
    获取汐源邮箱标准目录 (XDG兼容)
    Get Xiyuan Mail standard directories with XDG compliance

    @param subpath string 子路径 (可选, 如 "logs", "mail_storage")
    @param dir_type string 目录类型: "config" | "data" | "cache"
    @return string 完整路径
    @return boolean 是否使用默认路径
]]
function _M.get_xiyuan_dir(subpath, dir_type)
    local platform_fs = require("xiyuan.lib.utils.platform_fs")
    local app_name = "xiyuan"

    local base_dir
    if dir_type == "config" then
        base_dir = platform_fs.get_config_dir(app_name)
    elseif dir_type == "cache" then
        base_dir = platform_fs.get_cache_dir(app_name)
    else
        base_dir = platform_fs.get_data_dir(app_name)
    end

    if subpath then
        base_dir = base_dir .. sep .. subpath
    end

    return base_dir
end
--[[
    获取存储目录 (mail_storage)
    Get storage directory with fallback
    @param custom_path string 自定义路径 (可选)
    @return string 存储目录路径
    @return boolean 是否使用自定义路径
]]
function _M.get_storage_dir(custom_path)
    -- 如果提供了自定义路径且不是相对路径，使用自定义路径
    if custom_path then
        -- 检查是否是相对路径
        if custom_path:sub(1, 1) ~= "." and custom_path:sub(1, 1) ~= sep then
            -- 相对路径，转换为绝对路径
            local cwd = _M.get_cwd()
            custom_path = cwd .. sep .. custom_path
        end
        return custom_path, true
    end

    -- 使用 XDG 标准路径
    return _M.get_xiyuan_dir("mail_storage", "data"), false
end
--[[
    获取日志目录 (logs)
    Get log directory with fallback
    @param custom_path string 自定义路径 (可选)
    @return string 日志目录路径
    @return boolean 是否使用自定义路径
]]
function _M.get_log_dir(custom_path)
    -- 如果提供了自定义路径且不是相对路径，使用自定义路径
    if custom_path then
        -- 检查是否是相对路径
        if custom_path:sub(1, 1) ~= "." and custom_path:sub(1, 1) ~= sep then
            -- 相对路径，转换为绝对路径
            local cwd = _M.get_cwd()
            custom_path = cwd .. sep .. custom_path
        end
        return custom_path, true
    end

    -- 使用 XDG 标准路径 (cache 目录适合日志)
    return _M.get_xiyuan_dir("logs", "cache"), false
end
-- ============================================================================
-- Environment Variables / 环境变量
-- ============================================================================
--[[
    获取环境变量
    @param name string 变量名
    @return string|nil 变量值
]]
function _M.getenv(name)
    return os.getenv(name)
end
--[[
    设置环境变量
    @param name string 变量名
    @param value string 变量值
]]
function _M.setenv(name, value)
    if not name or type(name) ~= "string" then
        return false, "变量名无效"
    end
    if not value then
        value = ""
    end

    -- 安全验证变量名（只允许字母、数字、下划线）
    if not name:match("^[a-zA-Z_][a-zA-Z0-9_]*$") then
        return false, "变量名包含非法字符"
    end

    if platform_os.is_windows() then
        -- Windows: 使用 setx，需要验证
        local safe_value = value:gsub('"', '""')
        local ok, err = pcall(os.execute, 'setx ' .. name .. ' "' .. safe_value .. '"')
        if ok then return true else return false, err end
    else
        -- Unix: 使用 export，需要转义
        local safe_value = "'" .. value:gsub("'", "'\\''") .. "'"
        local ok, err = pcall(os.execute, 'export ' .. name .. '=' .. safe_value)
        if ok then return true else return false, err end
    end
end
-- ============================================================================
-- Command Execution / 命令执行
-- ============================================================================
--[[
    Validate command for execution
    验证命令是否可以执行
    @param cmd string Command to validate / 要验证的命令
    @return boolean Is valid / 是否有效
]]
local function validate_command(cmd)
    if not cmd or type(cmd) ~= "string" then
        return false
    end
    if cmd:match("[;`$|]<") then
        return false
    end
    return true
end
--[[
    执行命令 (跨平台)
    @param cmd string 命令
    @return boolean 是否成功
    @return string 输出
    @return number 退出码
]]
function _M.execute(cmd)
    -- Validate command / 验证命令
    if not validate_command(cmd) then
        return false, "", -1
    end

    local ok, handle = pcall(io.popen, cmd .. " 2>&1")
    if not ok or not handle then
        return false, "", -1
    end

    local output = handle:read("*a")
    handle:close()

    return true, output, 0
end
return _M
