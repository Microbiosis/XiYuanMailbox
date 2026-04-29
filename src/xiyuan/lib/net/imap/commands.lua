--[[
    IMAP Commands Module
    IMAP 命令模块

    Provides IMAP command builders and helpers
    提供 IMAP 命令构建器和辅助函数

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
--[[
    Build NOOP command
    构建 NOOP 命令

    @param tag string Tag / 标签
    @return string Command / 命令
]]
function _M.noop(tag)
    return string.format("%s NOOP\r\n", tag)
end
--[[
    Build LOGIN command
    构建 LOGIN 命令

    @param tag string Tag / 标签
    @param username string Username / 用户名
    @param password string Password / 密码
    @return string Command / 命令
]]
function _M.login(tag, username, password)
    return string.format('%s LOGIN "%s" "%s"\r\n', tag, username, password)
end
--[[
    Build LOGOUT command
    构建 LOGOUT 命令

    @param tag string Tag / 标签
    @return string Command / 命令
]]
function _M.logout(tag)
    return string.format("%s LOGOUT\r\n", tag)
end
--[[
    Build SELECT command
    构建 SELECT 命令

    @param tag string Tag / 标签
    @param mailbox string Mailbox name / 邮箱名称
    @param options table Options / 选项
    @return string Command / 命令
]]
function _M.select(tag, mailbox, options)
    options = options or {}

    if options.readonly then
        return string.format('%s EXAMINE "%s"\r\n', tag, mailbox)
    end
    return string.format('%s SELECT "%s"\r\n', tag, mailbox)
end
--[[
    Build LIST command
    构建 LIST 命令

    @param tag string Tag / 标签
    @param reference string Reference / 引用
    @param mailbox_pattern string Mailbox pattern / 邮箱模式
    @return string Command / 命令
]]
function _M.list(tag, reference, mailbox_pattern)
    return string.format('%s LIST "%s" "%s"\r\n', tag, reference, mailbox_pattern)
end
--[[
    Build LSUB command
    构建 LSUB 命令

    @param tag string Tag / 标签
    @param reference string Reference / 引用
    @param mailbox_pattern string Mailbox pattern / 邮箱模式
    @return string Command / 命令
]]
function _M.lsub(tag, reference, mailbox_pattern)
    return string.format('%s LSUB "%s" "%s"\r\n', tag, reference, mailbox_pattern)
end
--[[
    Build CREATE command
    构建 CREATE 命令

    @param tag string Tag / 标签
    @param mailbox string Mailbox name / 邮箱名称
    @return string Command / 命令
]]
function _M.create(tag, mailbox)
    return string.format('%s CREATE "%s"\r\n', tag, mailbox)
end
--[[
    Build DELETE command
    构建 DELETE 命令

    @param tag string Tag / 标签
    @param mailbox string Mailbox name / 邮箱名称
    @return string Command / 命令
]]
function _M.delete(tag, mailbox)
    return string.format('%s DELETE "%s"\r\n', tag, mailbox)
end
--[[
    Build RENAME command
    构建 RENAME 命令

    @param tag string Tag / 标签
    @param old_mailbox string Old mailbox name / 旧邮箱名称
    @param new_mailbox string New mailbox name / 新邮箱名称
    @return string Command / 命令
]]
function _M.rename(tag, old_mailbox, new_mailbox)
    return string.format('%s RENAME "%s" "%s"\r\n', tag, old_mailbox, new_mailbox)
end
--[[
    Build SUBSCRIBE command
    构建 SUBSCRIBE 命令

    @param tag string Tag / 标签
    @param mailbox string Mailbox name / 邮箱名称
    @return string Command / 命令
]]
function _M.subscribe(tag, mailbox)
    return string.format('%s SUBSCRIBE "%s"\r\n', tag, mailbox)
end
--[[
    Build UNSUBSCRIBE command
    构建 UNSUBSCRIBE 命令

    @param tag string Tag / 标签
    @param mailbox string Mailbox name / 邮箱名称
    @return string Command / 命令
]]
function _M.unsubscribe(tag, mailbox)
    return string.format('%s UNSUBSCRIBE "%s"\r\n', tag, mailbox)
end
--[[
    Build SEARCH command
    构建 SEARCH 命令

    @param tag string Tag / 标签
    @param criteria string|table Search criteria / 搜索条件
    @param charset string Charset (optional) / 字符集
    @return string Command / 命令
]]
function _M.search(tag, criteria, charset)
    local criteria_str
    if type(criteria) == "table" then
        criteria_str = table.concat(criteria, " ")
    else
        criteria_str = criteria
    end

    if charset then
        return string.format('%s SEARCH CHARSET %s %s\r\n', tag, charset, criteria_str)
    end
    return string.format("%s SEARCH %s\r\n", tag, criteria_str)
end
--[[
    Build FETCH command
    构建 FETCH 命令

    @param tag string Tag / 标签
    @param sequence_set string Sequence set / 序列集
    @param items string|table Items to fetch / 要获取的项目
    @return string Command / 命令
]]
function _M.fetch(tag, sequence_set, items)
    local items_str
    if type(items) == "table" then
        items_str = table.concat(items, " ")
    else
        items_str = items
    end
    return string.format("%s FETCH %s %s\r\n", tag, sequence_set, items_str)
end
--[[
    Build STORE command
    构建 STORE 命令

    @param tag string Tag / 标签
    @param sequence_set string Sequence set / 序列集
    @param flags string|table Flags / 标志
    @param action string Action (set, add, remove) / 操作
    @return string Command / 命令
]]
function _M.store(tag, sequence_set, flags, action)
    action = action or "set"
    local action_map = {
        set = "",
        add = "+",
        remove = "-"
    }
    local mod = action_map[action] or ""

    local flags_str
    if type(flags) == "table" then
        flags_str = "(" .. table.concat(flags, " ") .. ")"
    else
        flags_str = flags
    end

    return string.format("%s STORE %s %sFLAGS %s\r\n", tag, sequence_set, mod, flags_str)
end
--[[
    Build COPY command
    构建 COPY 命令

    @param tag string Tag / 标签
    @param sequence_set string Sequence set / 序列集
    @param mailbox string Target mailbox / 目标邮箱
    @return string Command / 命令
]]
function _M.copy(tag, sequence_set, mailbox)
    return string.format('%s COPY %s "%s"\r\n', tag, sequence_set, mailbox)
end
--[[
    Build MOVE command (IMAP4rev2)
    构建 MOVE 命令 (IMAP4rev2)

    @param tag string Tag / 标签
    @param sequence_set string Sequence set / 序列集
    @param mailbox string Target mailbox / 目标邮箱
    @return string Command / 命令
]]
function _M.move(tag, sequence_set, mailbox)
    return string.format('%s MOVE %s "%s"\r\n', tag, sequence_set, mailbox)
end
--[[
    Build EXPUNGE command
    构建 EXPUNGE 命令

    @param tag string Tag / 标签
    @return string Command / 命令
]]
function _M.expunge(tag)
    return string.format("%s EXPUNGE\r\n", tag)
end
--[[
    Build CLOSE command
    构建 CLOSE 命令

    @param tag string Tag / 标签
    @return string Command / 命令
]]
function _M.close(tag)
    return string.format("%s CLOSE\r\n", tag)
end
--[[
    Build ID command (Capability negotiation)
    构建 ID 命令 (能力协商)

    @param tag string Tag / 标签
    @param params table Identification parameters / 标识参数
    @return string Command / 命令
]]
function _M.id(tag, params)
    if not params then
        return string.format("%s ID NIL\r\n", tag)
    end

    local parts = {}
    for k, v in pairs(params) do
        table.insert(parts, string.format('"%s" "%s"', k, v))
    end
    return string.format("%s ID (%s)\r\n", tag, table.concat(parts, " "))
end
--[[
    Build capability command
    构建 capability 命令

    @param tag string Tag / 标签
    @return string Command / 命令
]]
function _M.capability(tag)
    return string.format("%s CAPABILITY\r\n", tag)
end
--[[
    Build starttls command
    构建 starttls 命令

    @param tag string Tag / 标签
    @return string Command / 命令
]]
function _M.starttls(tag)
    return string.format("%s STARTTLS\r\n", tag)
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
