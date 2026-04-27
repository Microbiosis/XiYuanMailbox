--[[
    IMAP Commands Module
    IMAP命令模块

    Defines IMAP command constants and utilities
    定义IMAP命令常量和工具函数

    @module xiyuan.lib.protocol.imap.commands
]]
local _M = {}
--============================================
-- IMAP Commands
--============================================
_M.Commands = {
    -- Connection State
    CAPABILITY = "CAPABILITY",
    NOOP = "NOOP",
    LOGOUT = "LOGOUT",

    -- Authentication State
    AUTHENTICATE = "AUTHENTICATE",
    LOGIN = "LOGIN",

    -- Authenticated State
    SELECT = "SELECT",
    EXAMINE = "EXAMINE",
    CREATE = "CREATE",
    DELETE = "DELETE",
    RENAME = "RENAME",
    SUBSCRIBE = "SUBSCRIBE",
    UNSUBSCRIBE = "UNSUBSCRIBE",
    LIST = "LIST",
    LSUB = "LSUB",
    STATUS = "STATUS",
    APPEND = "APPEND",

    -- Selected State
    CHECK = "CHECK",
    CLOSE = "CLOSE",
    EXPUNGE = "EXPUNGE",
    SEARCH = "SEARCH",
    FETCH = "FETCH",
    PARTIAL = "PARTIAL",
    STORE = "STORE",
    COPY = "COPY",
    UID = "UID",

    -- Extensions
    ID = "ID",
    STARTTLS = "STARTTLS",
    MOVE = "MOVE",
    THREAD = "THREAD",
    SORT = "SORT",
    GETQUOTAROOT = "GETQUOTAROOT",
    SETACL = "SETACL",
    DELETEACL = "DELETEACL",
    GETACL = "GETACL",
    LISTRIGHTS = "LISTRIGHTS",
    MYRIGHTS = "MYRIGHTS"
}
--============================================
-- Fetch Items
--============================================
_M.FetchItems = {
    ALL = "ALL",
    FAST = "FAST",
    FULL = "FULL",
    BODY = "BODY",
    BODY_PEEK = "BODY.PEEK",
    BODYSTRUCTURE = "BODYSTRUCTURE",
    ENVELOPE = "ENVELOPE",
    FLAGS = "FLAGS",
    INTERNALDATE = "INTERNALDATE",
    RFC822 = "RFC822",
    RFC822_HEADER = "RFC822.HEADER",
    RFC822_SIZE = "RFC822.SIZE",
    RFC822_TEXT = "RFC822.TEXT",
    UID = "UID",
    MODSEQ = "MODSEQ"
}
--============================================
-- Search Keys
--============================================
_M.SearchKeys = {
    ALL = "ALL",
    ANSWERED = "ANSWERED",
    BCC = "BCC",
    BEFORE = "BEFORE",
    BODY = "BODY",
    CC = "CC",
    DELETED = "DELETED",
    DRAFT = "DRAFT",
    FLAGGED = "FLAGGED",
    FROM = "FROM",
    HEADER = "HEADER",
    KEYWORD = "KEYWORD",
    LARGER = "LARGER",
    NEW = "NEW",
    NOT = "NOT",
    OLD = "OLD",
    ON = "ON",
    OR = "OR",
    RECENT = "RECENT",
    SEEN = "SEEN",
    SENTBEFORE = "SENTBEFORE",
    SENTON = "SENTON",
    SENTSINCE = "SENTSINCE",
    SINCE = "SINCE",
    SMALLER = "SMALLER",
    SUBJECT = "SUBJECT",
    TEXT = "TEXT",
    TO = "TO",
    UID = "UID",
    UNANSWERED = "UNANSWERED",
    UNDELETED = "UNDELETED",
    UNDRAFT = "UNDRAFT",
    UNFLAGGED = "UNFLAGGED",
    UNKEYWORD = "UNKEYWORD",
    UNSEEN = "UNSEEN"
}
--============================================
-- Message Flags
--============================================
_M.Flags = {
    SEEN = "\\Seen",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft",
    RECENT = "\\Recent"
}
_M.FlagActions = {
    SET = "set",
    ADD = "add",
    REMOVE = "remove"
}
--============================================
-- Special Folders
--============================================
_M.SpecialFolders = {
    INBOX = "INBOX",
    SENT = "Sent",
    DRAFTS = "Drafts",
    TRASH = "Trash",
    SPAM = "Spam",
    ARCHIVE = "Archive",
    STARRED = "Starred",
    IMPORTANT = "Important",
    ALL_MAIL = "[Gmail]/All Mail",
    SENT_MAIL = "[Gmail]/Sent Mail",
    DRAFT_MAIL = "[Gmail]/Drafts",
    TRASH_MAIL = "[Gmail]/Trash",
    SPAM_MAIL = "[Gmail]/Spam"
}
--============================================
-- Command Builders
--============================================
--- Build LOGIN command
---@param username string Username
---@param password string Password
---@return string Command
function _M.login(username, password)
    return string.format('LOGIN "%s" "%s"', username:gsub('"', '\\"'), password:gsub('"', '\\"'))
end
--- Build SELECT command
---@param mailbox string Mailbox name
---@return string Command
function _M.select(mailbox)
    return 'SELECT "' .. mailbox:gsub('"', '\\"') .. '"'
end
--- Build EXAMINE command
---@param mailbox string Mailbox name
---@return string Command
function _M.examine(mailbox)
    return 'EXAMINE "' .. mailbox:gsub('"', '\\"') .. '"'
end
--- Build LIST command
---@param reference string Reference
---@param pattern string Pattern
---@return string Command
function _M.list(reference, pattern)
    return string.format('LIST "%s" "%s"', reference, pattern)
end
--- Build SEARCH command
---@param criteria table Search criteria
---@param charset string Optional charset
---@return string Command
function _M.search(criteria, charset)
    local cmd = "SEARCH"
    if charset then
        cmd = cmd .. " CHARSET " .. charset
    end
    for _, c in ipairs(criteria) do
        cmd = cmd .. " " .. c
    end
    return cmd
end
--- Build FETCH command
---@param sequence string Sequence numbers or UIDs
---@param items table Items to fetch
---@return string Command
function _M.fetch(sequence, items)
    local items_str = table.concat(items, " ")

    if sequence:sub(1, 3):upper() == "UID" then
        return "UID FETCH " .. sequence:sub(5) .. " " .. items_str
    end

    return "FETCH " .. sequence .. " " .. items_str
end
--- Build STORE command
---@param sequence string Sequence numbers or UIDs
---@param flags table Flags to set
---@param action string Action (set, add, remove)
---@return string Command
function _M.store(sequence, flags, action)
    action = action or "set"
    local action_map = {
        set = "FLAGS",
        add = "+FLAGS",
        remove = "-FLAGS"
    }

    local cmd = action_map[action] or "FLAGS"
    local flags_str = "(" .. table.concat(flags, " ") .. ")"

    if sequence:sub(1, 3):upper() == "UID" then
        return "UID STORE " .. sequence:sub(5) .. " " .. cmd .. " " .. flags_str
    end

    return "STORE " .. sequence .. " " .. cmd .. " " .. flags_str
end
--- Build COPY command
---@param sequence string Sequence numbers or UIDs
---@param mailbox string Destination mailbox
---@return string Command
function _M.copy(sequence, mailbox)
    if sequence:sub(1, 3):upper() == "UID" then
        return "UID COPY " .. sequence:sub(5) .. ' "' .. mailbox:gsub('"', '\\"') .. '"'
    end

    return 'COPY ' .. sequence .. ' "' .. mailbox:gsub('"', '\\"') .. '"'
end
--- Build MOVE command
---@param sequence string Sequence numbers or UIDs
---@param mailbox string Destination mailbox
---@return string Command
function _M.move(sequence, mailbox)
    if sequence:sub(1, 3):upper() == "UID" then
        return "UID MOVE " .. sequence:sub(5) .. ' "' .. mailbox:gsub('"', '\\"') .. '"'
    end

    return 'MOVE ' .. sequence .. ' "' .. mailbox:gsub('"', '\\"') .. '"'
end
--- Build APPEND command
---@param mailbox string Mailbox name
---@param message string Message content
---@param flags table Optional flags
---@param datetime string Optional datetime
---@return string Command
function _M.append(mailbox, message, flags, datetime)
    local cmd = 'APPEND "' .. mailbox:gsub('"', '\\"') .. '"'

    if flags then
        cmd = cmd .. " (" .. table.concat(flags, " ") .. ")"
    end

    if datetime then
        cmd = cmd .. ' "' .. datetime .. '"'
    end

    cmd = cmd .. " {" .. #message .. "}"

    return cmd
end
--- Build STATUS command
---@param mailbox string Mailbox name
---@param items table Status items
---@return string Command
function _M.status(mailbox, items)
    local items_str = table.concat(items, " ")
    return string.format('STATUS "%s" (%s)', mailbox:gsub('"', '\\"'), items_str)
end
--- Build CREATE command
---@param mailbox string Mailbox name
---@return string Command
function _M.create(mailbox)
    return 'CREATE "' .. mailbox:gsub('"', '\\"') .. '"'
end
--- Build DELETE command
---@param mailbox string Mailbox name
---@return string Command
function _M.delete(mailbox)
    return 'DELETE "' .. mailbox:gsub('"', '\\"') .. '"'
end
--- Build RENAME command
---@param old_mailbox string Old mailbox name
---@param new_mailbox string New mailbox name
---@return string Command
function _M.rename(old_mailbox, new_mailbox)
    return string.format('RENAME "%s" "%s"',
        old_mailbox:gsub('"', '\\"'),
        new_mailbox:gsub('"', '\\"')
    )
end
--- Build ID command
---@param info table Client identification info
---@return string Command
function _M.id(info)
    local parts = {}
    for k, v in pairs(info) do
        table.insert(parts, '"' .. k .. '" "' .. v:gsub('"', '\\"') .. '"')
    end
    return "ID (" .. table.concat(parts, " ") .. ")"
end
--============================================
-- Utility Functions
--============================================
--- Quoting rules for atoms
---@param s string String to quote
---@return string Quoted string
function _M.quote(s)
    if s:match("^[%w%-%_]+$") then
        return s
    end
    return '"' .. s:gsub('"', '\\"') .. '"'
end
--- Parse mailbox name for special characters
---@param mailbox string Mailbox name
---@return string Parsed mailbox
function _M.parse_mailbox(mailbox)
    -- Handle UTF-7 modified encoding for international mailbox names
    -- This is a simplified version
    return mailbox:gsub("&", "&-"):gsub(",", "&,")
end
--- Unparse mailbox name
---@param mailbox string Encoded mailbox name
---@return string Decoded mailbox
function _M.unparse_mailbox(mailbox)
    -- Handle UTF-7 modified decoding
    return mailbox:gsub("&-", "&"):gsub("&,-", ",")
end
--- Convert sequence to range format
---@param sequence table Array of sequence numbers
---@return string Sequence range string
function _M.sequence_to_range(sequence)
    if #sequence == 0 then
        return "*"
    end

    table.sort(sequence)
    local ranges = {}
    local start = sequence[1]
    local last = sequence[1]

    for i = 2, #sequence do
        if sequence[i] == last + 1 then
            last = sequence[i]
        else
            if start == last then
                table.insert(ranges, tostring(start))
            else
                table.insert(ranges, start .. ":" .. last)
            end
            start = sequence[i]
            last = sequence[i]
        end
    end

    if start == last then
        table.insert(ranges, tostring(start))
    else
        table.insert(ranges, start .. ":" .. last)
    end

    return table.concat(ranges, ",")
end
_M._VERSION = "1.0.0"
return _M
