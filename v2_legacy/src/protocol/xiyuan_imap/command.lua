---
--- IMAP 命令封装
--- 汐源邮箱协议服务层 - IMAP 命令定义
---

local xiyuan = require("xiyuan")
local xiyuan_string = require("xiyuan.xiyuan_utils").string

local xiyuan_imap_command = {}
local xiyuan_imap_command_mt = { __name = "xiyuan_imap_command" }

--- 创建命令对象
local function new_command(tag, name, args)
    local cmd = {
        tag = tag or xiyuan_string.random_tag(),
        name = name,
        command = name,  -- 别名
        args = args or {},
        sent = false,
        response = nil
    }
    return setmetatable(cmd, xiyuan_imap_command_mt)
end

--- 生成 IMAP 命令字符串
local function format_args(args)
    if type(args) == "string" then
        return args
    elseif type(args) == "table" then
        local parts = {}
        for _, arg in ipairs(args) do
            if type(arg) == "string" then
                -- 处理包含特殊字符的字符串
                if arg:match("[%(%)%{%}% % %[%]\"\\]") or arg:match("^%d+$") then
                    table.insert(parts, xiyuan_string.quote_imap(arg))
                else
                    table.insert(parts, arg)
                end
            elseif type(arg) == "number" then
                table.insert(parts, tostring(arg))
            elseif arg == nil then
                -- 跳过 nil
            else
                table.insert(parts, tostring(arg))
            end
        end
        return table.concat(parts, " ")
    end
    return ""
end

--- 命令转字符串
function xiyuan_imap_command:__tostring()
    local cmd_str = self.tag .. " " .. self.name
    if next(self.args) then
        cmd_str = cmd_str .. " " .. format_args(self.args)
    end
    return cmd_str
end

--- 标记命令已发送
function xiyuan_imap_command:mark_sent(response)
    self.sent = true
    self.response = response
end

--- 检查命令是否成功
function xiyuan_imap_command:is_ok()
    return self.response and self.response.tagged and self.response.tagged.ok
end

--- 获取错误信息
function xiyuan_imap_command:get_error()
    if self.response and self.response.tagged then
        return self.response.tagged.message or self.response.tagged.response_text
    end
    return nil
end

-- ============================================
-- IMAP 命令工厂
-- ============================================

--- 连接到服务器
local function cmd_capability()
    return new_command(nil, "CAPABILITY")
end

--- 登录认证
local function cmd_login(username, password)
    return new_command(nil, "LOGIN", {
        xiyuan_string.quote_imap(username),
        xiyuan_string.quote_imap(password)
    })
end

--- OAuth2 认证
local function cmd_authenticate(mechanism, initial_response)
    local args = { mechanism }
    if initial_response then
        table.insert(args, "{" .. #initial_response .. "}")
    end
    return new_command(nil, "AUTHENTICATE", args), initial_response
end

--- 选择邮箱
local function cmd_select(mailbox)
    return new_command(nil, "SELECT", { xiyuan_string.quote_imap(mailbox) })
end

--- 只读选择
local function cmd_examine(mailbox)
    return new_command(nil, "EXAMINE", { xiyuan_string.quote_imap(mailbox) })
end

--- 创建邮箱
local function cmd_create(mailbox)
    return new_command(nil, "CREATE", { xiyuan_string.quote_imap(mailbox) })
end

--- 删除邮箱
local function cmd_delete(mailbox)
    return new_command(nil, "DELETE", { xiyuan_string.quote_imap(mailbox) })
end

--- 重命名邮箱
local function cmd_rename(old_name, new_name)
    return new_command(nil, "RENAME", {
        xiyuan_string.quote_imap(old_name),
        xiyuan_string.quote_imap(new_name)
    })
end

--- 订阅邮箱
local function cmd_subscribe(mailbox)
    return new_command(nil, "SUBSCRIBE", { xiyuan_string.quote_imap(mailbox) })
end

--- 取消订阅
local function cmd_unsubscribe(mailbox)
    return new_command(nil, "UNSUBSCRIBE", { xiyuan_string.quote_imap(mailbox) })
end

--- 列出邮箱
local function cmd_list(reference, mailbox)
    return new_command(nil, "LIST", {
        xiyuan_string.quote_imap(reference),
        xiyuan_string.quote_imap(mailbox)
    })
end

--- 列出已订阅邮箱
local function cmd_lsub(reference, mailbox)
    return new_command(nil, "LSUB", {
        xiyuan_string.quote_imap(reference),
        xiyuan_string.quote_imap(mailbox)
    })
end

--- 状态查询
local function cmd_status(mailbox, items)
    return new_command(nil, "STATUS", {
        xiyuan_string.quote_imap(mailbox),
        "(" .. table.concat(items, " ") .. ")"
    })
end

--- 追加邮件
local function cmd_append(mailbox, message, flags, date_time)
    local args = { xiyuan_string.quote_imap(mailbox) }
    if flags and #flags > 0 then
        table.insert(args, "(" .. table.concat(flags, " ") .. ")")
    end
    if date_time then
        table.insert(args, date_time)
    end
    table.insert(args, "{" .. #message .. "}")
    return new_command(nil, "APPEND", args), message
end

--- 获取邮件
local function cmd_fetch(sequence_set, items)
    return new_command(nil, "FETCH", {
        tostring(sequence_set),
        "(" .. table.concat(items, " ") .. ")"
    })
end

--- 存储邮件
local function cmd_store(sequence_set, flags)
    return new_command(nil, "STORE", {
        tostring(sequence_set),
        flags
    })
end

--- 复制邮件
local function cmd_copy(sequence_set, mailbox)
    return new_command(nil, "COPY", {
        tostring(sequence_set),
        xiyuan_string.quote_imap(mailbox)
    })
end

--- 移动邮件 (RFC 6851)
local function cmd_move(sequence_set, mailbox)
    return new_command(nil, "MOVE", {
        tostring(sequence_set),
        xiyuan_string.quote_imap(mailbox)
    })
end

--- 删除邮件
local function cmd_delete_messages(sequence_set)
    return cmd_store(sequence_set, "+FLAGS", { "\\Deleted" })
end

--- 标记为已读
local function cmd_mark_read(sequence_set)
    return cmd_store(sequence_set, "+FLAGS", { "\\Seen" })
end

--- 标记为未读
local function cmd_mark_unread(sequence_set)
    return cmd_store(sequence_set, "-FLAGS", { "\\Seen" })
end

--- 标记为重要
local function cmd_mark_flag(sequence_set, flag)
    return cmd_store(sequence_set, "+FLAGS", { "\\Flagged" })
end

--- 搜索邮件
local function cmd_search(charset, criteria)
    local args = {}
    if charset then
        table.insert(args, "CHARSET")
        table.insert(args, charset)
    end
    for _, c in ipairs(criteria) do
        table.insert(args, c)
    end
    return new_command(nil, "SEARCH", args)
end

--- 线程搜索 (RFC 5256)
local function cmd_thread(algorithm, charset, criteria)
    local args = { algorithm }
    if charset then
        table.insert(args, "CHARSET")
        table.insert(args, charset)
    end
    for _, c in ipairs(criteria) do
        table.insert(args, c)
    end
    return new_command(nil, "THREAD", args)
end

--- IDLE (RFC 2177)
local function cmd_idle()
    return new_command(nil, "IDLE")
end

--- 完成 IDLE
local function cmd_done()
    return "DONE"
end

--- 注销
local function cmd_logout()
    return new_command(nil, "LOGOUT")
end

--- NOOP
local function cmd_noop()
    return new_command(nil, "NOOP")
end

--- 检查点
local function cmd_check()
    return new_command(nil, "CHECK")
end

--- 关闭邮箱
local function cmd_close()
    return new_command(nil, "CLOSE")
end

--- 展开未读计数
local function cmd_unselect()
    return new_command(nil, "UNSELECT")
end

--- 获取命名空间 (RFC 2342)
local function cmd_namespace()
    return new_command(nil, "NAMESPACE")
end

--- 获取配额 (RFC 2087)
local function cmd_getquota(root)
    return new_command(nil, "GETQUOTA", { xiyuan_string.quote_imap(root) })
end

--- 获取配额根 (RFC 2087)
local function cmd_getquotaroot(mailbox)
    return new_command(nil, "GETQUOTAROOT", { xiyuan_string.quote_imap(mailbox) })
end

--- 设置配额 (RFC 2087)
local function cmd_setquota(root, quota)
    local parts = {}
    for k, v in pairs(quota) do
        table.insert(parts, k .. " " .. v)
    end
    return new_command(nil, "SETQUOTA", {
        xiyuan_string.quote_imap(root),
        "(" .. table.concat(parts, " ") .. ")"
    })
end

--- ACL 命令 (RFC 2086/4314)
local function cmd_getacl(mailbox)
    return new_command(nil, "GETACL", { xiyuan_string.quote_imap(mailbox) })
end

local function cmd_myrights(mailbox)
    return new_command(nil, "MYRIGHTS", { xiyuan_string.quote_imap(mailbox) })
end

local function cmd_listrights(mailbox, identifier)
    return new_command(nil, "LISTRIGHTS", {
        xiyuan_string.quote_imap(mailbox),
        xiyuan_string.quote_imap(identifier)
    })
end

local function cmd_setacl(mailbox, identifier, rights)
    return new_command(nil, "SETACL", {
        xiyuan_string.quote_imap(mailbox),
        xiyuan_string.quote_imap(identifier),
        rights
    })
end

local function cmd_deleteacl(mailbox, identifier)
    return new_command(nil, "DELETEACL", {
        xiyuan_string.quote_imap(mailbox),
        xiyuan_string.quote_imap(identifier)
    })
end

-- ============================================
-- 导出接口
-- ============================================

return {
    -- 构造函数
    new = new_command,

    -- 基础命令
    capability = cmd_capability,
    login = cmd_login,
    authenticate = cmd_authenticate,
    logout = cmd_logout,
    noop = cmd_noop,
    check = cmd_check,
    close = cmd_close,
    unselect = cmd_unselect,

    -- 邮箱管理
    select = cmd_select,
    examine = cmd_examine,
    create = cmd_create,
    delete = cmd_delete,
    rename = cmd_rename,
    subscribe = cmd_subscribe,
    unsubscribe = cmd_unsubscribe,
    list = cmd_list,
    lsub = cmd_lsub,
    status = cmd_status,
    namespace = cmd_namespace,

    -- 邮件操作
    fetch = cmd_fetch,
    store = cmd_store,
    copy = cmd_copy,
    move = cmd_move,
    append = cmd_append,

    -- 邮件标记
    delete_messages = cmd_delete_messages,
    mark_read = cmd_mark_read,
    mark_unread = cmd_mark_unread,
    mark_flag = cmd_mark_flag,

    -- 搜索
    search = cmd_search,
    thread = cmd_thread,

    -- IDLE
    idle = cmd_idle,
    done = cmd_done,

    -- 配额
    getquota = cmd_getquota,
    getquotaroot = cmd_getquotaroot,
    setquota = cmd_setquota,

    -- ACL
    getacl = cmd_getacl,
    myrights = cmd_myrights,
    listrights = cmd_listrights,
    setacl = cmd_setacl,
    deleteacl = cmd_deleteacl,
}
