--[[
    跨平台文件系统模块 / Cross-Platform File System Module

    支持：
    - LuaFileSystem (优先) - 来自 xiyuan.libs
    - 纯 Lua 回退方案

    @module xiyuan.platform.fs
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 统一库加载
--------------------------------------------------------------------------------

local libs = require("xiyuan.libs")

--------------------------------------------------------------------------------
-- 内部状态
--------------------------------------------------------------------------------

local lfs = nil           -- LuaFileSystem 模块
local use_lfs = false     -- 是否使用 LuaFileSystem
local path_sep = "/"      -- 路径分隔符
local cwd = "."           -- 当前工作目录

--------------------------------------------------------------------------------
-- 初始化
--------------------------------------------------------------------------------

function _M.init()
    -- 使用统一的 libs 模块加载 LuaFileSystem
    local loaded_lfs, ok = libs.lfs()
    lfs = loaded_lfs
    use_lfs = ok

    if use_lfs then
        lfs.chdir(".")
    end

    -- 检测路径分隔符
    if package.config then
        local sep = package.config:sub(1,1)
        path_sep = (sep == "\\") and "\\" or "/"
    end

    -- 获取当前工作目录
    cwd = _M.currentdir() or "."

    return use_lfs
end

--------------------------------------------------------------------------------
-- LuaFileSystem 封装
--------------------------------------------------------------------------------

--[[
    读取文件内容
    @param filepath string 文件路径
    @return string|nil 内容
    @return string|nil 错误信息
]]
function _M.read(filepath)
    local file, err = io.open(filepath, "r")
    if not file then
        return nil, err
    end
    local content = file:read("*a")
    file:close()
    return content
end

--[[
    写入文件内容
    @param filepath string 文件路径
    @param content string 内容
    @return boolean 成功
    @return string|nil 错误信息
]]
function _M.write(filepath, content)
    local file, err = io.open(filepath, "w")
    if not file then
        return false, err
    end
    local ok, write_err = file:write(content)
    file:close()
    if not ok then
        return false, write_err
    end
    return true
end

--[[
    追加文件内容
    @param filepath string 文件路径
    @param content string 内容
    @return boolean 成功
    @return string|nil 错误信息
]]
function _M.append(filepath, content)
    local file, err = io.open(filepath, "a")
    if not file then
        return false, err
    end
    local ok, write_err = file:write(content)
    file:close()
    if not ok then
        return false, write_err
    end
    return true
end

--[[
    检查文件是否存在
    @param filepath string 文件路径
    @return boolean 是否存在
]]
function _M.exists(filepath)
    local file = io.open(filepath, "r")
    if file then
        file:close()
        return true
    end
    return false
end

--[[
    删除文件
    @param filepath string 文件路径
    @return boolean 成功
    @return string|nil 错误信息
]]
function _M.remove(filepath)
    local ok, err = os.remove(filepath)
    return ok, err
end

--[[
    重命名文件
    @param old_path string 原路径
    @param new_path string 新路径
    @return boolean 成功
    @return string|nil 错误信息
]]
function _M.rename(old_path, new_path)
    local ok, err = os.rename(old_path, new_path)
    return ok, err
end

--[[
    复制文件
    @param src string 源文件
    @param dst string 目标文件
    @return boolean 成功
    @return string|nil 错误信息
]]
function _M.copy(src, dst)
    local content, err = _M.read(src)
    if not content then
        return false, err
    end
    return _M.write(dst, content)
end

--[[
    获取文件大小
    @param filepath string 文件路径
    @return number|nil 大小（字节）
]]
function _M.size(filepath)
    if use_lfs then
        local attr, err = lfs.attributes(filepath)
        if attr then
            return attr.size
        end
        return nil, err
    end

    local file = io.open(filepath, "r")
    if not file then
        return nil
    end
    file:seek("end")
    local size = file:tell()
    file:close()
    return size
end

--[[
    获取文件信息
    @param filepath string 文件路径
    @return table|nil 文件属性
]]
function _M.attributes(filepath)
    if use_lfs then
        return lfs.attributes(filepath)
    end

    -- 简化回退实现
    local file = io.open(filepath, "r")
    if not file then
        return nil
    end
    file:close()

    return {
        mode = "file",
        size = _M.size(filepath) or 0,
        mtime = 0
    }
end

--[[
    检查是否为目录
    @param filepath string 路径
    @return boolean 是否目录
]]
function _M.isdir(filepath)
    if use_lfs then
        local attr = lfs.attributes(filepath)
        return attr ~= nil and attr.mode == "directory"
    end

    -- 简化检测
    local ok, err = os.rename(filepath, filepath)
    if not ok then
        return false
    end
    os.rename(filepath, filepath) -- 恢复
    return true
end

--[[
    检查是否为文件
    @param filepath string 路径
    @return boolean 是否文件
]]
function _M.isfile(filepath)
    if use_lfs then
        local attr = lfs.attributes(filepath)
        return attr ~= nil and attr.mode == "file"
    end
    -- Fallback: 检查是否为文件（非目录）
    local ok, attr = pcall(io.open, filepath, "r")
    if ok and attr then
        attr:close()
        return true
    end
    return false
end
_M.is_file = _M.isfile

--[[
    检查是否为符号链接
    @param filepath string 路径
    @return boolean 是否符号链接
]]
function _M.islink(filepath)
    if use_lfs then
        local attr = lfs.symlinkattributes(filepath)
        return attr ~= nil and attr.mode == "link"
    end
    return false
end

--[[
    检查路径是否存在
    @param filepath string 路径
    @return boolean 是否存在
]]
function _M.exists(filepath)
    if use_lfs then
        return lfs.attributes(filepath) ~= nil
    end
    -- Fallback: 尝试打开文件
    local ok = io.open(filepath, "r")
    if ok then
        ok:close()
        return true
    end
    return false
end

--[[
    创建目录
    @param dirpath string 目录路径
    @param recursive boolean 是否递归创建
    @return boolean 成功
    @return string|nil 错误信息
]]
function _M.mkdir(dirpath, recursive)
    if use_lfs then
        if recursive then
            -- 使用 LuaFileSystem 递归创建
            local sep = path_sep
            local path = dirpath

            -- 处理绝对路径
            if path:sub(1,1) == sep then
                path = sep .. path
            end

            -- 确保路径分隔符一致
            path = path:gsub("/", sep):gsub("\\", sep)

            -- 逐步创建
            local parts = {}
            for part in path:gmatch("[^" .. sep .. "]+") do
                table.insert(parts, part)
            end

            local current = ""
            if path:sub(1,1) == sep then
                current = sep
            end

            for _, part in ipairs(parts) do
                current = current .. part
                local attr = lfs.attributes(current)
                if not attr then
                    local ok, err = lfs.mkdir(current)
                    if not ok then
                        return false, err
                    end
                elseif attr.mode ~= "directory" then
                    return false, "Not a directory: " .. current
                end
                current = current .. sep
            end
            return true
        else
            return lfs.mkdir(dirpath)
        end
    end

    -- 使用 os.execute 回退
    local cmd
    if path_sep == "\\" then
        cmd = "mkdir \"" .. dirpath .. "\""
    else
        cmd = "mkdir -p \"" .. dirpath .. "\""
    end
    return os.execute(cmd) == 0
end

--[[
    删除目录
    @param dirpath string 目录路径
    @param recursive boolean 是否递归删除
    @return boolean 成功
    @return string|nil 错误信息
]]
function _M.rmdir(dirpath, recursive)
    if recursive and use_lfs then
        return _M.rmtree(dirpath)
    end

    if use_lfs then
        return lfs.rmdir(dirpath)
    end

    local cmd
    if path_sep == "\\" then
        cmd = "rmdir \"" .. dirpath .. "\""
    else
        cmd = "rmdir \"" .. dirpath .. "\""
    end
    return os.execute(cmd) == 0
end

--[[
    递归删除目录
    @param dirpath string 目录路径
    @return boolean 成功
    @return string|nil 错误信息
]]
function _M.rmtree(dirpath)
    if not use_lfs then
        return os.execute("rm -rf \"" .. dirpath .. "\"") == 0
    end

    local function remove_dir(dir)
        local function scandir(d)
            local entries = {}
            for entry in lfs.dir(d) do
                if entry ~= "." and entry ~= ".." then
                    table.insert(entries, entry)
                end
            end
            return entries
        end

        local entries = scandir(dir)
        for _, entry in ipairs(entries) do
            local full_path = dir .. path_sep .. entry
            local attr = lfs.attributes(full_path)
            if attr.mode == "directory" then
                local ok, err = remove_dir(full_path)
                if not ok then return false, err end
            else
                local ok, err = os.remove(full_path)
                if not ok then return false, err end
            end
        end
        return lfs.rmdir(dir)
    end

    return remove_dir(dirpath)
end

--[[
    列举目录内容
    @param dirpath string 目录路径
    @param pattern string|nil 文件名模式
    @return table 条目列表
]]
function _M.listdir(dirpath, pattern)
    dirpath = dirpath or "."

    if use_lfs then
        local entries = {}
        for entry in lfs.dir(dirpath) do
            if entry ~= "." and entry ~= ".." then
                if not pattern or entry:match(pattern) then
                    table.insert(entries, entry)
                end
            end
        end
        return entries
    end

    -- io.popen 回退
    local cmd
    if path_sep == "\\" then
        cmd = 'dir /b "' .. dirpath .. '"'
    else
        cmd = 'ls -1 "' .. dirpath .. '"'
    end

    local handle = io.popen(cmd)
    if not handle then
        return {}
    end

    local entries = {}
    for entry in handle:lines() do
        if not pattern or entry:match(pattern) then
            table.insert(entries, entry)
        end
    end
    handle:close()
    return entries
end

--[[
    遍历目录
    @param dirpath string 目录路径
    @param callback function(entry, attr) 回调函数
    @param recursive boolean 是否递归
]]
function _M.walk(dirpath, callback, recursive)
    dirpath = dirpath or "."

    if use_lfs then
        local function walk_recursive(dir)
            for entry in lfs.dir(dir) do
                if entry ~= "." and entry ~= ".." then
                    local full_path = dir .. path_sep .. entry
                    local attr = lfs.attributes(full_path)
                    callback(entry, attr, full_path)

                    if recursive and attr.mode == "directory" then
                        walk_recursive(full_path)
                    end
                end
            end
        end
        walk_recursive(dirpath)
    else
        local entries = _M.listdir(dirpath)
        for _, entry in ipairs(entries) do
            local full_path = dirpath .. path_sep .. entry
            callback(entry, {mode = "unknown"}, full_path)
        end
    end
end

--[[
    获取当前工作目录
    @return string 目录路径
]]
function _M.currentdir()
    if use_lfs then
        return lfs.currentdir()
    end
    return cwd or "."
end

--[[
    改变当前目录
    @param dirpath string 目录路径
    @return boolean 成功
]]
function _M.chdir(dirpath)
    if use_lfs then
        local ok, err = lfs.chdir(dirpath)
        if ok then
            cwd = dirpath
        end
        return ok, err
    end
    cwd = dirpath
    return true
end

--[[
    获取临时目录
    @return string 临时目录路径
]]
function _M.tempdir()
    -- 尝试多个环境变量
    local tmp = os.getenv("TMPDIR") or os.getenv("TMP") or
                os.getenv("TEMP") or os.getenv("TEMPDIR")

    if tmp and _M.isdir(tmp) then
        return tmp
    end

    -- LuaFileSystem 没有 tmpdir，使用环境变量回退
    -- if use_lfs then
    --     return lfs.tmpdir()
    -- end

    -- 回退
    if path_sep == "\\" then
        return "C:\\Windows\\Temp"
    else
        return "/tmp"
    end
end

--[[
    获取驱动器列表 (Windows)
    @return table 驱动器列表
]]
function _M.drives()
    if path_sep ~= "\\" then
        return {"/"}
    end

    local drives = {}
    for i = 65, 90 do  -- A-Z
        local letter = string.char(i)
        local drive = letter .. ":\\"
        if _M.isdir(drive) then
            table.insert(drives, drive)
        end
    end

    if #drives == 0 then
        table.insert(drives, "C:\\")
    end

    return drives
end

--[[
    获取路径分隔符
    @return string "/" 或 "\\"
]]
function _M.path_sep()
    return path_sep
end

--[[
    规范化路径
    @param filepath string 路径
    @return string 规范化后的路径
]]
function _M.normalize(filepath)
    -- 替换所有分隔符为当前平台分隔符
    local normalized = filepath:gsub("\\", "/"):gsub("/", path_sep)

    -- 移除多余的 .
    normalized = normalized:gsub("/%.", "/")

    -- 解析 ..
    local parts = {}
    for part in normalized:gmatch("[^" .. path_sep .. "]+") do
        if part == ".." then
            if #parts > 0 and parts[#parts] ~= ".." then
                table.remove(parts)
            else
                table.insert(parts, part)
            end
        elseif part ~= "." then
            table.insert(parts, part)
        end
    end

    local result = table.concat(parts, path_sep)

    -- 保留绝对路径前缀
    if normalized:sub(1,1) == path_sep or normalized:match("^[A-Za-z]:") then
        if normalized:sub(1,1) == path_sep then
            result = path_sep .. result
        else
            result = normalized:sub(1,2) .. path_sep .. result
        end
    end

    return result
end

--[[
    检查是否使用 LuaFileSystem
    @return boolean
]]
function _M.has_lfs()
    return use_lfs
end

--[[
    获取 LuaFileSystem 模块
    @return userdata|nil
]]
function _M.lfs()
    return lfs
end

--------------------------------------------------------------------------------
-- 快捷方法
--------------------------------------------------------------------------------

--[[
    读取文件（别名）
    @see read
]]
_M.cat = _M.read

--[[
    写入文件（别名）
    @see write
]]
_M.save = _M.write

--[[
    列举目录（别名）
    @see listdir
]]
_M.ls = _M.listdir

--[[
    检查是否为目录（别名）
    @see isdir
]]
_M.is_dir = _M.isdir

--[[
    创建目录（别名）
    @see mkdir
]]
_M.mkdir_p = function(dirpath)
    return _M.mkdir(dirpath, true)
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
