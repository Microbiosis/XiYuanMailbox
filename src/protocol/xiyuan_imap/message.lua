--[[
  xiyuan_imap/message.lua - IMAP 消息操作

  提供 IMAP 邮件消息的获取、标记、移动等操作
]]

local Message = {}
Message.__index = Message

-- 邮件标志
local FLAG = {
    SEEN = "\\Seen",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft",
    RECENT = "\\Recent",
}

-- 创建消息对象
function Message.new(client, folder, data)
    local self = setmetatable({}, Message)

    self.client = client
    self.folder = folder

    -- 基本信息
    self.sequence_number = data.sequence_number or 0
    self.uid = data.uid or 0
    self.message_id = data.message_id

    -- 大小
    self.size = data.size or 0
    self.size_in_bytes = data.size_in_bytes or 0

    -- 标志
    self.flags = data.flags or {}

    -- 日期
    self.internal_date = data.internal_date
    self.date = data.date
    self.timezone = data.timezone

    -- 头部信息
    self.headers = data.headers or {}

    -- 内容（按需加载）
    self.body = nil
    self.body_structure = nil
    self.envelope = nil

    -- 摘要信息
    self.subject = data.subject
    self.from = data.from
    self.sender = data.sender
    self.reply_to = data.reply_to
    self.to = data.to
    self.cc = data.cc
    self.bcc = data.bcc
    self.in_reply_to = data.in_reply_to
    self.references = data.references

    return self
end

-- 检查标志
function Message:has_flag(flag)
    flag = flag:lower()
    for _, f in ipairs(self.flags) do
        if f:lower() == flag or f:lower() == "\\" .. flag then
            return true
        end
    end
    return false
end

function Message:is_seen()
    return self:has_flag("seen")
end

function Message:is_answered()
    return self:has_flag("answered")
end

function Message:is_flagged()
    return self:has_flag("flagged")
end

function Message:is_deleted()
    return self:has_flag("deleted")
end

function Message:is_draft()
    return self:has_flag("draft")
end

function Message:is_recent()
    return self:has_flag("recent")
end

-- 添加标志
function Message:add_flags(flags)
    if not self.client or self.sequence_number == 0 then
        return false, "No client or message not saved"
    end

    local flag_list = type(flags) == "table" and flags or { flags }

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("UID STORE", {
        self.uid,
        "+FLAGS",
        "(" .. table.concat(flag_list, " ") .. ")"
    })

    local ok, err = self.client:send_command(cmd)

    if ok then
        for _, flag in ipairs(flag_list) do
            table.insert(self.flags, flag)
        end
    end

    return ok, err
end

-- 移除标志
function Message:remove_flags(flags)
    if not self.client or self.sequence_number == 0 then
        return false, "No client or message not saved"
    end

    local flag_list = type(flags) == "table" and flags or { flags }

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("UID STORE", {
        self.uid,
        "-FLAGS",
        "(" .. table.concat(flag_list, " ") .. ")"
    })

    local ok, err = self.client:send_command(cmd)

    if ok then
        local new_flags = {}
        for _, f in ipairs(self.flags) do
            local should_remove = false
            for _, remove_flag in ipairs(flag_list) do
                if f:lower() == remove_flag:lower() then
                    should_remove = true
                    break
                end
            end
            if not should_remove then
                table.insert(new_flags, f)
            end
        end
        self.flags = new_flags
    end

    return ok, err
end

-- 设置标志
function Message:set_flags(flags)
    if not self.client or self.sequence_number == 0 then
        return false, "No client or message not saved"
    end

    local flag_list = type(flags) == "table" and flags or { flags }

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("UID STORE", {
        self.uid,
        "FLAGS",
        "(" .. table.concat(flag_list, " ") .. ")"
    })

    local ok, err = self.client:send_command(cmd)

    if ok then
        self.flags = flag_list
    end

    return ok, err
end

-- 标记为已读
function Message:mark_seen()
    return self:add_flags(FLAG.SEEN)
end

-- 标记为未读
function Message:mark_unseen()
    return self:remove_flags(FLAG.SEEN)
end

-- 标记为已删除
function Message:delete()
    return self:add_flags(FLAG.DELETED)
end

-- 取消删除
function Message:undelete()
    return self:remove_flags(FLAG.DELETED)
end

-- 获取内容
function Message:fetch(options)
    options = options or {}

    if not self.client then
        return nil, "No client"
    end

    local items = {}

    if options.body then
        if options.body_section then
            table.insert(items, "BODY[" .. options.body_section .. "]")
        else
            table.insert(items, "BODY[]")
        end
    end

    if options.headers then
        if type(options.headers) == "table" then
            table.insert(items, "BODY[HEADER.FIELDS (" .. table.concat(options.headers, " ") .. ")]")
        else
            table.insert(items, "BODY[HEADER]")
        end
    end

    if options.flags then
        table.insert(items, "FLAGS")
    end

    if options.uid then
        table.insert(items, "UID")
    end

    if options.envelope then
        table.insert(items, "ENVELOPE")
    end

    if options.body_structure then
        table.insert(items, "BODYSTRUCTURE")
    end

    if options.internal_date then
        table.insert(items, "INTERNALDATE")
    end

    if options.size then
        table.insert(items, "RFC822.SIZE")
    end

    if options.mod_seq then
        table.insert(items, "MODSEQ")
    end

    -- 如果没有指定任何项目，默认获取 UID
    if #items == 0 then
        table.insert(items, "UID")
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("UID FETCH", {
        tostring(self.uid),
        "(" .. table.concat(items, " ") .. ")"
    })

    local ok, response = self.client:send_command(cmd)

    if ok then
        return self:_parse_fetch_response(response, options)
    end

    return nil, response
end

function Message:_parse_fetch_response(response, options)
    -- 简化的响应解析
    -- 实际实现需要更复杂的解析逻辑

    if options.body then
        -- 提取 body
        local body = response:match("%*%s+%d+%s+FETCH%s+BODY%[%[?([^%]%]]*)%]?")
        if body then
            self.body = body
        end
    end

    if options.headers then
        -- 提取 headers
        local headers = response:match("BODY%[HEADER%(FIELDS%([^%)]+%)%)%]\s*\r?\n?\r?\n?([^\r\n]+)")
        if headers then
            self:_parse_headers(headers)
        end
    end

    return self
end

-- 解析头部
function Message:_parse_headers(header_text)
    self.headers = {}

    for line in header_text:gmatch("[^\r\n]+") do
        local key, value = line:match("^([^:]+):%s*(.+)")
        if key then
            key = key:lower()
            key = key:gsub("%s+", "-")

            if self.headers[key] then
                -- 多个相同头部，转换为数组
                if type(self.headers[key]) == "string" then
                    self.headers[key] = { self.headers[key] }
                end
                table.insert(self.headers[key], value)
            else
                self.headers[key] = value
            end
        end
    end
end

-- 获取头部值
function Message:get_header(name)
    name = name:lower()
    return self.headers[name]
end

-- 获取 MIME 部分
function Message:get_part(part_number)
    if not self.client then
        return nil, "No client"
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("UID FETCH", {
        tostring(self.uid),
        "BODY[" .. part_number .. "]"
    })

    local ok, response = self.client:send_command(cmd)

    if ok then
        local part = response:match("BODY%[" .. part_number .. "%]%s*\r?\n?\r?\n?([^\r\n]+)")
        return part
    end

    return nil, response
end

-- 获取文本内容
function Message:get_text()
    return self:get_part("TEXT")
end

-- 获取纯文本内容
function Message:get_plain_text()
    -- 先尝试 text/plain 部分
    local text = self:get_part("1.TEXT")

    if not text then
        -- 如果没有 multipart，尝试整个 body
        text = self:get_part("TEXT")
    end

    return text
end

-- 获取 HTML 内容
function Message:get_html()
    return self:get_part("2.TEXT")
end

-- 复制到文件夹
function Message:copy_to(target_folder)
    if not self.client then
        return false, "No client"
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("UID COPY", {
        tostring(self.uid),
        target_folder
    })

    return self.client:send_command(cmd)
end

-- 移动到文件夹
function Message:move_to(target_folder)
    local ok, err = self:copy_to(target_folder)

    if ok then
        return self:delete()
    end

    return false, err
end

-- 获取摘要
function Message:get_summary()
    return {
        uid = self.uid,
        subject = self.subject or "(No Subject)",
        from = self:format_address(self.from),
        to = self:format_address(self.to),
        date = self.date,
        seen = self:is_seen(),
        flagged = self:is_flagged(),
        answered = self:is_answered(),
        deleted = self:is_deleted(),
        draft = self:is_draft(),
    }
end

-- 格式化地址
function Message:format_address(addr)
    if not addr then
        return ""
    end

    if type(addr) == "table" then
        local parts = {}
        for _, a in ipairs(addr) do
            table.insert(parts, a.name or a.mailbox or a)
        end
        return table.concat(parts, ", ")
    end

    return tostring(addr)
end

-- 转为字符串
function Message:__tostring()
    return string.format("Message(uid=%d, subject=%s)", self.uid, self.subject or "(none)")
end

Message.FLAG = FLAG

return Message
