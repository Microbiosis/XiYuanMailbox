--[[
    Maildir Reader Module
    Maildir 读取模块

    Provides email reading functionality for Maildir storage
    为 Maildir 存储提供邮件读取功能

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- Path separator / 路径分隔符
local sep = package.config:sub(1, 1)
-- Dependencies / 依赖
local common = require("xiyuan.lib.utils.common")
--[[
    Validate maildir path for secure file operations
    验证 Maildir 路径以进行安全文件操作

    @param base_path string Base maildir path / 基础邮件目录路径
    @param subdir string Subdirectory name / 子目录名称
    @param filename string Filename to validate / 要验证的文件名
    @return string|nil Validated path / 验证后的路径
    @return string|nil Error message / 错误消息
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

    -- Check for path traversal attempts / 检查路径遍历尝试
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

    -- Additional check for empty filename after sanitization / 清理后再次检查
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
    Read email content
    读取邮件内容

    @param self table Maildir instance / Maildir 实例
    @param filename string Filename / 文件名
    @return string|nil Email content / 邮件内容
    @return string|nil Error message / 错误消息
]]
function _M.read_email(self, filename)
    -- Validate filename / 验证文件名
    if not filename or type(filename) ~= "string" then
        return nil, "Invalid filename"
    end

    -- Try cur directory first / 优先尝试 cur 目录
    local path, _ = validate_maildir_path(self.path, "cur", filename)
    if path then
        local file = io.open(path, "r")
        if file then
            local content = file:read("*all")
            file:close()
            return content
        end
    end

    -- Try new directory / 尝试 new 目录
    path = validate_maildir_path(self.path, "new", filename)
    if path then
        local file = io.open(path, "r")
        if file then
            local content = file:read("*all")
            file:close()
            return content
        end
    end

    return nil, "File not found"
end
--[[
    List files in a subdirectory
    列出子目录中的文件

    @param self table Maildir instance / Maildir 实例
    @param subdir string Subdirectory / 子目录
    @return table List of filenames / 文件名列表
]]
function _M.list_files(self, subdir)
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
    local lfs_ok, lfs = pcall(require, "_lfs")
    if not lfs_ok then
        lfs_ok, lfs = pcall(require, "lfs")
    end
    if lfs_ok and lfs then
        local dir_ok, iter, state, var = pcall(lfs.dir, dirpath)
        if dir_ok and iter then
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

    return platform_list.list_files(safe_dirpath)
end
--[[
    Get list of new emails
    获取新邮件列表

    @param self table Maildir instance / Maildir 实例
    @return table List of filenames / 文件名列表
]]
function _M.list_new(self)
    return _M.list_files(self, "new")
end
--[[
    Get list of current emails
    获取当前邮件列表

    @param self table Maildir instance / Maildir 实例
    @return table List of filenames / 文件名列表
]]
function _M.list_cur(self)
    return _M.list_files(self, "cur")
end
--[[
    Parse flags from filename
    从文件名解析标志

    @param filename string Filename / 文件名
    @return string Flags string / 标志字符串
]]
function _M.parse_flags(filename)
    local flags = filename:match("%:2,(.+)$")
    return flags or ""
end
--[[
    Get email count
    获取邮件数量

    @param self table Maildir instance / Maildir 实例
    @return number New email count / 新邮件数量
    @return number Current email count / 当前邮件数量
]]
function _M.count(self)
    local new_count = #_M.list_new(self)
    local cur_count = #_M.list_cur(self)
    return new_count, cur_count
end
-- Module export / 模块导出
_M._VERSION = "1.0"
_M.validate_maildir_path = validate_maildir_path
return _M
