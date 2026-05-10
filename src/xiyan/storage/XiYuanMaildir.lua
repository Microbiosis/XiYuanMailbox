--[[
XiYuanMaildir - XiYuan Mailbox Maildir 格式处理

汐源邮箱 - 潮汐之源，连接无限

提供 Maildir/Maildir++ 格式的邮件存储支持。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanMaildir = {}
XiYuanMaildir.__index = XiYuanMaildir

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- Maildir 子目录
local SUBDIRS = {
    NEW = "new",      -- 新邮件
    CUR = "cur",      -- 当前邮件
    TMP = "tmp",      -- 临时文件
}

--- 邮件标志
local FLAGS = {
    P = "P",  -- Passed (已转发)
    R = "R",  -- Replied (已回复)
    S = "S",  -- Seen (已读)
    T = "T",  -- Trashed (已删除)
    D = "D",  -- Draft (草稿)
    F = "F",  -- Flagged (已标记)
}

--- 默认配置
local DEFAULTS = {
    path = nil,                    -- Maildir 路径
    create = true,                 -- 不存在时创建
    fsync = false,                 -- 写入后 fsync
    dotfolders = false,           -- 使用点开头表示文件夹
    maildir_ext = false,           -- Maildir++ 扩展
}

------------------------------------------------------------------------------
-- XiYuanMaildir 实现
------------------------------------------------------------------------------

--- 创建 Maildir 实例
-- @function new @en Create new instance
-- @tparam string path Maildir 路径 @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanMaildir Maildir 实例 @en Create new instance
-- @treturn string,nil 错误信息 @en Create new instance
--- 创建 Maildir 实例 @en Create Maildir instance
-- @tparam string path 路径 @en Path
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanMaildir Maildir 实例 @en Maildir instance
function XiYuanMaildir.new(path, options)
    local self = setmetatable({}, XiYuanMaildir)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        if options and options[k] ~= nil then
            self._options[k] = options[k]
        else
            self._options[k] = v
        end
    end

    self._path = path
    self._info_path = nil  -- Maildir++ info 路径

    -- 验证路径
    if not path or path == "" then
        return nil, "path is required"
    end

    -- 检查或创建
    local path_exists = self:_exists(path)
    if not path_exists and not self._options.create then
        return nil, "path does not exist: " .. path
    end
    -- create=true 时确保 Maildir 结构存在
    if self._options.create then
        local ok, err = self:_create()
        if not ok then
            return nil, err
        end
    end

    -- showMaildir 结构（create=true 时强制检查）
    if self._options.create then
        local ok, err = self:_validate()
        if not ok then
            return nil, err
        end
    end

    return self
end

------------------------------------------------------------------------------
-- 基础操作
------------------------------------------------------------------------------

--- 获取路径
-- @function path
-- @treturn string 路径
--- 获取路径 @en Get Maildir path
-- @treturn string 路径 @en Path
function XiYuanMaildir:path()
    return self._path
end

--- 检查邮件是否存在 @en Check if exists
-- @function exists @en Check if exists
-- @tparam string key 邮件唯一键 (文件名) @en Check if exists
-- @treturn boolean 是否存在 @en Check if exists
--- 检查键是否存在 @en Check if key exists
-- @tparam string key 键 @en Key
-- @treturn boolean 是否存在 @en Exists
function XiYuanMaildir:exists(key)
    local new_path = self:_mail_path(key, SUBDIRS.NEW)
    local cur_path = self:_mail_path(key, SUBDIRS.CUR)

    return self:_exists(new_path) or self:_exists(cur_path)
end

--- 获取邮件内容 @en Get
-- @function get @en Get
-- @tparam string key 邮件唯一键 @en Get
-- @treturn string|nil 邮件内容 @en Get
-- @treturn string|nil 错误信息 @en Get
--- 获取邮件 @en Get mail message
-- @tparam string key 键 @en Key
-- @treturn string|nil 邮件内容 @en Mail content
function XiYuanMaildir:get(key)
    local new_path = self:_mail_path(key, SUBDIRS.NEW)
    local cur_path = self:_mail_path(key, SUBDIRS.CUR)

    local path = self:_exists(new_path) and new_path or
                 self:_exists(cur_path) and cur_path or
                 nil

    if not path then
        return nil, "mail not found: " .. key
    end

    local file, err = io.open(path, "rb")
    if not file then
        return nil, err or "failed to open mail"
    end

    local content = file:read("*a")
    file:close()

    return content
end

--- 获取邮件元信息 @en Log info
-- @function info @en Log info
-- @tparam string key 邮件唯一键 @en Log info
-- @treturn table|nil 元信息 @en Log info
--- 获取邮件信息 @en Get mail info
-- @tparam string key 键 @en Key
-- @treturn table|nil 邮件信息 @en Mail info
function XiYuanMaildir:info(key)
    local new_path = self:_mail_path(key, SUBDIRS.NEW)
    local cur_path = self:_mail_path(key, SUBDIRS.CUR)

    local path = self:_exists(new_path) and new_path or
                 self:_exists(cur_path) and cur_path or
                 nil

    if not path then
        return nil
    end

    local file = io.open(path, "rb")
    if not file then
        return nil
    end

    -- 获取文件大小
    file:seek("end")
    local size = file:seek()
    file:close()

    -- 解析文件名
    local info = self:_parse_filename(key)
    info.path = path
    info.size = size

    return info
end

--- 列出所有邮件
-- @function list
-- @tparam[opt] string subdir 子目录 ("new"|"cur"|"both") @en List
-- @tparam[opt] function filter 过滤函数
-- @treturn table 邮件列表
--- 列出邮件 @en List messages
-- @tparam[opt] string subdir 子目录 @en Subdirectory
-- @tparam[opt] table filter 过滤器 @en Filter
-- @treturn table 邮件列表 @en Message list
function XiYuanMaildir:list(subdir, filter)
    subdir = subdir or "both"
    filter = filter or function() return true end

    local result = {}

    if subdir == "new" or subdir == "both" then
        local path = self:_join(self._path, SUBDIRS.NEW)
        self:_list_dir(path, result, filter)
    end

    if subdir == "cur" or subdir == "both" then
        local path = self:_join(self._path, SUBDIRS.CUR)
        self:_list_dir(path, result, filter)
    end

    return result
end

--- 添加邮件 @en Add
-- @function add @en Add
-- @tparam string content 邮件内容 @en Add
-- @tparam[opt] table options 选项 {flags, subdir} @en Add
-- @treturn string,number 唯一键和唯一编号 @en Add
--- 添加邮件 @en Add message
-- @tparam string content 邮件内容 @en Message content
-- @tparam[opt] table options 选项 @en Options
-- @treturn string 键 @en Key
function XiYuanMaildir:add(content, options)
    options = options or {}

    local subdir = options.subdir or SUBDIRS.NEW
    local flags = options.flags or ""
    local dest_dir = self:_join(self._path, subdir)

    -- 生成唯一文件名
    local uniq = self:_generate_uniq()
    local uniq2 = self:_generate_uniq()
    local hostname = self:_get_hostname()
    local key = string.format("M%d_%d.%s%s",
        uniq, uniq2, hostname, flags ~= "" and ":" .. flags or "")

    local dest_path = self:_join(dest_dir, key)

    -- 写入临时文件
    local tmp_dir = self:_join(self._path, SUBDIRS.TMP)
    local tmp_path = self:_join(tmp_dir, key .. "." .. tostring(os.time()))

    local file, err = io.open(tmp_path, "wb")
    if not file then
        return nil, err or "failed to create temp file"
    end

    file:write(content)
    file:close()

    -- 可选 fsync
    if self._options.fsync then
        self:_fsync(tmp_path)
    end

    -- 移动到目标位置
    local ok, err = os.rename(tmp_path, dest_path)
    if not ok then
        os.remove(tmp_path)
        return nil, err or "failed to move mail to destination"
    end

    return key, uniq
end

--- 删除邮件 @en Delete
-- @function delete @en Delete
-- @tparam string key 邮件唯一键 @en Delete
-- @treturn boolean 是否成功 @en Delete
--- 删除邮件 @en Delete message
-- @tparam string key 键 @en Key
-- @treturn boolean 是否成功 @en Success
function XiYuanMaildir:delete(key)
    local new_path = self:_mail_path(key, SUBDIRS.NEW)
    local cur_path = self:_mail_path(key, SUBDIRS.CUR)

    local path = self:_exists(new_path) and new_path or
                 self:_exists(cur_path) and cur_path or
                 nil

    if not path then
        return false
    end

    return os.remove(path) ~= nil
end

--- 更新邮件标志
-- @function set_flags
-- @tparam string key 邮件唯一键
-- @tparam string flags 新标志
-- @treturn boolean 是否成功
--- 设置标志 @en Set flags
-- @tparam string key 键 @en Key
-- @tparam table flags 标志 @en Flags
-- @treturn boolean 是否成功 @en Success
function XiYuanMaildir:set_flags(key, flags)
    local new_path = self:_mail_path(key, SUBDIRS.NEW)
    local cur_path = self:_mail_path(key, SUBDIRS.CUR)

    local src_path = self:_exists(new_path) and new_path or
                     self:_exists(cur_path) and cur_path or
                     nil

    if not src_path then
        return false
    end

    -- 解析文件名
    local info = self:_parse_filename(key)
    if not info then
        return false
    end

    -- 构建新文件名
    local new_key = info.base .. ":" .. flags .. info.ext
    local dest_path = self:_join(self._path, SUBDIRS.CUR, new_key)

    -- 移动到 cur
    local ok, err = os.rename(src_path, dest_path)
    if not ok then
        return false
    end

    return true
end

--- 添加邮件标志
-- @function add_flags
-- @tparam string key 邮件唯一键
-- @tparam string add_flags 要添加的标志
-- @treturn boolean 是否成功
--- 添加标志 @en Add flags
-- @tparam string key 键 @en Key
-- @tparam table add_flags 要添加的标志 @en Flags to add
-- @treturn boolean 是否成功 @en Success
function XiYuanMaildir:add_flags(key, add_flags)
    local info = self:info(key)
    if not info then
        return false
    end

    -- 合并标志
    local current = info.flags or ""
    local new_flags = self:_merge_flags(current, add_flags)

    return self:set_flags(key, new_flags)
end

--- 删除邮件标志
-- @function remove_flags
-- @tparam string key 邮件唯一键
-- @tparam string remove_flags 要删除的标志
-- @treturn boolean 是否成功
--- 移除标志 @en Remove flags
-- @tparam string key 键 @en Key
-- @tparam table remove_flags 要移除的标志 @en Flags to remove
-- @treturn boolean 是否成功 @en Success
function XiYuanMaildir:remove_flags(key, remove_flags)
    local info = self:info(key)
    if not info then
        return false
    end

    -- 移除标志
    local new_flags = self:_remove_flags(info.flags or "", remove_flags)

    return self:set_flags(key, new_flags)
end

--- 将邮件从 new 移到 cur
-- @function deliver
-- @tparam string key 邮件唯一键
-- @treturn boolean 是否成功
--- 投递邮件 @en Deliver message
-- @tparam string key 键 @en Key
-- @treturn boolean 是否成功 @en Success
function XiYuanMaildir:deliver(key)
    local new_path = self:_mail_path(key, SUBDIRS.NEW)
    if not self:_exists(new_path) then
        return false
    end

    local cur_path = self:_mail_path(key, SUBDIRS.CUR)
    local ok, err = os.rename(new_path, cur_path)
    return ok ~= nil
end

--- 同步 new 目录到 cur
-- @function sync
-- @treturn number 处理的邮件数
--- 同步 @en Sync Maildir
function XiYuanMaildir:sync()
    local count = 0
    local new_path = self:_join(self._path, SUBDIRS.NEW)
    local cur_path = self:_join(self._path, SUBDIRS.CUR)

    for key in self:_iter_dir(new_path) do
        local src = self:_join(new_path, key)
        local dest = self:_join(cur_path, key)

        local ok, err = os.rename(src, dest)
        if ok then
            count = count + 1
        end
    end

    return count
end

------------------------------------------------------------------------------
-- 文件夹操作 (Maildir++)
------------------------------------------------------------------------------

--- 创建文件夹
-- @function create_folder
-- @tparam string name 文件夹名称
-- @treturn string|nil 文件夹路径
--- 创建文件夹 @en Create folder
-- @tparam string name 文件夹名 @en Folder name
-- @treturn boolean 是否成功 @en Success
function XiYuanMaildir:create_folder(name)
    if not self._options.maildir_ext then
        return nil, "maildir++ not enabled"
    end

    -- 转换文件夹名称
    local folder_path = self:_folder_to_path(name)

    -- 创建文件夹结构
    local folders = {
        self:_join(self._path, folder_path),
        self:_join(self._path, folder_path, SUBDIRS.NEW),
        self:_join(self._path, folder_path, SUBDIRS.CUR),
        self:_join(self._path, folder_path, SUBDIRS.TMP),
    }

    for _, folder in ipairs(folders) do
        if not self:_exists(folder) then
            self:_mkdir(folder)
        end
    end

    -- 创建 Maildir++ 控制文件
    local control_dir = self:_join(self._path, ".control")
    if not self:_exists(control_dir) then
        self:_mkdir(control_dir)
    end

    return self:_join(self._path, folder_path)
end

--- 删除文件夹
-- @function delete_folder
-- @tparam string name 文件夹名称
-- @treturn boolean 是否成功
--- 删除文件夹 @en Delete folder
-- @tparam string name 文件夹名 @en Folder name
-- @treturn boolean 是否成功 @en Success
function XiYuanMaildir:delete_folder(name)
    if not self._options.maildir_ext then
        return false
    end

    local folder_path = self:_folder_to_path(name)
    local full_path = self:_join(self._path, folder_path)

    -- 检查是否为空
    local empty = true
    for _ in self:_iter_dir(self:_join(full_path, SUBDIRS.NEW)) do
        empty = false
        break
    end
    if empty then
        for _ in self:_iter_dir(self:_join(full_path, SUBDIRS.CUR)) do
            empty = false
            break
        end
    end

    if not empty then
        return false, "folder not empty"
    end

    -- 删除文件夹
    return self:_rmrf(full_path)
end

--- 重命名文件夹
-- @function rename_folder
-- @tparam string old_name 旧名称
-- @tparam string new_name 新名称
-- @treturn boolean 是否成功
--- 重命名文件夹 @en Rename folder
-- @tparam string old_name 原名称 @en Old name
-- @tparam string new_name 新名称 @en New name
-- @treturn boolean 是否成功 @en Success
function XiYuanMaildir:rename_folder(old_name, new_name)
    if not self._options.maildir_ext then
        return false
    end

    local old_path = self:_join(self._path, self:_folder_to_path(old_name))
    local new_path = self:_join(self._path, self:_folder_to_path(new_name))

    return os.rename(old_path, new_path) ~= nil
end

--- 列出文件夹
-- @function list_folders
-- @tparam[opt] string parent 父文件夹
-- @treturn table 文件夹列表
--- 列出文件夹 @en List folders
-- @tparam[opt] string parent 父文件夹 @en Parent folder
-- @treturn table 文件夹列表 @en Folder list
function XiYuanMaildir:list_folders(parent)
    if not self._options.maildir_ext then
        return {}
    end

    parent = parent or ""
    local prefix = parent ~= "" and self:_folder_to_path(parent) .. "/" or ""

    local result = {}
    local search_path = self:_join(self._path, prefix)

    for item in self:_iter_dir(search_path) do
        local full_path = self:_join(search_path, item)
        if self:_is_dir(full_path) then
            -- 跳过标准子目录
            if item ~= SUBDIRS.NEW and item ~= SUBDIRS.CUR and item ~= SUBDIRS.TMP then
                local folder_name = self:_path_to_folder(item)
                if parent ~= "" then
                    folder_name = parent .. "." .. folder_name
                end
                table.insert(result, folder_name)
            end
        end
    end

    return result
end

--- 获取文件夹邮件数
-- @function folder_count
-- @tparam string name 文件夹名称
-- @treturn number,number 新邮件数和总邮件数
--- 文件夹邮件数量 @en Get folder message count
-- @tparam string name 文件夹名 @en Folder name
-- @treturn table 数量统计 @en Count statistics
function XiYuanMaildir:folder_count(name)
    if not self._options.maildir_ext then
        return 0, 0
    end

    local folder_path = self:_join(self._path, self:_folder_to_path(name))

    local new_count = 0
    local cur_count = 0

    for _ in self:_iter_dir(self:_join(folder_path, SUBDIRS.NEW)) do
        new_count = new_count + 1
    end
    for _ in self:_iter_dir(self:_join(folder_path, SUBDIRS.CUR)) do
        cur_count = cur_count + 1
    end

    return new_count, new_count + cur_count
end

------------------------------------------------------------------------------
-- 统计信息
------------------------------------------------------------------------------

--- 获取统计信息
-- @function stats
-- @treturn table 统计信息
--- 获取统计信息 @en Get statistics
-- @treturn table 统计信息 @en Statistics
function XiYuanMaildir:stats()
    local new_count = 0
    local cur_count = 0
    local total_size = 0

    for key in self:_iter_dir(self:_join(self._path, SUBDIRS.NEW)) do
        new_count = new_count + 1
        local info = self:info(key)
        if info then
            total_size = total_size + info.size
        end
    end

    for key in self:_iter_dir(self:_join(self._path, SUBDIRS.CUR)) do
        cur_count = cur_count + 1
        local info = self:info(key)
        if info then
            total_size = total_size + info.size
        end
    end

    return {
        new_count = new_count,
        cur_count = cur_count,
        total_count = new_count + cur_count,
        total_size = total_size,
        folder = self._path,
    }
end

------------------------------------------------------------------------------
-- 私有方法: 基础操作
------------------------------------------------------------------------------

--- 检查路径是否存在
function XiYuanMaildir:_exists(path)
    -- 先尝试文件检测，再尝试目录检测
    local mode = lfs and lfs.attributes(path, "mode")
    if mode then return mode == "directory" or mode == "file" end
    -- 无 lfs 时回退：检查能否写入临时文件
    local probe = path .. "/.xiyuan_exists_test"
    local f, err = io.open(probe, "w")
    if f then f:close(); os.remove(probe); return true end
    -- 可能是文件（非目录）：直接尝试打开
    f, err = io.open(path, "r")
    if f then f:close(); return true end
    return false
end

--- 检查是否为目录
function XiYuanMaildir:_is_dir(path)
    -- 简单检查：尝试打开目录
    local f = io.open(path, "r")
    if f then
        f:close()
        -- 进一步检查：看是否有子目录
        for item in self:_iter_dir(path) do
            return true
        end
    end
    return false
end

--- 创建 Maildir
function XiYuanMaildir:_create()
    local dirs = {
        self._path,
        self:_join(self._path, SUBDIRS.NEW),
        self:_join(self._path, SUBDIRS.CUR),
        self:_join(self._path, SUBDIRS.TMP),
    }

    for _, dir in ipairs(dirs) do
        if not self:_exists(dir) then
            self:_mkdir(dir)
        end
    end

    -- Maildir++ 控制目录
    if self._options.maildir_ext then
        self:_mkdir(self:_join(self._path, ".control"))
        self:_mkdir(self:_join(self._path, ".drafts"))
        self:_mkdir(self:_join(self._path, ".sent"))
        self:_mkdir(self:_join(self._path, ".trash"))
        self:_mkdir(self:_join(self._path, ".spam"))
    end

    return true
end

--- 验证 Maildir
function XiYuanMaildir:_validate()
    for _, subdir in pairs(SUBDIRS) do
        local path = self:_join(self._path, subdir)
        if not self:_exists(path) then
            return false, "invalid maildir: missing " .. subdir
        end
    end
    return true
end

--- 邮件路径
function XiYuanMaildir:_mail_path(key, subdir)
    return self:_join(self._path, subdir, key)
end

--- 生成唯一标识
function XiYuanMaildir:_generate_uniq()
    -- 使用时间戳和随机数
    local time = os.time()
    local pid = tostring(os.getpid() or 1)
    local rand = math.random(1000000)
    return time .. "P" .. pid .. "Q" .. rand
end

--- 获取主机名
function XiYuanMaildir:_get_hostname()
    -- 简化实现：使用固定值
    return "localhost"
end

--- 解析文件名
function XiYuanMaildir:_parse_filename(key)
    -- 格式: base:flags,info,info2
    -- 或: base,info,info2
    local base, flags_part = key:match("^(.+):([^,]+)")

    if not base then
        -- 没有 flags
        base = key:match("^([^,]+)")
        flags_part = ""
    end

    -- 解析 flags
    local flags = ""
    if flags_part then
        for flag in flags_part:gmatch(".") do
            if FLAGS[flag] then
                flags = flags .. flag
            end
        end
    end

    -- 提取扩展名
    local ext = ""
    local base_name = base
    if base:match("%.[^.]+$") then
        ext = base:match("(%.[^.]+)$") or ""
        base_name = base:sub(1, -#ext - 1)
    end

    return {
        base = base,
        base_name = base_name,
        flags = flags,
        ext = ext,
    }
end

--- 合并标志
function XiYuanMaildir:_merge_flags(current, add)
    for i = 1, #add do
        local flag = add:sub(i, i)
        if not current:find(flag, 1, true) then
            current = current .. flag
        end
    end
    return current
end

--- 移除标志
function XiYuanMaildir:_remove_flags(current, remove)
    for i = 1, #remove do
        local flag = remove:sub(i, i)
        current = current:gsub(flag, "")
    end
    return current
end

--- 文件夹名称转路径
function XiYuanMaildir:_folder_to_path(name)
    if self._options.dotfolders then
        return "." .. name:gsub("%.", "/")
    else
        return name:gsub("%.", "/")
    end
end

--- 路径转文件夹名称
function XiYuanMaildir:_path_to_folder(path)
    if self._options.dotfolders and path:sub(1, 1) == "." then
        return path:sub(2):gsub("/", ".")
    else
        return path:gsub("/", ".")
    end
end

--- 列出目录
function XiYuanMaildir:_list_dir(path, result, filter)
    if not self:_exists(path) then
        return
    end

    for key in self:_iter_dir(path) do
        if filter(key) then
            table.insert(result, key)
        end
    end
end

--- 目录迭代器
function XiYuanMaildir:_iter_dir(path)
    if not self:_exists(path) then
        return function() end
    end

    local cmd
    if package.config:sub(1,1) == "\\" then
        cmd = string.format('dir /b "%s" 2>nul', path:gsub("/", "\\"))
    else
        cmd = string.format("ls -1 '%s' 2>/dev/null", path)
    end
    local handle = io.popen(cmd)
    if not handle then
        return function() end
    end

    return function()
        local line = handle:read("*l")
        if not line then
            handle:close()
            return nil
        end
        return line
    end
end

--- 路径连接
function XiYuanMaildir:_join(...)
    local parts = {}
    for i, v in ipairs({...}) do
        if v and v ~= "" then
            -- 移除首尾分隔符
            v = v:gsub("^[/\\]+", ""):gsub("[/\\]+$", "")
            table.insert(parts, v)
        end
    end
    return table.concat(parts, "/")
end

--- 创建目录（跨平台）
function XiYuanMaildir:_mkdir(path)
    if package.config:sub(1,1) == "\\" then
        os.execute(string.format('mkdir "%s" 2>nul', path))
    else
        os.execute(string.format("mkdir -p '%s' 2>/dev/null", path))
    end
end

--- 删除目录树（跨平台）
function XiYuanMaildir:_rmrf(path)
    if package.config:sub(1,1) == "\\" then
        os.execute(string.format('rmdir /s /q "%s" 2>nul', path))
    else
        os.execute(string.format("rm -rf '%s' 2>/dev/null", path))
    end
    return not self:_exists(path)
end

--- fsync（Windows 上为空操作）
function XiYuanMaildir:_fsync(path)
    if package.config:sub(1,1) == "\\" then
        return true  -- Windows 不需要显式 sync
    end
    os.execute(string.format("sync -f '%s' 2>/dev/null", path))
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanMaildir.SUBDIRS = SUBDIRS
XiYuanMaildir.FLAGS = FLAGS

return XiYuanMaildir
