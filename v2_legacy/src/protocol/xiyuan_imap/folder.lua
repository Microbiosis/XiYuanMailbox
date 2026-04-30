--[[
  xiyuan_imap/folder.lua - IMAP 文件夹操作

  提供 IMAP 文件夹的创建、删除、订阅等操作
]]

local Folder = {}
Folder.__index = Folder

-- 文件夹类型
local FOLDER_TYPE = {
    INBOX = "INBOX",
    SENT = "Sent",
    DRAFTS = "Drafts",
    TRASH = "Trash",
    JUNK = "Junk",
    ARCHIVE = "Archive",
    STARRED = "[Gmail]/Starred",
    ALL_MAIL = "[Gmail]/All Mail",
    IMPORTANT = "[Gmail]/Important",
    LABEL = "[Gmail]/Labels/",
}

-- 文件夹属性
local FOLDER_ATTRIBUTES = {
    MARKED = "\\Marked",
    UNMARKED = "\\Unmarked",
    NO_SELECT = "\\NoSelect",
    NO_INFERIORS = "\\NoInferiors",
    HAS_CHILDREN = "\\HasChildren",
    HAS_NO_CHILDREN = "\\HasNoChildren",
    CONTAINER_ONLY = "\\ContainerOnly",
    PERSONAL = "\\Personal",
    NONEDITABLE = "\\NonEditable",
}

-- 创建文件夹对象
function Folder.new(client, name, attributes)
    local self = setmetatable({}, Folder)

    self.client = client
    self.name = name
    self.attributes = attributes or {}
    self.hierarchy = name:match("^(.+)/[^/]+$")
    self.short_name = name:match("/([^/]+)$") or name

    -- 文件夹状态
    self.exists = 0  -- 邮件数量
    self.recent = 0  -- 新邮件数量
    self.uidvalidity = nil
    self.uidnext = nil
    self.unseen = 0  -- 未读数量
    self.mod_seq = nil  -- 修改序列号

    -- 子文件夹
    self.children = {}

    return self
end

-- 判断是否是指定类型
function Folder:is_inbox()
    return self.name:upper() == "INBOX"
end

function Folder:is_sent()
    return self:match_type("sent")
end

function Folder:is_drafts()
    return self:match_type("draft")
end

function Folder:is_trash()
    return self:match_type("trash")
end

function Folder:is_spam()
    return self:match_type("spam") or self:match_type("junk")
end

function Folder:match_type(type_name)
    local type_lower = type_name:lower()
    local name_lower = self.name:lower()

    return name_lower:find(type_lower) ~= nil
end

-- 检查属性
function Folder:has_attribute(attr)
    for _, a in ipairs(self.attributes) do
        if a:lower() == attr:lower() then
            return true
        end
    end
    return false
end

function Folder:can_select()
    return not self:has_attribute("\\NoSelect")
end

function Folder:has_children()
    return self:has_attribute("\\HasChildren")
end

function Folder:is_personal()
    return self:has_attribute("\\Personal")
end

-- 获取标准类型
function Folder:get_type()
    if self:is_inbox() then
        return "inbox"
    end

    local name_upper = self.name:upper()

    if name_upper:match("SENT") then
        return "sent"
    elseif name_upper:match("DRAFT") then
        return "drafts"
    elseif name_upper:match("TRASH") then
        return "trash"
    elseif name_upper:match("JUNK") or name_upper:match("SPAM") then
        return "junk"
    elseif name_upper:match("ARCHIVE") then
        return "archive"
    elseif name_upper:match("STARRED") or name_upper:match("FLAG") then
        return "starred"
    elseif name_upper:match("ALL") then
        return "all"
    elseif name_upper:match("IMPORTANT") then
        return "important"
    end

    return "custom"
end

-- 订阅/取消订阅
function Folder:subscribe()
    if not self.client then
        return false, "No client"
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("SUBSCRIBE", { self.name })

    local ok, err = self.client:send_command(cmd)

    if ok then
        self._subscribed = true
    end

    return ok, err
end

function Folder:unsubscribe()
    if not self.client then
        return false, "No client"
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("UNSUBSCRIBE", { self.name })

    local ok, err = self.client:send_command(cmd)

    if ok then
        self._subscribed = false
    end

    return ok, err
end

function Folder:is_subscribed()
    return self._subscribed or false
end

-- 创建子文件夹
function Folder:create_subfolder(name)
    if not self.client then
        return nil, "No client"
    end

    local full_name = self.name .. "/" .. name

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("CREATE", { full_name })

    local ok, err = self.client:send_command(cmd)

    if ok then
        return Folder.new(self.client, full_name), nil
    end

    return nil, err
end

-- 删除文件夹
function Folder:delete()
    if not self.client then
        return false, "No client"
    end

    if self:is_inbox() then
        return false, "Cannot delete INBOX"
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("DELETE", { self.name })

    return self.client:send_command(cmd)
end

-- 重命名文件夹
function Folder:rename(new_name)
    if not self.client then
        return false, "No client"
    end

    if self:is_inbox() then
        return false, "Cannot rename INBOX"
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("RENAME", { self.name, new_name })

    local ok, err = self.client:send_command(cmd)

    if ok then
        self.name = new_name
        self.short_name = new_name:match("/([^/]+)$") or new_name
    end

    return ok, err
end

-- 获取状态
function Folder:status(items)
    if not self.client then
        return nil, "No client"
    end

    items = items or { "MESSAGES", "RECENT", "UIDNEXT", "UIDVALIDITY", "UNSEEN" }

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("STATUS", { self.name, items })

    local ok, response = self.client:send_command(cmd)

    if ok and response then
        return self:_parse_status_response(response)
    end

    return nil, response
end

function Folder:_parse_status_response(response)
    local status = {}

    -- 解析 STATUS 响应
    for item, value in response:gmatch('(%w+)%s+(%d+)') do
        item = item:upper()
        if item == "MESSAGES" then
            status.messages = tonumber(value)
        elseif item == "RECENT" then
            status.recent = tonumber(value)
        elseif item == "UIDNEXT" then
            status.uidnext = tonumber(value)
        elseif item == "UIDVALIDITY" then
            status.uidvalidity = tonumber(value)
        elseif item == "UNSEEN" then
            status.unseen = tonumber(value)
        end
    end

    return status
end

-- 刷新状态
function Folder:refresh()
    local status, err = self:status({
        "MESSAGES", "RECENT", "UIDNEXT", "UIDVALIDITY", "UNSEEN"
    })

    if status then
        self.exists = status.messages or self.exists
        self.recent = status.recent or self.recent
        self.uidnext = status.uidnext or self.uidnext
        self.uidvalidity = status.uidvalidity or self.uidvalidity
        self.unseen = status.unseen or self.unseen
    end

    return status, err
end

-- 列出子文件夹
function Folder:list_subscribed(reference, pattern)
    if not self.client then
        return {}, "No client"
    end

    reference = reference or self.name
    pattern = pattern or "*"

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("LSUB", { reference, pattern })

    local ok, response = self.client:send_command(cmd)

    if ok then
        return self:_parse_list_response(response, true)
    end

    return {}, response
end

function Folder:list_all(reference, pattern)
    if not self.client then
        return {}, "No client"
    end

    reference = reference or self.name
    pattern = pattern or "*"

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("LIST", { reference, pattern })

    local ok, response = self.client:send_command(cmd)

    if ok then
        return self:_parse_list_response(response, false)
    end

    return {}, response
end

function Folder:_parse_list_response(response, subscribed_only)
    local folders = {}

    -- 解析 LIST/LSUB 响应
    -- 格式: * LIST (attributes) "hierarchy" folder_name
    for attributes_str, hierarchy, name in response:gmatch('*%s+LIST%s+%(([^)]*)%)%s+(".*")%s+([^%c]+)') do
        -- 解析属性
        local attributes = {}
        for attr in attributes_str:gmatch("[^%s]+") do
            table.insert(attributes, attr)
        end

        -- 清理名称
        name = name:gsub('^"', ""):gsub('"$', "")
        hierarchy = hierarchy:gsub('^"', ""):gsub('"$', "")

        local folder = Folder.new(self.client, name, attributes)
        folder.hierarchy = hierarchy
        folder._subscribed = subscribed_only

        table.insert(folders, folder)
    end

    return folders
end

-- 复制到文件夹
function Folder:copy_messages(message_set, target_folder)
    if not self.client then
        return false, "No client"
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("COPY", { message_set, target_folder })

    return self.client:send_command(cmd)
end

-- 移动到文件夹
function Folder:move_messages(message_set, target_folder)
    -- IMAP 没有直接的 MOVE 命令，使用 COPY + STORE +UID MOVE (if supported)
    local ok, err = self:copy_messages(message_set, target_folder)

    if not ok then
        return false, err
    end

    -- 将原邮件标记为删除
    local ok2, err2 = self.client:add_flags(message_set, "\\Deleted")

    if ok2 then
        -- expunge
        self.client:expunge()
    end

    return ok2, err2
end

-- 获取路径分隔符
function Folder:get_delimiter()
    if not self.client then
        return "."
    end

    -- 从 LIST 响应中获取
    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("LIST", { "", "" })

    local ok, response = self.client:send_command(cmd)

    if ok and response then
        local delimiter = response:match('"%s+(.)%s+"')
        return delimiter or "."
    end

    return "."
end

-- 比较文件夹
function Folder:equals(other)
    if not other then
        return false
    end

    return self.name == other.name
end

-- 转为字符串
function Folder:__tostring()
    return string.format("Folder(%s, exists=%d)", self.name, self.exists)
end

Folder.TYPE = FOLDER_TYPE
Folder.ATTRIBUTES = FOLDER_ATTRIBUTES

return Folder
