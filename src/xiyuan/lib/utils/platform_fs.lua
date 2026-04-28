--[[
    Platform - File System Module
    平台 - 文件系统模块

    纯 Lua + LuaFileSystem 实现，无 shell 命令 fallback

    Author: Microbiosis (明微)
]]
local _M = {}
-- LuaFileSystem Module (Cross-platform File System Access)
-- 优先使用项目内 libs/_lfs.lua，兼容系统 lfs
local lfs_ok, lfs = pcall(require, "_lfs")
if not lfs_ok then
    -- 回退到系统 lfs
    lfs_ok, lfs = pcall(require, "lfs")
end
if not lfs_ok then
    error("【致命错误】缺少 LuaFileSystem (lfs) 依赖\n" ..
          "请安装: luarocks install luafilesystem\n" ..
          "或联系开发者获取支持。")
end
-- Get platform_os for OS detection
local platform_os = require("xiyuan.lib.utils.platform_os")
local sep = package.config:sub(1, 1)
-- ============================================================================
-- Security Utilities / 安全工具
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
    静默执行命令（自动添加重定向）
    Execute command silently (auto-redirect stderr)
    @param cmd string 命令 / Command
    @return string 输出 / Output
    @return boolean 是否成功 / Success
]]
function _M.execute_silent(cmd)
    -- Validate command / 验证命令
    if not validate_command(cmd) then
        return "", false
    end

    local full_cmd = cmd .. " " .. platform_os.devnull_redirect()
    local ok, handle = pcall(io.popen, full_cmd)
    if not ok or not handle then
        return "", false
    end
    local output = handle:read("*a")
    handle:close()
    return output or "", true
end
-- ============================================================================
-- Directory Path Functions / 目录路径函数
-- ============================================================================
--[[
    获取用户主目录
    @return string 主目录路径
]]
function _M.get_home()
    -- 尝试环境变量
    local home = os.getenv("HOME")
    if home then
        return home
    end

    home = os.getenv("USERPROFILE")
    if home then
        return home
    end

    home = os.getenv("USER_HOME")
    if home then
        return home
    end

    -- 明确的回退方案
    if platform_os.is_windows() then
        local homedrive = os.getenv("HOMEDRIVE") or "C:"
        local homepath = os.getenv("HOMEPATH") or "\\Users\\Default"
        return homedrive .. homepath
    else
        return "/root"
    end
end
--[[
    获取临时目录
    @return string 临时目录路径
]]
function _M.get_temp()
    -- 尝试环境变量
    local tmp = os.getenv("TMPDIR")
    if tmp then
        return tmp
    end

    tmp = os.getenv("TEMP")
    if tmp then
        return tmp
    end

    tmp = os.getenv("TMP")
    if tmp then
        return tmp
    end

    -- 明确的回退方案
    if platform_os.is_windows() then
        return os.getenv("WINDIR") .. "\\Temp"
    else
        return "/tmp"
    end
end
--[[
    获取缓存目录
    Get cache directory
    @param app_name string 应用名称
    @return string 缓存目录路径
]]
function _M.get_cache_dir(app_name)
    local home = _M.get_home()

    if platform_os.is_windows() then
        local localappdata = os.getenv("LOCALAPPDATA")
        if localappdata then
            return localappdata .. sep .. app_name .. sep .. "cache"
        end
        return home .. sep .. "." .. app_name .. sep .. "cache"
    elseif platform_os.is_macos() then
        return home .. sep .. "Library" .. sep .. "Caches" .. sep .. app_name
    else
        local cache = os.getenv("XDG_CACHE_HOME")
        if cache then
            return cache .. sep .. app_name
        end
        return home .. sep .. ".cache" .. sep .. app_name
    end
end
--[[
    获取配置目录
    @param app_name string 应用名称
    @return string 配置目录路径
]]
function _M.get_config_dir(app_name)
    local home = _M.get_home()

    if platform_os.is_windows() then
        local appdata = os.getenv("APPDATA")
        if appdata then
            return appdata .. sep .. app_name
        end
        return home .. sep .. "." .. app_name
    elseif platform_os.is_macos() then
        return home .. sep .. "Library" .. sep .. "Preferences" .. sep .. app_name
    else
        local config = os.getenv("XDG_CONFIG_HOME")
        if config then
            return config .. sep .. app_name
        end
        return home .. sep .. ".config" .. sep .. app_name
    end
end
--[[
    获取数据目录
    @param app_name string 应用名称
    @return string 数据目录路径
]]
function _M.get_data_dir(app_name)
    local home = _M.get_home()

    if platform_os.is_windows() then
        local localappdata = os.getenv("LOCALAPPDATA")
        if localappdata then
            return localappdata .. sep .. app_name
        end
        return home .. sep .. "." .. app_name
    elseif platform_os.is_macos() then
        return home .. sep .. "Library" .. sep .. "Application Support" .. sep .. app_name
    else
        local data = os.getenv("XDG_DATA_HOME")
        if data then
            return data .. sep .. app_name
        end
        return home .. sep .. ".local" .. sep .. "share" .. sep .. app_name
    end
end
-- ============================================================================
-- Directory Operations / 目录操作 (Pure LuaFileSystem)
-- ============================================================================
--[[
    确保目录存在 (惰性创建)
    Ensure directory exists (pure LuaFileSystem)
    @param path string 目录路径
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.ensure_dir(path)
    if not path or type(path) ~= "string" then
        return false, "无效的路径参数"
    end

    -- 移除末尾分隔符
    path = path:gsub(sep .. "+$", "")

    -- 检查是否已存在
    local ok, attr = pcall(lfs.attributes, path)
    if ok and attr and attr.mode == "directory" then
        return true
    end

    -- 创建父目录链
    local parts = {}
    for part in path:gmatch("[^" .. sep .. "]+") do
        table.insert(parts, part)
    end

    local current = ""
    for i, part in ipairs(parts) do
        if i > 1 or path:sub(1, 1) == sep then
            current = current .. sep
        end
        current = current .. part

        -- 跳过空目录检查
        if current ~= "" and current ~= "." then
            local _, attr2 = pcall(lfs.attributes, current)
            if not (_ and attr2 and attr2.mode == "directory") then
                local _, err = pcall(lfs.mkdir, current)
                if not _ then
                    return false, "创建目录失败: " .. current .. " - " .. tostring(err)
                end
            end
        end
    end

    return true
end
--[[
    创建目录 (支持多级，纯 LuaFileSystem)
    @param path string 目录路径
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.mkdir(path)
    if not path or type(path) ~= "string" then
        return false, "无效的路径参数"
    end

    -- 移除末尾的分隔符
    path = path:gsub(sep .. "+$", "")

    -- 检查是否已存在
    local ok, attr = pcall(lfs.attributes, path)
    if ok and attr and attr.mode == "directory" then
        return true
    end

    -- 创建父目录
    local parent = path:match("^(.+)" .. sep)
    if parent and parent ~= path then
        local _, err2 = _M.mkdir(parent)
        if not _ then
            return false, err2
        end
    end

    -- 创建目录
    local _, err3 = pcall(lfs.mkdir, path)
    if not _ then
        return false, "创建目录失败: " .. path .. " - " .. tostring(err3)
    end

    return true
end
--[[
    删除目录（纯 LuaFileSystem 实现）
    Cross-platform directory removal (pure LuaFileSystem)
    @param path string 目录路径
    @param recursive boolean 是否递归删除
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.remove_dir(path, recursive)
    if not path or type(path) ~= "string" then
        return false, "无效的路径参数"
    end

    -- 移除末尾分隔符
    path = path:gsub(sep .. "+$", "")

    -- 检查目录是否存在
    local ok, attr = pcall(lfs.attributes, path)
    if not (ok and attr and attr.mode == "directory") then
        -- 目录不存在，视为成功
        return true
    end

    -- 使用 LuaFileSystem 递归删除
    local function remove_recursive(dir)
        local dir_ok, iter, state, var = pcall(lfs.dir, dir)
        if not dir_ok or not iter then
            return false, "无法读取目录: " .. dir
        end

        for file in iter, state, var do
            if file and file ~= "." and file ~= ".." then
                local full_path = dir .. sep .. file
                local attr_ok, attr2 = pcall(lfs.attributes, full_path)
                if attr_ok and attr2 then
                    if attr2.mode == "directory" then
                        local remove_ok, remove_err = remove_recursive(full_path)
                        if not remove_ok then
                            return false, remove_err
                        end
                        pcall(lfs.rmdir, full_path)
                    else
                        pcall(os.remove, full_path)
                    end
                end
            end
        end
        return true
    end

    if recursive then
        local rem_ok, rem_err = remove_recursive(path)
        if not rem_ok then
            return false, rem_err
        end
    end

    -- 删除空目录或目标目录本身
    local rmdir_ok, rmdir_err = pcall(lfs.rmdir, path)
    if not rmdir_ok then
        return false, "删除目录失败: " .. path .. " - " .. tostring(rmdir_err)
    end
    return true
end
-- ============================================================================
-- File Operations / 文件操作
-- ============================================================================
--[[
    获取目录大小 (纯 LuaFileSystem)
    Get directory size
    @param path string 目录路径
    @return number 字节数
    @return string|nil 错误信息
]]
function _M.get_dir_size(path)
    if not lfs_ok or not lfs then
        return 0, "LuaFileSystem 不可用"
    end

    local size = 0
    local function iterate_dir(dir)
        local ok, iter, state, var = pcall(lfs.dir, dir)
        if not ok or not iter then return end

        for file in iter, state, var do
            if file and file ~= "." and file ~= ".." then
                local full_path = dir .. sep .. file
                local _, attr = pcall(lfs.attributes, full_path)
                if _ and attr then
                    if attr.mode == "file" then
                        size = size + (attr.size or 0)
                    elseif attr.mode == "directory" then
                        iterate_dir(full_path)
                    end
                end
            end
        end
    end

    iterate_dir(path)
    return size
end
--[[
    获取文件修改时间 (纯 LuaFileSystem)
    Get file modification time
    @param path string 文件路径
    @return number Unix 时间戳
    @return string|nil 错误信息
]]
function _M.get_file_mtime(path)
    if not lfs_ok or not lfs then
        return 0, "LuaFileSystem 不可用"
    end

    local ok, attr = pcall(lfs.attributes, path)
    if ok and attr then
        return attr.modification
    end
    return 0, "无法获取文件属性: " .. path
end
--[[
    复制文件 (纯 Lua)
    Copy file
    @param src string 源文件
    @param dst string 目标文件
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.copy_file(src, dst)
    local f_src, err1 = io.open(src, "rb")
    if not f_src then
        return false, "无法打开源文件: " .. src .. " - " .. tostring(err1)
    end

    local content = f_src:read("*a")
    f_src:close()

    local f_dst, err2 = io.open(dst, "wb")
    if not f_dst then
        return false, "无法创建目标文件: " .. dst .. " - " .. tostring(err2)
    end

    local ok, err3 = f_dst:write(content)
    f_dst:close()

    if not ok then
        return false, "写入目标文件失败: " .. tostring(err3)
    end

    return true
end
--[[
    移动文件 (纯 Lua - 通过复制+删除实现)
    Move file
    @param src string 源文件
    @param dst string 目标文件
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.move_file(src, dst)
    -- 先复制
    local ok, err = _M.copy_file(src, dst)
    if not ok then
        return false, err
    end

    -- 删除原文件
    local _, err2 = os.remove(src)
    if not _ then
        return false, "移动文件后删除源文件失败: " .. tostring(err2)
    end

    return true
end
--[[
    Cross-platform directory listing (pure LuaFileSystem)
    跨平台目录列表（纯 LuaFileSystem）
    @param dirpath string 目录路径
    @return table 文件名列表（不含.和..）
    @return string|nil 错误信息
]]
function _M.list_files(dirpath)
    if not lfs_ok or not lfs then
        return {}, "LuaFileSystem 不可用"
    end

    local files = {}
    local ok, iter, state, var = pcall(lfs.dir, dirpath)
    if not ok or not iter then
        return {}, "无法读取目录: " .. dirpath
    end

    for file in iter, state, var do
        if file and file ~= "." and file ~= ".." then
            table.insert(files, file)
        end
    end

    return files
end
--[[
    列出目录文件 (纯 LuaFileSystem)
    List directory files
    @param path string 目录路径
    @param options table 选项 { recursive = bool, pattern = string }
    @return table 文件列表
    @return string|nil 错误信息
]]
function _M.list_files_ext(path, options)
    options = options or {}

    if not lfs_ok or not lfs then
        return {}, "LuaFileSystem 不可用"
    end

    local files = {}

    local function iterate_dir(dir, recursive_flag)
        local ok, iter, state, var = pcall(lfs.dir, dir)
        if not ok or not iter then return end

        for file in iter, state, var do
            if file and file ~= "." and file ~= ".." then
                local full_path = dir .. sep .. file
                local _, attr = pcall(lfs.attributes, full_path)
                if _ and attr then
                    if attr.mode == "file" then
                        if not options.pattern or file:find(options.pattern) then
                            table.insert(files, full_path)
                        end
                    elseif recursive_flag and attr.mode == "directory" then
                        iterate_dir(full_path, true)
                    end
                end
            end
        end
    end

    iterate_dir(path, options.recursive or false)
    return files
end
--[[
    查找文件 (纯 LuaFileSystem)
    Find files matching pattern
    @param dir string 目录
    @param pattern string 匹配模式 (glob style)
    @return table 文件列表
    @return string|nil 错误信息
]]
function _M.find_files(dir, pattern)
    if not lfs_ok or not lfs then
        return {}, "LuaFileSystem 不可用"
    end

    local files = {}
    local lua_pattern = pattern:gsub("%.", "%%."):gsub("%*", ".*")

    local function iterate_dir(d)
        local ok, iter, state, var = pcall(lfs.dir, d)
        if not ok or not iter then return end

        for file in iter, state, var do
            if file and file ~= "." and file ~= ".." then
                local full_path = d .. sep .. file
                local _, attr = pcall(lfs.attributes, full_path)
                if _ and attr then
                    if attr.mode == "file" and file:match(lua_pattern) then
                        table.insert(files, full_path)
                    elseif attr.mode == "directory" then
                        iterate_dir(full_path)
                    end
                end
            end
        end
    end

    iterate_dir(dir)
    return files
end
--[[
    检查文件是否存在
    Check if file exists
    @param path string 文件路径
    @return boolean 是否存在
]]
function _M.file_exists(path)
    local ok, attr = pcall(lfs.attributes, path)
    return ok and attr ~= nil
end
--[[
    检查是否为目录
    Check if path is directory
    @param path string 路径
    @return boolean 是否为目录
]]
function _M.is_directory(path)
    local ok, attr = pcall(lfs.attributes, path)
    return ok and attr and attr.mode == "directory"
end
--[[
    获取文件大小
    Get file size
    @param path string 文件路径
    @return number 文件大小（字节）
    @return string|nil 错误信息
]]
function _M.get_file_size(path)
    local ok, attr = pcall(lfs.attributes, path)
    if ok and attr and attr.mode == "file" then
        return attr.size or 0
    end
    return 0, "无法获取文件大小: " .. path
end
-- ============================================================================
-- LFS Status / LFS 状态
-- ============================================================================
--[[
    检查 LuaFileSystem 是否可用
    Check if LuaFileSystem is available
    @return boolean 是否可用
    @return string 状态信息
]]
function _M.lfs_available()
    if lfs_ok and lfs then
        return true, "LuaFileSystem 正常"
    end
    return false, "LuaFileSystem 不可用"
end
return _M
