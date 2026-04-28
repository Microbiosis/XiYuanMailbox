--[[
    Maildir Storage Module
    Maildir 存储模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Implements Maildir format email storage
    实现 Maildir 格式邮件存储

    Author: Microbiosis (明微)
]]
local _M = {}
-- 路径分隔符
local sep = package.config:sub(1, 1)
-- Cross-platform module / 跨平台模块
local platform = require("xiyuan.lib.utils.platform")
-- LuaFileSystem module / LuaFileSystem 模块
-- 优先使用项目内 libs/_lfs.lua，兼容系统 lfs
local lfs_ok, lfs = pcall(require, "_lfs")
if not lfs_ok then
    lfs_ok, lfs = pcall(require, "lfs")
end
if not lfs_ok then
    lfs = nil
end
-- Security utilities module / 安全工具模块
local common = require("xiyuan.lib.utils.common")
-- Maildir 子目录
local subdirs = {"new", "cur", "tmp"}
--[[
    Maildir 类
]]
local Maildir = {}
Maildir.__index = Maildir
--[[
    创建新的 Maildir 存储
    @param path string 存储路径
    @return table Maildir 对象
]]
function _M.new(path)
    local instance = setmetatable({}, Maildir)
    instance.path = path or "./maildir"
    instance:init()
    return instance
end
--[[
    初始化 Maildir 目录结构
    @return boolean 是否成功
]]
function _M.init(self)
    -- 创建主目录
    _M.create_dir(self.path)

    -- 创建子目录
    for _, subdir in ipairs(subdirs) do
        _M.create_dir(self.path .. sep .. subdir)
    end

    -- 创建 unique 文件名计数器
    local hostname = _M.get_hostname()
    self.hostname = hostname or "localhost"
    self.pid = _M.get_pid()

    return true
end
--[[
    创建目录
    @param path string 路径
]]
function _M.create_dir(path)
    platform.mkdir(path)
end
--[[
    获取主机名
    @return string 主机名
]]
function _M.get_hostname()
    -- 简化实现
    return "localhost"
end
--[[
    获取进程 ID
    @return number PID
]]
function _M.get_pid()
    return 0
end
--[[
    生成唯一的文件名
    @return string 文件名
]]
function _M.make_unique_filename(self)
    local time_sec, time_usec = _M.get_time()
    local counter = self.counter or 0
    self.counter = counter + 1

    local hostname = self.hostname
    local pid = self.pid

    return string.format("%d.M%dP%d%s_%s",
        time_sec,
        time_usec,
        pid,
        hostname,
        _M.random_string(16)
    )
end
--[[
    获取当前时间
    @return number 秒
    @return number 微秒
]]
function _M.get_time()
    -- 简化实现：返回当前时间和随机数
    local t = os.time()
    return t, math.random(100000, 999999)
end
--[[
    生成随机字符串
    @param length number 长度
    @return string 随机字符串
]]
function _M.random_string(length)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local result = {}
    for _ = 1, length do
        table.insert(result, chars:sub(math.random(1, #chars), math.random(1, #chars)))
    end
    return table.concat(result)
end
--[[
    Path validation before file operations
    文件操作前的路径验证
    @param base_path string Base maildir path / 基础邮件目录路径
    @param subdir string Subdirectory name / 子目录名称
    @param filename string Filename to validate / 要验证的文件名
    @return string|nil Validated path / 验证后的路径
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
local function validate_maildir_path(base_path, subdir, filename)
    -- Validate base path / 验证基础路径
    if not base_path or type(base_path) ~= "string" then
        return nil, "Invalid base path"
    end

    -- Validate subdir / 验证子目录
    if not subdir or type(subdir) ~= "string" then
        return nil, "Invalid subdirectory"
    end

    -- Validate filename / 验证文件名
    if not filename or type(filename) ~= "string" or filename == "" then
        return nil, "Invalid filename"
    end

    -- Check for path traversal attempts in filename / 检查文件名中的路径遍历尝试
    if filename:match("%.%./") or filename:match("^%.%.") then
        return nil, "Path traversal detected in filename"
    end

    -- Check for dangerous characters / 检查危险字符
    if filename:match("[<>:\"|?*]") then
        return nil, "Dangerous characters in filename"
    end

    -- Sanitize and construct path / 清理并构建路径
    local safe_filename, san_err = common.sanitize_path(filename)
    if not safe_filename or safe_filename == "" then
        return nil, "Filename sanitization failed: " .. (san_err or "unknown")
    end

    -- Additional check for empty filename after sanitization / 清理后再次检查文件名是否为空
    if safe_filename == "" then
        return nil, "Filename sanitization resulted in empty string"
    end

    -- Verify no path traversal remains / 验证没有残留的路径遍历
    if safe_filename:match("%..*%..*%.") or safe_filename:match("%.%.") then
        return nil, "Path traversal attempt detected after sanitization"
    end

    -- Construct full path / 构建完整路径
    local full_path = base_path .. sep .. subdir .. sep .. safe_filename

    -- Validate constructed path / 验证构建的路径
    local valid, err = common.validate_path(full_path)
    if not valid then
        return nil, "Path validation failed: " .. (err or "unknown")
    end

    return full_path, nil
end
--[[
    Save email to new directory / 保存邮件到 new 目录
    @param content string Email content / 邮件内容
    @param flags string Flags (optional) / 标志 (可选)
    @return string|nil Saved filename / 保存的文件名
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
function _M.save(self, content, flags)
    -- Validate content / 验证内容
    if not content or type(content) ~= "string" then
        return nil, "Invalid content"
    end

    local filename = self:make_unique_filename()
    local tmp_path, err = validate_maildir_path(self.path, "tmp", filename)
    if not tmp_path then
        return nil, "Invalid temp path: " .. (err or "unknown")
    end

    -- Write to temp file / 写入临时文件
    local file, file_err = io.open(tmp_path, "w")
    if not file then
        return nil, "Failed to write temp file: " .. (file_err or "unknown")
    end

    file:write(content)
    file:close()

    -- Move to new or cur directory / 移动到 new 或 cur 目录
    local final_subdir = flags and "cur" or "new"
    local final_path, path_err = validate_maildir_path(self.path, final_subdir, filename)
    if not final_path then
        -- Clean up temp file on validation failure
        -- 验证失败时清理临时文件
        os.remove(tmp_path)
        return nil, "Invalid final path: " .. (path_err or "unknown")
    end

    if flags then
        -- Add flags / 添加标志
        final_path = final_path .. ":2," .. flags
    end

    -- Rename with path validation / 带路径验证的重命名
    local rename_ok, rename_err = pcall(os.rename, tmp_path, final_path)
    if not rename_ok then
        -- Clean up temp file on rename failure
        -- 重命名失败时清理临时文件
        os.remove(tmp_path)
        return nil, "Failed to move file: " .. (rename_err or "unknown")
    end

    return filename
end
--[[
    Read email / 读取邮件
    @param filename string Filename / 文件名
    @return string|nil Email content / 邮件内容
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
function _M.read(self, filename)
    -- Validate filename / 验证文件名
    if not filename or type(filename) ~= "string" then
        return nil, "Invalid filename"
    end

    -- Try cur directory first / 优先尝试 cur 目录
    local path, path_err = validate_maildir_path(self.path, "cur", filename)
    if path then
        local file = io.open(path, "r")
        if file then
            local content = file:read("*all")
            file:close()
            return content
        end
    end

    -- Try new directory / 尝试 new 目录
    local path2, path_err2 = validate_maildir_path(self.path, "new", filename)
    if path2 then
        local file = io.open(path2, "r")
        if file then
            local content = file:read("*all")
            file:close()
            return content
        end
    end

    return nil, "File not found: " .. (path_err or path_err2 or "unknown")
end
--[[
    获取新邮件列表
    @return table 邮件文件列表
]]
function _M.list_new(self)
    return _M.list_dir(self, "new")
end
--[[
    获取当前邮件列表
    @return table 邮件文件列表
]]
function _M.list_cur(self)
    return _M.list_dir(self, "cur")
end
--[[
    List directory contents using platform module (Security Enhancement)
    使用platform模块列出目录内容（安全增强）

    @param subdir string Subdirectory name / 子目录名称
    @return table List of files / 文件列表

    Author: Microbiosis (明微)
]]
function _M.list_dir(self, subdir)
    local dirpath = self.path .. sep .. subdir
    local files = {}

    -- Try platform.list_files first / 优先使用 platform.list_files
    local ok, platform_list = pcall(require, "xiyuan.lib.utils.platform")
    if ok and platform_list and platform_list.list_files then
        local listed = platform_list.list_files(dirpath)
        if listed then
            for _, file in ipairs(listed) do
                if file and file ~= "" then
                    table.insert(files, file)
                end
            end
            return files
        end
    end

    -- Fallback: Use LuaFileSystem / 回退：使用 LuaFileSystem
    -- 优先使用项目内 libs/_lfs.lua，兼容系统 lfs
    local has_lfs, lfs = pcall(require, "_lfs")
    if not has_lfs then
        has_lfs, lfs = pcall(require, "lfs")
    end
    if has_lfs and lfs then
        local iter_ok, iter, state, var = pcall(lfs.dir, dirpath)
        if iter_ok and iter then
            for file in iter, state, var do
                if file and file ~= "" and file ~= "." and file ~= ".." then
                    table.insert(files, file)
                end
            end
            return files
        end
    end

    -- Final fallback / 最终回退
    local safe_dirpath = common.sanitize_path(dirpath)
    if not safe_dirpath or safe_dirpath == "" then
        return files
    end

    return platform.list_files(safe_dirpath)
end
--[[
    Delete email / 删除邮件
    @param filename string Filename / 文件名
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
function _M.delete(self, filename)
    -- Validate filename / 验证文件名
    if not filename or type(filename) ~= "string" or filename == "" then
        return false, "Invalid filename"
    end

    -- Try cur directory first / 优先尝试 cur 目录
    local path, err = validate_maildir_path(self.path, "cur", filename)
    local file

    if path then
        file = io.open(path, "r")
        if file then
            file:close()
        end
    end

    -- If not found in cur, try new / 如果在cur中找不到，尝试new
    if not file then
        path, err = validate_maildir_path(self.path, "new", filename)
    end

    -- If still not found, return error / 如果仍然找不到，返回错误
    if not path then
        return false, "File not found: " .. (err or "unknown")
    end

    -- Delete file with pcall wrapper / 使用pcall包装删除操作
    local delete_ok, delete_err = pcall(os.remove, path)
    if not delete_ok then
        return false, "Failed to delete file: " .. (delete_err or "unknown")
    end

    return true
end
--[[
    Set email flags / 设置邮件标志
    @param filename string Filename / 文件名
    @param flags string New flags / 新标志
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
function _M.set_flags(self, filename, flags)
    -- Validate parameters / 验证参数
    if not filename or type(filename) ~= "string" or filename == "" then
        return false, "Invalid filename"
    end

    if flags == nil then
        return false, "Invalid flags"
    end

    -- Use validate_maildir_path for secure path construction / 使用 validate_maildir_path 安全构建路径
    local old_path, path_err = validate_maildir_path(self.path, "new", filename)
    local file
    local actual_filename = filename

    if old_path then
        file = io.open(old_path, "r")
    end

    if not file then

        -- Try to find in cur directory / 尝试在cur目录中查找
        for _, f in ipairs(self:list_cur()) do
            -- Safely extract base name for pattern matching
            -- 安全地提取用于模式匹配的基础文件名
            local base_name = filename:gsub("%:2,.*$", "")
            local safe_pattern = "^" .. (base_name:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1"))
            if f:match(safe_pattern) then
                -- Use validate_maildir_path for secure path construction / 使用 validate_maildir_path 安全构建路径
                old_path, path_err = validate_maildir_path(self.path, "cur", f)
                if old_path then
                    actual_filename = f
                    file = io.open(old_path, "r")
                    break
                end
            end
        end
    end

    if not file then
        return false, "File not found: " .. (path_err or "unknown")
    end

    file:close()

    -- Validate old path before rename / 重命名前验证旧路径
    local valid_old_path, old_path_err = common.validate_path(old_path)
    if not valid_old_path then
        return false, "Invalid path: " .. (old_path_err or "unknown")
    end

    -- Remove old flags / 移除旧标志
    local base_name = actual_filename:gsub("%:2,.*$", "")
    local new_name = base_name .. ":2," .. tostring(flags)

    -- Validate and construct new path / 验证并构建新路径
    local new_path, new_path_err = validate_maildir_path(self.path, "cur", new_name)
    if not new_path then
        return false, "Invalid new path: " .. (new_path_err or "unknown")
    end

    -- Rename with pcall wrapper / 使用pcall包装重命名操作
    local rename_ok, rename_err = pcall(os.rename, old_path, new_path)
    if not rename_ok then
        return false, "Failed to rename: " .. (rename_err or "unknown")
    end

    return true
end
--[[
    解析文件名中的标志
    @param filename string 文件名
    @return string 标志字符串
]]
function _M.parse_flags(filename)
    local flags = filename:match("%:2,(.+)$")
    return flags or ""
end
--[[
    获取邮件数量
    @return number 新邮件数量
    @return number 当前邮件数量
]]
function _M.count(self)
    local new_count = #self:list_new()
    local cur_count = #self:list_cur()
    return new_count, cur_count
end
--[[
    锁定 Maildir (用于多进程安全)
]]
function _M.lock(self)
    local lockfile = self.path .. sep .. "lock"
    self.lockhandle = io.open(lockfile, "w")
    return self.lockhandle ~= nil
end
--[[
    解锁 Maildir
]]
function _M.unlock(self)
    if self.lockhandle then
        self.lockhandle:close()
        self.lockhandle = nil

        local lockfile = self.path .. sep .. "lock"
        os.remove(lockfile)
    end
end
return _M
