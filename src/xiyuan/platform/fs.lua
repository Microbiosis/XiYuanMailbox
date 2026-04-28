--[[
    xiyuan.platform.fs
    文件系统抽象层
    基于 LuaFileSystem (lfs) 实现跨平台文件操作
]]
local _M = {}
local lfs = require("xiyuan.platform.runtime").require_lfs()
local path_utils = require("xiyuan.platform.utils.path")
--------------------------------------------------
-- 文件操作
--------------------------------------------------
--- 读取文件内容
-- @param file_path string 文件路径
-- @return string|nil 内容, string|nil 错误
function _M.read(file_path)
    if not file_path then
        return nil, "文件路径不能为空"
    end

    local file, err = io.open(file_path, "rb")
    if not file then
        return nil, err
    end

    local content = file:read("*a")
    file:close()

    return content, nil
end
--- 写入文件内容
-- @param file_path string 文件路径
-- @param content string 内容
-- @param mode string 写入模式 "w"覆盖|"a"追加 默认覆盖
-- @return boolean 成功, string|nil 错误
function _M.write(file_path, content, mode)
    if not file_path then
        return false, "文件路径不能为空"
    end

    if content == nil then
        return false, "内容不能为空"
    end

    -- 确保目录存在
    local dir = path_utils.dirname(file_path)
    if dir and dir ~= "." then
        _M.mkdir(dir)
    end

    local file, err = io.open(file_path, mode or "wb")
    if not file then
        return false, err
    end

    local ok, write_err = file:write(content)
    file:close()

    if not ok then
        return false, write_err
    end

    return true, nil
end
--- 追加写入文件
function _M.append(file_path, content)
    return _M.write(file_path, content, "a")
end
--- 读取文件行
-- @return iterator function
function _M.lines(file_path)
    if not file_path then
        return function() end
    end

    local file = io.open(file_path, "r")
    if not file then
        return function() end
    end

    return function()
        local line = file:read()
        if not line then
            file:close()
            return nil
        end
        return line
    end
end
--------------------------------------------------
-- 文件属性
--------------------------------------------------
--- 检查文件/目录是否存在
function _M.exists(file_path)
    if not file_path then return false end

    local attr = lfs.attributes(file_path)
    return attr ~= nil
end
--- 检查是否为目录
function _M.isdir(file_path)
    if not file_path then return false end

    local attr = lfs.attributes(file_path)
    return attr and attr.mode == "directory"
end
--- 检查是否为文件
function _M.isfile(file_path)
    if not file_path then return false end

    local attr = lfs.attributes(file_path)
    return attr and attr.mode == "file"
end
--- 获取文件大小
function _M.size(file_path)
    if not file_path then return 0 end

    local attr = lfs.attributes(file_path)
    if attr and attr.mode == "file" then
        return attr.size
    end
    return 0
end
--- 获取文件修改时间
function _M.mtime(file_path)
    if not file_path then return nil end

    local attr = lfs.attributes(file_path)
    if attr then
        return attr.modification
    end
    return nil
end
--------------------------------------------------
-- 目录操作
--------------------------------------------------
--- 创建目录（递归）
function _M.mkdir(dir_path)
    if not dir_path then
        return false, "目录路径不能为空"
    end

    -- 标准化路径
    dir_path = path_utils.normalize(dir_path)

    -- 检查是否已存在
    if _M.isdir(dir_path) then
        return true, nil
    end

    -- 递归创建父目录
    local parent = path_utils.dirname(dir_path)
    if parent and parent ~= "." and not _M.isdir(parent) then
        local ok, err = _M.mkdir(parent)
        if not ok then
            return false, err
        end
    end

    -- 创建目录
    local ok, err = lfs.mkdir(dir_path)
    if not ok then
        return false, err
    end

    return true, nil
end
--- 删除空目录
function _M.rmdir(dir_path)
    if not dir_path then
        return false, "目录路径不能为空"
    end

    return lfs.rmdir(dir_path)
end
--- 删除文件
function _M.remove(file_path)
    if not file_path then
        return false, "文件路径不能为空"
    end

    local ok, err = os.remove(file_path)
    return ok ~= nil, err
end
--- 遍历目录
-- @return iterator 返回 (name, attr) 元组
function _M.listdir(dir_path)
    if not dir_path then
        return function() end
    end

    if not _M.isdir(dir_path) then
        return function() end
    end

    -- 确保末尾有分隔符
    local sep = require("xiyuan.platform.runtime").path_sep()
    if not dir_path:match("[\\/]$") then
        dir_path = dir_path .. sep
    end

    -- 使用通用迭代器协议
    local iter, state, init = lfs.dir(dir_path)

    return function()
        local name
        repeat
            name = iter(state, init)
            init = nil  -- 后续调用不再传初始值
        until not name or (name ~= "." and name ~= "..")

        if not name then return nil end

        local full_path = dir_path .. name
        local attr = lfs.attributes(full_path)

        return name, attr
    end
end
--- 递归遍历目录
function _M.walkdir(dir_path, callback, max_depth)
    if not dir_path or not callback then return end

    max_depth = max_depth or math.huge

    local sep = require("xiyuan.platform.runtime").path_sep()
    if not dir_path:match("[\\/]$") then
        dir_path = dir_path .. sep
    end

    local function walk(current_path, depth)
        if depth > max_depth then return end

        for name, attr in _M.listdir(current_path) do
            local full_path = current_path .. name

            if attr.mode == "directory" then
                callback(full_path, name, attr, "dir", depth)
                walk(full_path .. sep, depth + 1)
            else
                callback(full_path, name, attr, "file", depth)
            end
        end
    end

    walk(dir_path, 1)
end
--------------------------------------------------
-- 文件锁
--------------------------------------------------
--- 创建文件锁
-- @param file_path string 锁文件路径
-- @param timeout number 超时时间(秒)
-- @return table|nil 锁对象, string|nil 错误
function _M.lock(file_path, timeout)
    if not file_path then
        return nil, "锁文件路径不能为空"
    end

    timeout = timeout or 30

    -- 确保目录存在
    local dir = path_utils.dirname(file_path)
    if dir and dir ~= "." then
        _M.mkdir(dir)
    end

    local lock = {
        file_path = file_path,
        file = nil,
        acquired = false
    }

    local start_time = os.time()

    -- 尝试使用 lfs.lock (如果可用)
    if lfs.lock then
        while os.time() - start_time < timeout do
            local f = io.open(file_path, "r+")
            if f then
                local ok = lfs.lock(f, "w")
                if ok then
                    lock.file = f
                    lock.acquired = true
                    return lock, nil
                else
                    f:close()
                end
            else
                -- 锁文件不存在，创建它
                f = io.open(file_path, "w")
                if f then
                    local pid = 0
                    if os.getenv then
                        pid = tonumber(os.getenv("LUA_PID") or "0") or 0
                    end
                    f:write(tostring(pid))
                    f:flush()
                    local ok = lfs.lock(f, "w")
                    if ok then
                        lock.file = f
                        lock.acquired = true
                        return lock, nil
                    else
                        f:close()
                        os.remove(file_path)
                    end
                end
            end

            -- 检查锁文件是否过期
            local lock_attr = lfs.attributes(file_path)
            if lock_attr then
                local lock_age = os.time() - lock_attr.modification
                if lock_age > timeout then
                    os.remove(file_path)
                end
            end

            -- 等待后重试
            local start_sleep = os.time()
            while os.time() - start_sleep < 0.1 do end
        end
    else
        -- Fallback: 使用原子性创建方式 (基于 os.rename)
        local tmp_path = file_path .. ".tmp." .. tostring({}):sub(8)

        while os.time() - start_time < timeout do
            -- 检查锁文件是否已存在
            if not _M.exists(file_path) then
                -- 创建临时文件
                local pid = 0
                if os.getenv then
                    pid = tonumber(os.getenv("LUA_PID") or "0") or 0
                end

                local f = io.open(tmp_path, "w")
                if f then
                    f:write(tostring(pid))
                    f:close()

                    -- 原子性重命名 (只在目标不存在时成功)
                    local ok = os.rename(tmp_path, file_path)
                    if ok then
                        lock.acquired = true
                        return lock, nil
                    else
                        os.remove(tmp_path)
                    end
                end
            end

            -- 检查锁文件是否过期
            local lock_attr = lfs.attributes(file_path)
            if lock_attr then
                local lock_age = os.time() - lock_attr.modification
                if lock_age > timeout then
                    os.remove(file_path)
                end
            end

            -- 等待后重试
            local start_sleep = os.time()
            while os.time() - start_sleep < 0.1 do end
        end
    end

    return nil, "获取锁超时"
end
--- 释放文件锁
function _M.unlock(lock)
    if not lock or not lock.file then return end

    lock.file:close()
    os.remove(lock.file_path)
    lock.acquired = false
end
--------------------------------------------------
-- 路径便捷函数
--------------------------------------------------
--- 复制文件
function _M.copy(src, dst)
    local content, err = _M.read(src)
    if not content then
        return false, err
    end

    return _M.write(dst, content)
end
--- 移动/重命名文件
function _M.move(src, dst)
    local ok, err = os.rename(src, dst)
    if not ok then
        -- 跨设备移动，尝试复制+删除
        ok, err = _M.copy(src, dst)
        if ok then
            ok, err = _M.remove(src)
        end
    end
    return ok, err
end
--- 获取用户数据目录
function _M.app_dir(app_name)
    local home = os.getenv("HOME") or os.getenv("APPDATA") or os.getenv("USERPROFILE") or "."

    if require("xiyuan.platform.runtime").is_windows() then
        return path_utils.join(home, app_name)
    else
        return path_utils.join(home, "." .. app_name)
    end
end
--- 确保目录存在
function _M.ensure_dir(dir_path)
    if not _M.isdir(dir_path) then
        return _M.mkdir(dir_path)
    end
    return true
end
--- 获取当前工作目录
function _M.currentdir()
    return lfs.currentdir()
end
--- 获取当前工作目录 (别名)
function _M.cwd()
    return lfs.currentdir()
end
--- 获取临时目录
function _M.tempdir()
    -- 尝试 lfs
    if lfs.tmpdir then
        return lfs.tmpdir()
    end
    -- 回退: 环境变量
    return os.getenv("TMPDIR") or os.getenv("TMP") or os.getenv("TEMP") or "/tmp"
end
--- 获取驱动器列表 (Windows)
function _M.drives()
    if runtime.is_windows() then
        local drives = {}
        for i = 65, 90 do  -- A-Z
            local drive = string.char(i) .. ":"
            if lfs.attributes(drive) then
                table.insert(drives, drive)
            end
        end
        return drives
    end
    return {"/"}
end
return _M
