--[[
XiYuanMaildir - XiYuan Mailbox Maildir 格式处理（薄封装层）

V3.5.2: 委托给 Rust ext.maildir.* 实现，消除纯 Lua 文件系统操作和 shell 命令。
]]

local XiYuanMaildir = {}
XiYuanMaildir.__index = XiYuanMaildir

--- Maildir 子目录
local SUBDIRS = {
    NEW = "new",
    CUR = "cur",
    TMP = "tmp",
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

--- 创建 Maildir 实例
function XiYuanMaildir.new(path, options)
    local self = setmetatable({}, XiYuanMaildir)
    self._path = path
    self._options = options or {}
    -- 如果需要，创建 Maildir 目录结构
    if self._options.create ~= false then
        ext.maildir.create(path)
    end
    return self
end

--- 获取 Maildir 路径
function XiYuanMaildir:path()
    return self._path
end

--- 检查邮件是否存在
function XiYuanMaildir:exists(key)
    local mails = ext.maildir.list(self._path)
    if not mails then return false end
    for _, m in ipairs(mails) do
        if m.key == key then return true end
    end
    return false
end

--- 获取邮件内容
function XiYuanMaildir:get(key)
    return ext.maildir.read(self._path, key)
end

--- 获取邮件元数据/标志
function XiYuanMaildir:info(key)
    local mails = ext.maildir.list(self._path)
    if not mails then return nil end
    for _, m in ipairs(mails) do
        if m.key == key then return m end
    end
    return nil
end

--- 列出邮件
function XiYuanMaildir:list(subdir, filter)
    local mails = ext.maildir.list(self._path)
    if not mails then return {} end
    -- 如果指定了子目录或过滤器，在 Lua 侧过滤
    if subdir or filter then
        local result = {}
        for _, m in ipairs(mails) do
            local match = true
            if subdir and m.subdir ~= subdir then match = false end
            if filter and not filter(m) then match = false end
            if match then table.insert(result, m) end
        end
        return result
    end
    return mails
end

--- 添加新邮件
function XiYuanMaildir:add(content, options)
    return ext.maildir.write(self._path, content)
end

--- 删除邮件
function XiYuanMaildir:delete(key)
    return ext.maildir.delete(self._path, key)
end

--- 设置邮件标志
function XiYuanMaildir:set_flags(key, flags)
    return ext.maildir.set_flags(self._path, key, flags)
end

--- 添加标志
function XiYuanMaildir:add_flags(key, add_flags)
    local info = self:info(key)
    if not info then return false end
    local current = info.flags or ""
    local new_flags = current
    for flag in add_flags:gmatch("[A-Z]") do
        if not new_flags:find(flag, 1, true) then
            new_flags = new_flags .. flag
        end
    end
    -- 排序标志（Maildir 规范要求字母顺序）
    local sorted = {}
    for c in new_flags:gmatch("[A-Z]") do table.insert(sorted, c) end
    table.sort(sorted)
    return ext.maildir.set_flags(self._path, key, table.concat(sorted))
end

--- 移除标志
function XiYuanMaildir:remove_flags(key, remove_flags)
    local info = self:info(key)
    if not info then return false end
    local current = info.flags or ""
    local new_flags = current
    for flag in remove_flags:gmatch("[A-Z]") do
        new_flags = new_flags:gsub(flag, "")
    end
    return ext.maildir.set_flags(self._path, key, new_flags)
end

--- 投递邮件（new -> cur）
function XiYuanMaildir:deliver(key)
    return ext.maildir.move(self._path, "new/" .. key, "cur/" .. key)
end

--- 同步 Maildir 状态
function XiYuanMaildir:sync()
    -- Rust 侧操作已经是直接文件系统操作，无需额外同步
    return true
end

--- 创建子文件夹
function XiYuanMaildir:create_folder(name)
    local folder_path = self._path .. "/." .. name
    return ext.maildir.create(folder_path)
end

--- 删除子文件夹
function XiYuanMaildir:delete_folder(name)
    local folder_path = self._path .. "/." .. name
    if ext.platform.fs.is_dir(folder_path) then
        ext.platform.fs.remove(folder_path)
        return true
    end
    return false
end

--- 重命名子文件夹
function XiYuanMaildir:rename_folder(old_name, new_name)
    -- 使用 Rust 平台层的文件系统操作
    local old_path = self._path .. "/." .. old_name
    local new_path = self._path .. "/." .. new_name
    if ext.platform.fs.is_dir(old_path) then
        -- 需要目录重命名，使用 ext.platform.fs 的 rename
        -- 如果 Rust 侧没有 rename，回退到 os.rename
        local ok = os.rename(old_path, new_path)
        return ok ~= nil
    end
    return false
end

--- 列出子文件夹
function XiYuanMaildir:list_folders(parent)
    return ext.maildir.list_folders(self._path)
end

--- 统计文件夹中的邮件数
function XiYuanMaildir:folder_count(name)
    if name then
        local folder_path = self._path .. "/." .. name
        return ext.maildir.count(folder_path)
    end
    return ext.maildir.count(self._path)
end

--- 获取存储统计信息
function XiYuanMaildir:stats()
    local total = ext.maildir.count(self._path)
    local unread = ext.maildir.unread_count(self._path)
    return {
        total = total or 0,
        unread = unread or 0,
        read = (total or 0) - (unread or 0),
        path = self._path,
    }
end

return XiYuanMaildir
