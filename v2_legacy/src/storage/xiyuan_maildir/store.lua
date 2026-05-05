---
--- 汐源邮箱 Maildir 存储模块
--- 符合 Maildir/Maildir++ 规范
---

local xiyuan_maildir = {}
local _M = xiyuan_maildir

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Maildir"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_path = require("xiyuan.xiyuan_utils").path
local xiyuan_string = require("xiyuan.xiyuan_utils").string
local xiyuan_time = require("xiyuan.xiyuan_utils").time

-- ============================================
-- 常量定义
-- ============================================

-- Maildir 子目录
_M.SUBDIRS = {
    NEW = "new",      -- 新邮件
    CUR = "cur",      -- 当前邮件
    TMP = "tmp",      -- 临时文件
}

-- 邮件标志
_M.FLAGS = {
    PASSED = "P",     -- Passed (redirected)
    REPLIED = "R",    -- Replied
    SEEN = "S",       -- Seen (read)
    TRASHED = "T",    -- Marked for deletion (trashed)
    DRAFT = "D",      -- Draft
    FLAGGED = "F",    -- Flagged (important)
    JUNK = "J",       -- Junk (spam)
}

-- 标志别名（兼容性）
_M.FLAG_ALIASES = {
    important = "F",
    starred = "F",
    spam = "J",
    unread = nil,     -- 未读是默认状态
}

-- ============================================
-- 工具函数
-- ============================================

--- 生成唯一文件名
function _M.generate_unique_id()
    local timestamp = xiyuan_time.time()
    local pid = xiyuan_string.random_hex(4)
    local hostname = _M._hostname or "localhost"
    local random = xiyuan_string.random_hex(6)

    return string.format("%d.%s.%s_%s",
        timestamp,
        pid,
        hostname,
        random
    )
end

--- 生成带标志的文件名
function _M.make_filename(unique_id, flags)
    if not flags or flags == "" then
        return unique_id
    end

    -- 标志格式: ,FLAGS=...
    local sorted_flags = {}
    for flag in flags:gmatch(".") do
        if not sorted_flags[flag] then
            table.insert(sorted_flags, flag)
        end
    end
    table.sort(sorted_flags)

    return unique_id .. ",2," .. table.concat(sorted_flags)
end

--- 解析文件名中的标志
function _M.parse_flags(filename)
    local unique_id, flags = filename:match("^(.+),2,(.+)$")
    if not unique_id then
        return filename, ""
    end

    -- 确保标志按字母排序
    local sorted = {}
    for flag in flags:gmatch(".") do
        table.insert(sorted, flag)
    end
    table.sort(sorted)

    return unique_id, table.concat(sorted)
end

--- 解析邮件路径
function _M.parse_mail_path(path)
    local folder, subdir, filename = path:match("^(.+)/([^/]+)/(.+)$")
    if not folder then
        return nil, nil, path
    end
    return folder, subdir, filename
end

-- ============================================
-- MaildirStore 类
-- ============================================

local MaildirStore = {}
MaildirStore.__index = MaildirStore

--- 创建 MaildirStore 实例
function _M.create_store(root_path)
    local self = setmetatable({}, MaildirStore)

    self.root_path = xiyuan_path.normalize(root_path)
    self._initialized = false
    self._lock_timeout = 10
    self._lock_file = nil

    return self
end

--- 初始化 Maildir 目录结构
function MaildirStore:initialize()
    if self._initialized then
        return true
    end

    -- 创建根目录
    if not xiyuan_path.exists(self.root_path) then
        local ok, err = xiyuan_path.mkdir(self.root_path)
        if not ok then
            return false, "Failed to create root: " .. err
        end
    end

    -- 创建子目录
    for _, subdir in pairs(_M.SUBDIRS) do
        local subdir_path = xiyuan_path.join(self.root_path, subdir)
        if not xiyuan_path.exists(subdir_path) then
            local ok, err = xiyuan_path.mkdir(subdir_path)
            if not ok then
                return false, "Failed to create " .. subdir .. ": " .. err
            end
        end
    end

    self._initialized = true
    return true
end

--- 检查目录是否已初始化
function MaildirStore:is_initialized()
    if not self._initialized then
        for _, subdir in pairs(_M.SUBDIRS) do
            local path = xiyuan_path.join(self.root_path, subdir)
            if not xiyuan_path.exists(path) then
                return false
            end
        end
        self._initialized = true
    end
    return true
end

--- 获取子目录路径
function MaildirStore:get_subdir_path(subdir)
    return xiyuan_path.join(self.root_path, subdir)
end

--- 列出邮件文件
function MaildirStore:list_messages(subdir)
    subdir = subdir or _M.SUBDIRS.CUR
    local dir_path = self:get_subdir_path(subdir)

    if not xiyuan_path.exists(dir_path) then
        return {}, nil
    end

    local files = {}
    local entries, err = xiyuan_path.list_dir(dir_path)

    if not entries then
        return {}, err
    end

    for _, entry in ipairs(entries) do
        if entry.type == "file" then
            table.insert(files, {
                name = entry.name,
                path = xiyuan_path.join(dir_path, entry.name),
                subdir = subdir,
            })
        end
    end

    return files, nil
end

--- 列出所有邮件（包括 new 和 cur）
function MaildirStore:list_all_messages()
    local all = {}
    local err

    for _, subdir in ipairs({_M.SUBDIRS.NEW, _M.SUBDIRS.CUR}) do
        local files, list_err = self:list_messages(subdir)
        if list_err then
            err = list_err
        end
        for _, f in ipairs(files) do
            table.insert(all, f)
        end
    end

    return all, err
end

--- 读取邮件内容
function MaildirStore:read_message(file_path)
    return xiyuan_path.read_file(file_path)
end

--- 获取邮件元信息
function MaildirStore:get_message_info(file_path)
    local name = xiyuan_path.filename(file_path)
    local unique_id, flags = _M.parse_flags(name)

    local stat = xiyuan_path.stat(file_path)
    if not stat then
        return nil
    end

    return {
        unique_id = unique_id,
        flags = flags,
        filename = name,
        path = file_path,
        size = stat.size,
        mtime = stat.mtime,
    }
end

--- 递送新邮件
function MaildirStore:deliver(raw_message)
    local ok, err = self:initialize()
    if not ok then
        return nil, err
    end

    -- 生成唯一文件名
    local unique_id = _M.generate_unique_id()
    local dest_path = xiyuan_path.join(
        self.root_path,
        _M.SUBDIRS.TMP,
        unique_id
    )

    -- 写入临时文件
    local write_ok, write_err = xiyuan_path.write_file(dest_path, raw_message)
    if not write_ok then
        return nil, "Failed to write message: " .. write_err
    end

    -- 确保文件内容刷新到磁盘
    -- 在 Lua 中通常由系统自动处理

    -- 移动到 new 目录
    local new_path = xiyuan_path.join(self.root_path, _M.SUBDIRS.NEW, unique_id)
    local move_ok, move_err = xiyuan_path.move(dest_path, new_path)
    if not move_ok then
        -- 清理临时文件
        xiyuan_path.remove(dest_path)
        return nil, "Failed to move message: " .. move_err
    end

    return {
        path = new_path,
        unique_id = unique_id,
    }
end

--- 移动邮件到 cur（标记为已接收）
function MaildirStore:mark_received(source_path, flags)
    local folder, subdir, filename = _M.parse_mail_path(source_path)

    if subdir == _M.SUBDIRS.CUR then
        -- 已经在 cur 中，只更新标志
        return self:set_flags(source_path, flags)
    end

    -- 生成新文件名
    local unique_id = filename
    local new_filename = _M.make_filename(unique_id, flags or "")
    local dest_path = xiyuan_path.join(
        self.root_path,
        _M.SUBDIRS.CUR,
        new_filename
    )

    local ok, err = xiyuan_path.move(source_path, dest_path)
    if not ok then
        return nil, "Failed to move message: " .. err
    end

    return {
        path = dest_path,
        unique_id = unique_id,
        flags = flags or "",
    }
end

--- 设置邮件标志
function MaildirStore:set_flags(file_path, flags)
    local folder, subdir, filename = _M.parse_mail_path(file_path)
    local unique_id = _M.parse_flags(filename)

    -- 生成新文件名
    local new_filename = _M.make_filename(unique_id, flags or "")
    local dest_path = xiyuan_path.join(
        folder or self.root_path,
        subdir or _M.SUBDIRS.CUR,
        new_filename
    )

    if file_path ~= dest_path then
        local ok, err = xiyuan_path.move(file_path, dest_path)
        if not ok then
            return nil, "Failed to rename message: " .. err
        end
    end

    return {
        path = dest_path,
        unique_id = unique_id,
        flags = flags or "",
    }
end

--- 添加标志
function MaildirStore:add_flags(file_path, new_flags)
    local folder, subdir, filename = _M.parse_mail_path(file_path)
    local _, current_flags = _M.parse_flags(filename)

    -- 合并标志
    local merged = current_flags
    for flag in new_flags:gmatch(".") do
        if not current_flags:find(flag) then
            merged = merged .. flag
        end
    end

    return self:set_flags(file_path, merged)
end

--- 移除标志
function MaildirStore:remove_flags(file_path, remove_flags)
    local folder, subdir, filename = _M.parse_mail_path(file_path)
    local _, current_flags = _M.parse_flags(filename)

    -- 移除标志
    local merged = current_flags
    for flag in remove_flags:gmatch(".") do
        merged = merged:gsub(flag, "")
    end

    return self:set_flags(file_path, merged)
end

--- 删除邮件
function MaildirStore:delete_message(file_path)
    return xiyuan_path.remove(file_path)
end

--- 复制邮件
function MaildirStore:copy_message(source_path, dest_store, dest_folder)
    -- 读取邮件内容
    local content, err = self:read_message(source_path)
    if not content then
        return nil, "Failed to read source: " .. err
    end

    -- 递送到目标 store
    local result, deliver_err = dest_store:deliver(content)
    if not result then
        return nil, "Failed to deliver copy: " .. deliver_err
    end

    return result
end

--- 获取邮件数量统计
function MaildirStore:get_stats()
    local stats = {
        total = 0,
        new = 0,
        cur = 0,
        total_size = 0,
        flags = {},
    }

    local messages, err = self:list_all_messages()
    if err then
        return nil, err
    end

    for _, msg in ipairs(messages) do
        stats.total = stats.total + 1
        stats.total_size = stats.total_size + (msg.size or 0)

        if msg.subdir == _M.SUBDIRS.NEW then
            stats.new = stats.new + 1
        elseif msg.subdir == _M.SUBDIRS.CUR then
            stats.cur = stats.cur + 1
        end

        -- 统计标志
        if msg.flags and msg.flags ~= "" then
            for flag in msg.flags:gmatch(".") do
                stats.flags[flag] = (stats.flags[flag] or 0) + 1
            end
        end
    end

    return stats
end

--- 清理临时目录
function MaildirStore:cleanup_tmp()
    local tmp_path = self:get_subdir_path(_M.SUBDIRS.TMP)
    if not xiyuan_path.exists(tmp_path) then
        return 0
    end

    local files, err = xiyuan_path.list_dir(tmp_path)
    if not files then
        return 0, err
    end

    local now = xiyuan_time.time()
    local cleaned = 0

    for _, entry in ipairs(files) do
        if entry.type == "file" then
            local file_path = xiyuan_path.join(tmp_path, entry.name)
            local stat = xiyuan_path.stat(file_path)

            -- 删除超过 36 小时的临时文件
            if stat and (now - stat.mtime) > 129600 then
                xiyuan_path.remove(file_path)
                cleaned = cleaned + 1
            end
        end
    end

    return cleaned
end

return _M
