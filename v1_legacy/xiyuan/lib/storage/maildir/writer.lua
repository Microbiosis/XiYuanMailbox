--[[
    Maildir Writer Module
    Maildir 写入模块

    Provides email writing functionality for Maildir storage
    为 Maildir 存储提供邮件写入功能

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- Path separator / 路径分隔符
-- Dependencies / 依赖
local common = require("xiyuan.lib.utils.common")
local reader = require("xiyuan.lib.storage.maildir.reader")
--[[
    Generate random string
    生成随机字符串

    @param length number Length / 长度
    @return string Random string / 随机字符串
]]
local function random_string(length)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local result = {}
    for _ = 1, length do
        table.insert(result, chars:sub(math.random(1, #chars), math.random(1, #chars)))
    end
    return table.concat(result)
end
--[[
    Get current time
    获取当前时间

    @return number Seconds / 秒
    @return number Microseconds / 微秒
]]
local function get_time()
    local t = os.time()
    return t, math.random(100000, 999999)
end
--[[
    Generate unique filename
    生成唯一文件名

    @param self table Maildir instance / Maildir 实例
    @return string Unique filename / 唯一文件名
]]
function _M.make_unique_filename(self)
    local time_sec, time_usec = get_time()
    local counter = self.counter or 0
    self.counter = counter + 1

    local hostname = self.hostname
    local pid = self.pid

    return string.format("%d.M%dP%d%s_%s",
        time_sec,
        time_usec,
        pid,
        hostname,
        random_string(16)
    )
end
--[[
    Save email to new directory
    保存邮件到 new 目录

    @param self table Maildir instance / Maildir 实例
    @param content string Email content / 邮件内容
    @param flags string Flags (optional) / 标志 (可选)
    @return string|nil Saved filename / 保存的文件名
    @return string|nil Error message / 错误消息
]]
function _M.save(self, content, flags)
    -- Validate content / 验证内容
    if not content or type(content) ~= "string" then
        return nil, "Invalid content"
    end

    local filename = _M.make_unique_filename(self)
    local tmp_path, err = reader.validate_maildir_path(self.path, "tmp", filename)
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
    local final_path, path_err = reader.validate_maildir_path(self.path, final_subdir, filename)
    if not final_path then
        -- Clean up temp file on validation failure / 验证失败时清理临时文件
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
        -- Clean up temp file on rename failure / 重命名失败时清理临时文件
        os.remove(tmp_path)
        return nil, "Failed to move file: " .. (rename_err or "unknown")
    end

    return filename
end
--[[
    Delete email
    删除邮件

    @param self table Maildir instance / Maildir 实例
    @param filename string Filename / 文件名
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function _M.delete(self, filename)
    -- Validate filename / 验证文件名
    if not filename or type(filename) ~= "string" or filename == "" then
        return false, "Invalid filename"
    end

    -- Try cur directory first / 优先尝试 cur 目录
    local path, err = reader.validate_maildir_path(self.path, "cur", filename)
    local file

    if path then
        file = io.open(path, "r")
        if file then
            file:close()
        end
    end

    -- If not found in cur, try new / 如果在cur中找不到，尝试new
    if not file then
        path, err = reader.validate_maildir_path(self.path, "new", filename)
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
    Set email flags
    设置邮件标志

    @param self table Maildir instance / Maildir 实例
    @param filename string Filename / 文件名
    @param flags string New flags / 新标志
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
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
    local old_path, path_err = reader.validate_maildir_path(self.path, "new", filename)
    local file
    local actual_filename = filename

    if old_path then
        file = io.open(old_path, "r")
    end

    if not file then
        -- Try to find in cur directory / 尝试在cur目录中查找
        for _, f in ipairs(reader.list_cur(self)) do
            local base_name = filename:gsub("%:2,.*$", "")
            local safe_pattern = "^" .. (base_name:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1"))
            if f:match(safe_pattern) then
                old_path, path_err = reader.validate_maildir_path(self.path, "cur", f)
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
    local new_path, new_path_err = reader.validate_maildir_path(self.path, "cur", new_name)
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
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
