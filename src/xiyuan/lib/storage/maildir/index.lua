--[[
    Maildir Index Module
    Maildir 索引模块

    Provides indexing functionality for fast email lookup
    为快速邮件查找提供索引功能

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- Path separator / 路径分隔符
-- Dependencies / 依赖
local reader = require("xiyuan.lib.storage.maildir.reader")
--[[
    MaildirIndex class
    MaildirIndex 类
]]
local MaildirIndex = {}
MaildirIndex.__index = MaildirIndex
_M.MaildirIndex = MaildirIndex
--[[
    Create new index
    创建新索引

    @param maildir table Maildir instance / Maildir 实例
    @param options table Index options / 索引选项
    @return table Index instance / 索引实例
]]
function MaildirIndex.new(maildir, options)
    local instance = setmetatable({}, MaildirIndex)
    instance.maildir = maildir
    instance.options = options or {}
    instance.index = {}
    instance.last_updated = 0
    instance.dirty = false
    return instance
end
--[[
    Build index from maildir
    从 maildir 构建索引

    @return boolean Success / 是否成功
]]
function MaildirIndex:build()
    self.index = {}

    -- Index new emails / 索引新邮件
    local new_files = reader.list_new(self.maildir)
    for _, filename in ipairs(new_files) do
        self.index[filename] = {
            subdir = "new",
            flags = "",
            indexed_at = os.time()
        }
    end

    -- Index cur emails / 索引当前邮件
    local cur_files = reader.list_cur(self.maildir)
    for _, filename in ipairs(cur_files) do
        self.index[filename] = {
            subdir = "cur",
            flags = reader.parse_flags(filename),
            indexed_at = os.time()
        }
    end

    self.last_updated = os.time()
    self.dirty = false
    return true
end
--[[
    Update index with new emails only
    仅用新邮件更新索引

    @return number Number of new files added / 新增文件数
]]
function MaildirIndex:update()
    local count = 0

    -- Check new directory / 检查 new 目录
    local new_files = reader.list_new(self.maildir)
    for _, filename in ipairs(new_files) do
        if not self.index[filename] then
            self.index[filename] = {
                subdir = "new",
                flags = "",
                indexed_at = os.time()
            }
            count = count + 1
        end
    end

    -- Check cur directory / 检查 cur 目录
    local cur_files = reader.list_cur(self.maildir)
    for _, filename in ipairs(cur_files) do
        if not self.index[filename] then
            self.index[filename] = {
                subdir = "cur",
                flags = reader.parse_flags(filename),
                indexed_at = os.time()
            }
            count = count + 1
        end
    end

    if count > 0 then
        self.dirty = true
    end

    return count
end
--[[
    Search emails by pattern
    按模式搜索邮件

    @param pattern string Search pattern / 搜索模式
    @return table List of matching filenames / 匹配的文件名列表
]]
function MaildirIndex:search(pattern)
    local results = {}

    for filename, _ in pairs(self.index) do
        if pattern == "" or filename:match(pattern) then
            table.insert(results, filename)
        end
    end

    return results
end
--[[
    Get email info by filename
    通过文件名获取邮件信息

    @param filename string Filename / 文件名
    @return table|nil Email info / 邮件信息
]]
function MaildirIndex:get_info(filename)
    return self.index[filename]
end
--[[
    Get all emails with specific flag
    获取具有特定标志的所有邮件

    @param flag string Flag to filter / 要筛选的标志
    @return table List of filenames / 文件名列表
]]
function MaildirIndex:get_by_flag(flag)
    local results = {}
    for filename, info in pairs(self.index) do
        if info.flags and info.flags:find(flag, 1, true) then
            table.insert(results, filename)
        end
    end
    return results
end
--[[
    Get index statistics
    获取索引统计信息

    @return table Statistics / 统计信息
]]
function MaildirIndex:stats()
    local new_count = 0
    local cur_count = 0
    local flagged = {}

    for _, info in pairs(self.index) do
        if info.subdir == "new" then
            new_count = new_count + 1
        else
            cur_count = cur_count + 1
        end

        if info.flags then
            for i = 1, #info.flags do
                local f = info.flags:sub(i, i)
                flagged[f] = (flagged[f] or 0) + 1
            end
        end
    end

    return {
        total = new_count + cur_count,
        new = new_count,
        current = cur_count,
        flagged = flagged,
        last_updated = self.last_updated
    }
end
--[[
    Clear index
    清除索引
]]
function MaildirIndex:clear()
    self.index = {}
    self.last_updated = 0
    self.dirty = false
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
