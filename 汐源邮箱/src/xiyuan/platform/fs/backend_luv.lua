--[[
    libuv (luv) Backend
    libuv 后端实现
    @module xiyuan.platform.fs.backend_luv
    @version 1.0.0
    特点:
    - 异步非阻塞操作
    - 文件变化监控
    - 高并发支持
    - 线程池优化
]]
local _M = {}
--============================================================================
-- 依赖检查
--============================================================================
local luv_ok, luv = pcall(require, "luv")
if not luv_ok then
    error("luv 后端需要 libuv (luv) 依赖")
end
--============================================================================
-- 常量定义
--============================================================================
local SEP = package.config:sub(1, 1)
--============================================================================
-- 工具函数
--============================================================================
--- 规范化路径分隔符
---@param path string
---@return string
local function normalize_sep(path)
    if SEP == "\\" then
        return path:gsub("/", "\\")
    else
        return path:gsub("\\", "/")
    end
end
--- 确保父目录存在
---@param path string
---@param callback function(err)
local function ensure_parent_dir_async(path, callback)
    local dir = path:gsub("\\", "/"):gsub("/[^/]+$", "")
    if dir == "" or dir == "." then
        return callback(nil)
    end
    -- 递归创建目录
    local function create_dirs_recursive(dir_path, cb)
        local ok, attr = pcall(luv.fs_stat, dir_path)
        if ok and attr and attr.type == "directory" then
            return cb(nil)
        end
        -- 获取父目录
        local parent = dir_path:gsub("\\", "/"):gsub("/[^/]+$", "")
        if parent == "" or parent == dir_path then
            return cb(nil)
        end
        create_dirs_recursive(parent, function(parent_err)
            if parent_err then return cb(parent_err) end
            luv.fs_mkdir(dir_path, 493, function(mkdir_err)  -- 493 = 0755
                cb(mkdir_err)
            end)
        end)
    end
    create_dirs_recursive(dir, callback)
end
--- 确保父目录存在 (同步)
---@param path string
---@return boolean, string|nil
local function ensure_parent_dir_sync(path)
    local dir = path:gsub("\\", "/"):gsub("/[^/]+$", "")
    if dir == "" or dir == "." then
        return true
    end
    local ok, err = pcall(luv.fs_mkdir, dir, 493)
    if ok then
        return true
    end
    -- 忽略已存在错误
    if err and err:find("exists") then
        return true
    end
    return false, err
end
--============================================================================
-- 文件操作 (异步)
--============================================================================
--- 异步读取文件
---@param path string 文件路径
---@param callback function(content, error)
---@param opts table|nil 选项: {binary: boolean}
function _M.async_read(path, callback, opts)
    opts = opts or {}
    local flags = opts.binary and "r" or "r"
    luv.fs_open(path, flags, 420, function(open_err, fd)  -- 420 = 0644
        if open_err then
            return callback(nil, "打开文件失败: " .. open_err)
        end
        luv.fs_read(fd, 1024 * 1024, 0, function(read_err, data)
            luv.fs_close(fd, function()
                if read_err then
                    return callback(nil, "读取文件失败: " .. read_err)
                end
                callback(data, nil)
            end)
        end)
    end)
end
--- 异步写入文件
---@param path string 文件路径
---@param content string 内容
---@param callback function(success, error)
---@param opts table|nil 选项: {binary: boolean, append: boolean}
function _M.async_write(path, content, callback, opts)
    opts = opts or {}
    ensure_parent_dir_async(path, function(dir_err)
        if dir_err then
            return callback(false, "无法创建目录: " .. dir_err)
        end
        local flags = opts.append and "a" or "w"
        if opts.binary then
            flags = flags .. "b"
        end
        luv.fs_open(path, flags, 420, function(open_err, fd)
            if open_err then
                return callback(false, "打开文件失败: " .. open_err)
            end
            luv.fs_write(fd, content, 0, function(write_err)
                luv.fs_close(fd, function()
                    if write_err then
                        return callback(false, "写入文件失败: " .. write_err)
                    end
                    callback(true, nil)
                end)
            end)
        end)
    end)
end
--- 异步复制文件
---@param src string 源路径
---@param dst string 目标路径
---@param callback function(success, error)
---@param opts table|nil 选项
function _M.async_copy(src, dst, callback, opts)
    opts = opts or {}
    -- 先读取源文件
    _M.async_read(src, function(content, err)
        if err then
            return callback(false, "读取源文件失败: " .. err)
        end
        -- 写入目标文件
        _M.async_write(dst, content, function(ok, write_err)
            if not ok then
                return callback(false, "写入目标文件失败: " .. write_err)
            end
            callback(true, nil)
        end, opts)
    end, opts)
end
--- 异步删除文件/目录
---@param path string 路径
---@param callback function(success, error)
function _M.async_remove(path, callback)
    luv.fs_unlink(path, function(err)
        if err then
            -- 可能是目录，尝试删除目录
            luv.fs_rmdir(path, function(rmdir_err)
                if rmdir_err then
                    return callback(false, "删除失败: " .. (rmdir_err or err))
                end
                callback(true, nil)
            end)
        else
            callback(true, nil)
        end
    end)
end
--- 异步创建目录
---@param path string 目录路径
---@param callback function(success, error)
---@param opts table|nil 选项: {recursive: boolean}
function _M.async_mkdir(path, callback, opts)
    opts = opts or {}
    if opts.recursive == false then
        luv.fs_mkdir(path, 493, function(err)  -- 493 = 0755
            if err and not err:find("exists") then
                return callback(false, "创建目录失败: " .. err)
            end
            callback(true, nil)
        end)
    else
        -- 递归创建
        local function create_dirs_recursive(dir_path, cb)
            luv.fs_stat(dir_path, function(err, stat)
                if not err and stat and stat.type == "directory" then
                    return cb(nil)
                end
                local parent = dir_path:gsub("\\", "/"):gsub("/[^/]+$", "")
                if parent == "" or parent == dir_path then
                    return cb(nil)
                end
                create_dirs_recursive(parent, function(parent_err)
                    if parent_err then return cb(parent_err) end
                    luv.fs_mkdir(dir_path, 493, function(mkdir_err)
                        -- 忽略已存在错误
                        if mkdir_err and not mkdir_err:find("exists") then
                            return cb(mkdir_err)
                        end
                        cb(nil)
                    end)
                end)
            end)
        end
        create_dirs_recursive(path, function(mkdir_err)
            if mkdir_err then
                return callback(false, "创建目录失败: " .. mkdir_err)
            end
            callback(true, nil)
        end)
    end
end
--============================================================================
-- 文件操作 (同步)
--============================================================================
--- 同步读取文件
---@param path string
---@param opts table|nil
---@return string|nil, error|nil
function _M.read(path)
    local ok, fd = pcall(luv.fs_open, path, "r", 420)
    if not ok then
        return nil, "打开文件失败: " .. fd
    end
    local _, data = pcall(luv.fs_read, fd, 1024 * 1024, 0)
    pcall(luv.fs_close, fd)
    if not _ then
        return nil, "读取文件失败: " .. data
    end
    return data
end
--- 同步写入文件
---@param path string
---@param content string
---@param opts table|nil
---@return boolean, error|nil
function _M.write(path, content, opts)
    opts = opts or {}
    local ok, err = ensure_parent_dir_sync(path)
    if not ok then
        return false, err
    end
    local flags = opts.append and "a" or "w"
    if opts.binary then
        flags = flags .. "b"
    end
    local _, fd = pcall(luv.fs_open, path, flags, 420)
    if not ok then
        return false, "打开文件失败: " .. fd
    end
    local _, write_err = pcall(luv.fs_write, fd, content, 0)
    pcall(luv.fs_close, fd)
    if not _ then
        return false, "写入文件失败: " .. write_err
    end
    return true
end
--============================================================================
-- 目录操作
--============================================================================
--- 异步列出目录
---@param path string 目录路径
---@param callback function(entries, error)
---@param opts table|nil 选项
function _M.async_listdir(path, callback, opts)
    opts = opts or {}
    luv.fs_opendir(path, function(err, dir)
        if err then
            return callback(nil, "打开目录失败: " .. err)
        end
        local entries = {}
        local function read_next()
            luv.fs_readdir(dir, function(read_err, entry)
                if read_err or not entry then
                    luv.fs_closedir(dir, function()
                        callback(entries, nil)
                    end)
                    return
                end
                local name = entry.name
                if name ~= "." and name ~= ".." then
                    if opts.only_files then
                        if entry.type == "file" then
                            table.insert(entries, name)
                        end
                    elseif opts.only_dirs then
                        if entry.type == "directory" then
                            table.insert(entries, name)
                        end
                    else
                        table.insert(entries, name)
                    end
                end
                read_next()
            end)
        end
        read_next()
    end)
end
--- 同步列出目录
---@param path string
---@param opts table|nil
---@return table|nil, error|nil
function _M.listdir(path, opts)
    opts = opts or {}
    local ok, dir = pcall(luv.fs_opendir, path)
    if not ok then
        return nil, "打开目录失败: " .. dir
    end
    local entries = {}
    while true do
        local _, entry = pcall(luv.fs_readdir, dir)
        if not _ or not entry then
            break
        end
        local name = entry.name
        if name ~= "." and name ~= ".." then
            if opts.only_files then
                if entry.type == "file" then
                    table.insert(entries, name)
                end
            elseif opts.only_dirs then
                if entry.type == "directory" then
                    table.insert(entries, name)
                end
            else
                table.insert(entries, name)
            end
        end
    end
    pcall(luv.fs_closedir, dir)
    return entries
end
--- 同步创建目录
---@param path string
---@param opts table|nil
---@return boolean, error|nil
function _M.mkdir(path, opts)
    opts = opts or {}
    if opts.recursive == false then
        local ok, err = pcall(luv.fs_mkdir, path, 493)
        if not ok then
            return false, "创建目录失败: " .. err
        end
        return true
    end
    -- 递归创建
    local parts = {}
    for part in path:gmatch("[^/\\]+") do
        table.insert(parts, part)
    end
    local current = ""
    local is_absolute = path:sub(1, 1) == "/" or path:match("^%a:")
    for i, part in ipairs(parts) do
        if is_absolute and i == 1 then
            current = part
        else
            current = current .. SEP .. part
        end
        local ok, attr = pcall(luv.fs_stat, current)
        if not (ok and attr and attr.type == "directory") then
            local _, err = pcall(luv.fs_mkdir, current, 493)
            if not _ and not err:find("exists") then
                return false, "创建目录失败: " .. err
            end
        end
    end
    return true
end
--- 同步删除目录
---@param path string
---@return boolean, error|nil
function _M.rmdir(path)
    local ok, err = pcall(luv.fs_rmdir, path)
    if not ok then
        return false, "删除目录失败: " .. err
    end
    return true
end
--============================================================================
-- 属性查询
--============================================================================
--- 检查路径是否存在
---@param path string
---@return boolean
function _M.exists(path)
    if not path then return false end
    local ok, _ = pcall(luv.fs_stat, path)
    return ok
end
--- 检查是否为目录
---@param path string
---@return boolean
function _M.isdir(path)
    if not path then return false end
    local ok, attr = pcall(luv.fs_stat, path)
    return ok and attr and attr.type == "directory"
end
--- 检查是否为文件
---@param path string
---@return boolean
function _M.isfile(path)
    if not path then return false end
    local ok, attr = pcall(luv.fs_stat, path)
    return ok and attr and attr.type == "file"
end
--- 获取文件/目录属性
---@param path string
---@return table|nil, error|nil
function _M.stat(path)
    if not path then return nil, "路径为空" end
    local ok, attr = pcall(luv.fs_stat, path)
    if not ok or not attr then
        return nil, "无法获取属性: " .. path
    end
    return {
        mode = attr.type,
        size = attr.size,
        mtime = attr.mtime.sec,
        ctime = attr.ctime.sec,
        atime = attr.atime.sec,
    }
end
--- 获取文件大小
---@param path string
---@return number|nil
function _M.size(path)
    local attr = _M.stat(path)
    if attr then
        return attr.size
    end
    return nil
end
--- 获取文件修改时间
---@param path string
---@return number|nil
function _M.mtime(path)
    local attr = _M.stat(path)
    if attr then
        return attr.mtime
    end
    return nil
end
--- 获取文件创建时间
---@param path string
---@return number|nil
function _M.ctime(path)
    local attr = _M.stat(path)
    if attr then
        return attr.ctime
    end
    return nil
end
--============================================================================
-- 路径操作
--============================================================================
--- 拼接路径
---@param ... string
---@return string
function _M.join(...)
    local args = {...}
    if #args == 0 then return "" end
    local result = normalize_sep(tostring(args[1]))
    for i = 2, #args do
        local part = normalize_sep(tostring(args[i]))
        if part ~= "" then
            result = result:gsub("[" .. SEP .. "/]+$", "")
            part = part:gsub("^[" .. SEP .. "/]+", "")
            result = result .. SEP .. part
        end
    end
    return result
end
--- 规范化路径
---@param path string
---@return string
function _M.normalize(path)
    if not path then return "" end
    path = normalize_sep(path)
    local parts = {}
    for part in path:gmatch("[^" .. SEP .. "/]+") do
        if part == ".." then
            local prev = table.remove(parts)
            if prev == ".." or not prev then
                table.insert(parts, "..")
            end
        elseif part ~= "." then
            table.insert(parts, part)
        end
    end
    local result
    if path:sub(1, 1) == SEP then
        result = SEP .. table.concat(parts, SEP)
    elseif path:match("^%a:") then
        result = path:sub(1, 2) .. table.concat(parts, SEP)
    else
        result = table.concat(parts, SEP)
    end
    return result == "" and "." or result
end
--- 获取目录名
---@param path string
---@return string
function _M.dirname(path)
    if not path then return "." end
    path = normalize_sep(path)
    return path:gsub("\\", "/"):gsub("/[^/]+$", "") or "."
end
--- 获取文件名
---@param path string
---@return string
function _M.basename(path)
    if not path then return "" end
    path = normalize_sep(path)
    return path:match("[^" .. SEP .. "/]+$") or path
end
--- 获取文件扩展名
---@param path string
---@return string
function _M.extname(path)
    local name = _M.basename(path)
    return name:match("%.%w+$") or ""
end
--- 获取文件名(不含扩展名)
---@param path string
---@return string
function _M.stem(path)
    local name = _M.basename(path)
    return name:gsub("%.[^.]+$", "")
end
--- 获取路径分隔符
---@return string
function _M.sep()
    return SEP
end
--- 检查是否为绝对路径
---@param path string
---@return boolean
function _M.is_absolute(path)
    if not path then return false end
    return path:sub(1, 1) == "/" or path:match("^%a:")
end
--============================================================================
-- 文件监控 (luv 专属功能)
--============================================================================
--- 监控文件/目录变化
---@param path string 要监控的路径
---@param opts table 选项: {
---     onchange: function(event, filename) 变化回调
---     interval: number 轮询间隔(毫秒)
---     recursive: boolean 是否递归监控子目录
---}
---@return table|nil watcher 监控器, error|nil 错误
function _M.watch(path, opts)
    opts = opts or {}
    local onchange = opts.onchange
    local interval = opts.interval or 1000
    local recursive = opts.recursive ~= false
    -- 使用 fs_poll 进行文件监控
    local poll = luv.new_fs_poll()
    local function start_poll()
        poll:start(path, interval, function(err, prev, curr)
            if err then
                if onchange then
                    onchange("error", err)
                end
                return
            end
            -- 比较修改时间
            if prev and curr then
                if curr.modification then
                    onchange("modify", path)
                end
            end
        end)
    end
    -- 如果是目录，使用 fs_event
    if _M.isdir(path) then
        local fs_event = luv.new_fs_event()
        local function start_event()
            fs_event:start(path, {recursive = recursive}, function(err, filename, events)
                if err then
                    if onchange then
                        onchange("error", err)
                    end
                    return
                end
                local event_type = "modify"
                if events.rename then
                    event_type = "create"
                elseif events.change then
                    event_type = "modify"
                end
                if onchange then
                    onchange(event_type, filename)
                end
            end)
        end
        return {
            path = path,
            type = "fs_event",
            _event = fs_event,
            start = function(self)
                start_event()
                self._running = true
            end,
            stop = function(self)
                if self._running then
                    fs_event:stop()
                    self._running = false
                end
            end,
            close = function(self)
                self:stop()
                if poll then
                    poll:stop()
                end
            end,
            _running = false,
        }
    else
        -- 文件监控
        return {
            path = path,
            type = "fs_poll",
            _poll = poll,
            start = function(self)
                start_poll()
                self._running = true
            end,
            stop = function(self)
                if self._running then
                    poll:stop()
                    self._running = false
                end
            end,
            close = function(self)
                self:stop()
            end,
            _running = false,
        }
    end
end
--============================================================================
-- 移动/复制/删除 (复用 lfs 逻辑)
--============================================================================
--- 移动文件/目录
---@param src string
---@param dst string
---@return boolean, error|nil
function _M.move(src, dst)
    local ok, err = pcall(luv.fs_rename, src, dst)
    if ok then
        return true
    end
    -- 跨文件系统需要复制后删除
    return false, "移动失败: " .. (err or "unknown")
end
--- 复制文件
---@param src string
---@param dst string
---@param opts table|nil
---@return boolean, error|nil
function _M.copy(src, dst, opts)
    local content, err = _M.read(src, opts)
    if not content then
        return false, err
    end
    return _M.write(dst, content, opts)
end
--- 删除文件
---@param path string
---@return boolean, error|nil
function _M.remove(path)
    local ok, err = pcall(luv.fs_unlink, path)
    if ok then
        return true
    end
    return false, "删除失败: " .. (err or "unknown")
end
--- 遍历目录树
---@param root string
---@param callback function(item, depth) -> boolean|nil
---@param opts table|nil
---@return boolean, error|nil
function _M.walk(root, callback, opts)
    opts = opts or {}
    local max_depth = opts.max_depth or 100
    local include_hidden = opts.include_hidden
    if not _M.isdir(root) then
        return false, "不是有效目录: " .. root
    end
    local function walk_recursive(dir, depth)
        if depth > max_depth then
            return
        end
        local entries, err = _M.listdir(dir)
        if not entries then
            if opts.on_error then
                opts.on_error(dir, err)
            end
            return
        end
        for _, entry in ipairs(entries) do
            if include_hidden or entry:sub(1, 1) ~= "." then
                local full_path = _M.join(dir, entry)
                local ok, attr = pcall(luv.fs_stat, full_path)
                if ok and attr then
                    local item = {
                        path = full_path,
                        name = entry,
                        is_dir = attr.type == "directory",
                        is_file = attr.type == "file",
                        level = depth,
                        size = attr.size,
                        mtime = attr.mtime and attr.mtime.sec,
                    }
                    local should_continue = callback(item, depth)
                    if should_continue == false then
                        return false
                    end
                    if item.is_dir then
                        local stopped = walk_recursive(full_path, depth + 1)
                        if stopped == false then
                            return false
                        end
                    end
                end
            end
        end
    end
    walk_recursive(root, 0)
    return true
end
--============================================================================
-- 模块信息
--============================================================================
function _M.version()
    return "1.0.0"
end
function _M.backend_name()
    return "luv"
end
return _M
