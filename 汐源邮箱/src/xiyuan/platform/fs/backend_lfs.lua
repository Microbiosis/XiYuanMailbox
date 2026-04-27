--[[
    LuaFileSystem 后端实现
    Author: Microbiosis
    Version: 1.0.0
]]
local lfs_avail, lfs_module = pcall(require, "lfs")
if not lfs_avail then
    error("LuaFileSystem 未安装: " .. tostring(lfs_module))
end
local lfs = lfs_module
local path_utils = require("xiyuan.platform.utils.path")
local _M = {}
-- 读取文件
function _M.read(path)
    local file, read_err = io.open(path, "r")
    if not file then
        return nil, read_err
    end
    local content = file:read("*a")
    file:close()
    return content, nil
end
-- 写入文件
function _M.write(path, content)
    local file, write_err = io.open(path, "w")
    if not file then
        return false, write_err
    end
    local write_ok, write_err2 = file:write(content)
    file:close()
    if not write_ok then
        return false, write_err2
    end
    return true, nil
end
-- 追加写入
function _M.append(path, content)
    local file, append_err = io.open(path, "a")
    if not file then
        return false, append_err
    end
    local append_ok, append_err2 = file:write(content)
    file:close()
    if not append_ok then
        return false, append_err2
    end
    return true, nil
end
--[[
    检查存在
]]
function _M.exists(path)
    return lfs.attributes(path, "mode") ~= nil
end
--[[
    检查目录
]]
function _M.isdir(path)
    return lfs.attributes(path, "mode") == "directory"
end
--[[
    检查文件
]]
function _M.isfile(path)
    local mode = lfs.attributes(path, "mode")
    return mode == "file" or mode == "link"
end
--[[
    创建目录
]]
function _M.mkdir(path)
    local mkdir_ok, mkdir_err = lfs.mkdir(path)
    if not mkdir_ok then
        return false, mkdir_err
    end
    return true, nil
end
--[[
    递归创建目录
]]
function _M.mkdir_recursive(path)
    -- 规范化路径
    local normalized = path_utils.normalize(path)

    -- 检查是否已存在
    if lfs.attributes(normalized, "mode") == "directory" then
        return true, nil
    end

    -- 分割路径
    local parts = {}
    for part in string.gmatch(normalized, "[^" .. path_utils.sep .. "]+") do
        table.insert(parts, part)
    end

    -- 逐级创建
    local current = ""
    if string.match(normalized, "^" .. path_utils.sep) then
        current = path_utils.sep
    elseif string.match(normalized, "^[a-zA-Z]:") then
        current = string.match(normalized, "^[a-zA-Z]+")
    end

    for _, part in ipairs(parts) do
        if current ~= path_utils.sep and current ~= "" then
            current = current .. path_utils.sep .. part
        else
            current = current .. part
        end

        local mode = lfs.attributes(current, "mode")
        if mode == nil then
            local mk_ok, mk_err = lfs.mkdir(current)
            if not mk_ok then
                return false, mk_err
            end
        elseif mode ~= "directory" then
            return false, "路径已存在且不是目录: " .. current
        end
    end

    return true, nil
end
--[[
    删除目录
]]
function _M.rmdir(path)
    return lfs.rmdir(path)
end
--[[
    递归删除目录
]]
function _M.rmdir_recursive(path)
    -- 先删除目录下所有内容
    for entry in lfs.dir(path) do
        if entry ~= "." and entry ~= ".." then
            local fullpath = path .. path_utils.sep .. entry
            local mode = lfs.attributes(fullpath, "mode")
            if mode == "directory" then
                _M.rmdir_recursive(fullpath)
            else
                os.remove(fullpath)
            end
        end
    end
    return lfs.rmdir(path)
end
--[[
    列出目录（数组版本）
]]
function _M.listdir(path)
    local entries = {}
    for entry in lfs.dir(path) do
        if entry ~= "." and entry ~= ".." then
            table.insert(entries, entry)
        end
    end
    return entries
end
--[[
    遍历目录
]]
function _M.walkdir(path, callback)
    for entry in lfs.dir(path) do
        if entry ~= "." and entry ~= ".." then
            local fullpath = path .. path_utils.sep .. entry
            local attr = _M.stat(fullpath)
            callback(fullpath, attr)
            if attr.mode == "directory" then
                _M.walkdir(fullpath, callback)
            end
        end
    end
end
--[[
    复制文件
]]
function _M.copy(src, dst)
    local content, copy_err = _M.read(src)
    if not content then
        return false, copy_err
    end
    local dst_dir = path_utils.dirname(dst)
    if not _M.isdir(dst_dir) then
        local mkdir_ok, mkdir_err = _M.mkdir_recursive(dst_dir)
        if not mkdir_ok then
            return false, mkdir_err
        end
    end
    return _M.write(dst, content)
end
function _M.move(src, dst)
    local copy_ok, move_err = _M.copy(src, dst)
    if not copy_ok then
        return false, move_err
    end
    return _M.remove(src)
end
--[[
    删除文件
]]
function _M.remove(path)
    return os.remove(path)
end
--[[
    获取文件属性
]]
function _M.stat(path)
    local attr, err = lfs.attributes(path)
    if not attr then
        return nil, err
    end
    return attr
end
--[[
    获取文件大小
]]
function _M.size(path)
    local attr = lfs.attributes(path)
    return attr and attr.size or nil
end
--[[
    获取修改时间
]]
function _M.mtime(path)
    local attr = lfs.attributes(path)
    return attr and attr.modification or nil
end
--[[
    获取创建时间
]]
function _M.ctime(path)
    local attr = lfs.attributes(path)
    return attr and attr.change or nil
end
--[[
    获取访问权限
]]
function _M.mode(path)
    local attr = lfs.attributes(path)
    return attr and attr.mode or nil
end
--[[
    设置修改时间
]]
function _M.setmtime(path, mtime)
    -- lfs 不直接支持设置时间，使用 touch 命令
    local os_name = package.config:sub(1,1) == "\\" and "Windows" or "Unix"
    local cmd
    if os_name == "Windows" then
        cmd = string.format(
            'powershell -Command "(Get-Item %q).LastWriteTime = ' ..
            '[DateTime]::FromUnixTime(%d)"',
            path, mtime
        )
    else
        cmd = string.format('touch -t %s %q', os.date("%Y%m%d%H%M.%S", mtime), path)
    end
    return os.execute(cmd) == 0
end
--[[
    创建文件锁
]]
function _M.lock(path, mode)
    local lock_file, lock_err = io.open(path, "w")
    if not lock_file then
        return nil, lock_err
    end
    local lock_mode = mode == "shared" and "r" or "r+"
    local lock_handle, lock_err2 = io.open(path, lock_mode)
    if not lock_handle then
        lock_file:close()
        return nil, lock_err2
    end
    local fd = tonumber(lock_handle:seek())
    local lock_type = mode == "shared" and "r" or "w"
    local lock_ok, lock_err3 = lfs.lock(lock_handle, lock_type)
    if not lock_ok then
        lock_handle:close()
        lock_file:close()
        return nil, lock_err3
    end
    local lock_obj = {
        path = path,
        mode = mode,
        handle = lock_handle,
        file = lock_file,
        fd = fd,
        released = false,
    }
    setmetatable(lock_obj, {
        __index = {
            release = function(self)
                if self.released then
                    return true
                end
                local unlock_ok, unlock_err = lfs.unlock(self.handle)
                self.handle:close()
                self.file:close()
                self.released = true
                return unlock_ok, unlock_err
            end
        },
        __gc = function(self)
            if not self.released then
                pcall(lfs.unlock, self.handle)
                pcall(self.handle.close, self.handle)
                pcall(self.file.close, self.file)
            end
        end
    })
    return lock_obj
end
--[[
    获取当前工作目录
]]
function _M.cwd()
    return lfs.currentdir()
end
--[[
    更改工作目录
]]
function _M.chdir(path)
    return lfs.chdir(path)
end
--[[
    获取临时目录
]]
function _M.tmpdir()
    local tmp = os.getenv("TMPDIR") or os.getenv("TEMP") or os.getenv("TMP")
    if not tmp then
        if package.config:sub(1,1) == "\\" then
            tmp = "C:\\Windows\\Temp"
        else
            tmp = "/tmp"
        end
    end
    return tmp
end
--[[
    创建临时文件
]]
function _M.tmpfile(prefix)
    local tmpdir = _M.tmpdir()
    local name = string.format("%s_%s_%d.tmp",
        prefix or "xiyuan",
        os.date("%Y%m%d%H%M%S"),
        math.random(1000, 9999))
    local path = tmpdir .. path_utils.sep .. name

    local file, err = io.open(path, "w")
    if not file then
        return nil, err
    end
    file:close()
    return path
end
return _M
