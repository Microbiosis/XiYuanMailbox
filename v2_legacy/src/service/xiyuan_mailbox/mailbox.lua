---
--- 汐源邮箱邮箱服务 - 邮箱主类
--- 邮件的收发、管理、同步等核心功能
---

local xiyuan_mailbox_service = {}
local _M = xiyuan_mailbox_service

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Mailbox Service"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_imap = require("protocol.xiyuan_imap")
local xiyuan_smtp = require("protocol.xiyuan_smtp")
local xiyuan_maildir = require("storage.xiyuan_maildir")
local xiyuan_message = require("service.xiyuan_mailbox.message")
local xiyuan_folder = require("service.xiyuan_mailbox.folder")
local xiyuan_account = require("service.xiyuan_account")
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_log = require("xiyuan.xiyuan_log")
local xiyuan_cache = require("storage.xiyuan_cache")

-- ============================================
-- 邮箱状态
-- ============================================

_M.MAILBOX_STATUS = {
    DISCONNECTED = "disconnected",
    CONNECTING = "connecting",
    CONNECTED = "connected",
    AUTHENTICATED = "authenticated",
    ERROR = "error",
}

-- ============================================
-- 邮箱客户端类
-- ============================================

local MailboxClient = {}
MailboxClient.__index = MailboxClient

--- 创建邮箱客户端
function _M.create_client(account_id)
    local self = setmetatable({}, MailboxClient)

    self.account_id = account_id
    self.account = nil
    self.status = _M.MAILBOX_STATUS.DISCONNECTED
    self._imap = nil
    self._smtp = nil
    self._log = xiyuan_log.get_logger("mailbox")
    self._cache = nil

    -- 事件处理
    self._handlers = {}

    return self
end

--- 初始化
function MailboxClient:initialize()
    -- 加载账户
    self.account = xiyuan_account.get_account(self.account_id)
    if not self.account then
        return false, "Account not found"
    end

    -- 创建 IMAP 客户端
    self._imap = xiyuan_imap.create_client({
        host = self.account.imap_host,
        port = self.account.imap_port or 993,
        ssl = self.account.imap_ssl == 1,
        username = self.account.username,
        timeout = 30,
    })

    -- 创建 SMTP 客户端
    self._smtp = xiyuan_smtp.create_client({
        host = self.account.smtp_host,
        port = self.account.smtp_port or 465,
        ssl = self.account.smtp_ssl == 1,
        username = self.account.username,
        timeout = 30,
    })

    -- 缓存
    self._cache = xiyuan_cache.create_mail_cache()

    return true
end

-- ============================================
-- 连接管理
-- ============================================

--- 连接 IMAP
function MailboxClient:connect()
    if self.status == _M.MAILBOX_STATUS.CONNECTED or
       self.status == _M.MAILBOX_STATUS.AUTHENTICATED then
        return true
    end

    self.status = _M.MAILBOX_STATUS.CONNECTING
    self._log:info("Connecting to IMAP: " .. self.account.imap_host)

    -- 连接
    local ok, err = self._imap:connect()
    if not ok then
        self.status = _M.MAILBOX_STATUS.ERROR
        return false, "Failed to connect: " .. (err or "unknown")
    end

    -- 认证
    local auth_ok, auth_err = self:_authenticate()
    if not auth_ok then
        self._imap:disconnect()
        self.status = _M.MAILBOX_STATUS.ERROR
        return false, "Failed to authenticate: " .. (auth_err or "unknown")
    end

    self.status = _M.MAILBOX_STATUS.AUTHENTICATED
    self._log:info("Connected and authenticated")

    -- 触发事件
    xiyuan_event.emit("mailbox:connected", {
        account_id = self.account_id,
    })

    return true
end

--- 认证
function MailboxClient:_authenticate()
    local auth_type = self.account.auth_type or "password"

    if auth_type == "oauth2" then
        local dao = xiyuan_account.create_service():_get_dao()
        local token = dao:get_token(self.account_id)
        if token then
            return self._imap:authenticate_oauth2(token.access_token)
        end
        return false, "No OAuth token"
    else
        -- 获取密码
        local dao = xiyuan_account.create_service():_get_dao()
        local account = dao:get_by_id(self.account_id)
        if not account then
            return false, "Account not found"
        end

        -- 密码已加密存储，需要解密
        -- 这里简化处理，实际应该用安全的方式
        return self._imap:authenticate_login(
            self.account.username,
            account.password_encrypted  -- 实际应该解密
        )
    end
end

--- 断开连接
function MailboxClient:disconnect()
    if self._imap then
        self._imap:disconnect()
    end

    self.status = _M.MAILBOX_STATUS.DISCONNECTED
    self._log:info("Disconnected")

    xiyuan_event.emit("mailbox:disconnected", {
        account_id = self.account_id,
    })

    return true
end

--- 确保连接
function MailboxClient:ensure_connected()
    if self.status ~= _M.MAILBOX_STATUS.AUTHENTICATED then
        return self:connect()
    end
    return true
end

-- ============================================
-- 文件夹操作
-- ============================================

--- 获取文件夹列表
function MailboxClient:list_folders()
    local ok = self:ensure_connected()
    if not ok then
        return nil, ok
    end

    return self._imap:list_mailboxes("")
end

--- 选择文件夹
function MailboxClient:select_folder(folder)
    local ok = self:ensure_connected()
    if not ok then
        return nil, ok
    end

    return self._imap:select(folder)
end

--- 创建文件夹
function MailboxClient:create_folder(folder)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    return self._imap:create_mailbox(folder)
end

--- 删除文件夹
function MailboxClient:delete_folder(folder)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    return self._imap:delete_mailbox(folder)
end

--- 重命名文件夹
function MailboxClient:rename_folder(old_name, new_name)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    return self._imap:rename_mailbox(old_name, new_name)
end

--- 获取文件夹状态
function MailboxClient:get_folder_status(folder)
    local ok = self:ensure_connected()
    if not ok then
        return nil, ok
    end

    return self._imap:status(folder, {
        messages = true,
        recent = true,
        uidnext = true,
        uidvalidity = true,
        unseen = true,
    })
end

-- ============================================
-- 邮件操作
-- ============================================

--- 获取邮件列表
function MailboxClient:list_messages(folder, options)
    options = options or {}

    local ok = self:ensure_connected()
    if not ok then
        return nil, ok
    end

    -- 选择文件夹
    local select_ok, select_err = self._imap:select(folder)
    if not select_ok then
        return nil, select_err
    end

    -- 搜索或获取全部
    local uids
    if options.search then
        uids = self:search(options.search, options.charset)
    else
        local exists = self._imap._selected_mailbox
        if not exists then
            return {}, nil
        end
        uids = self._imap:search("ALL")
    end

    if not uids or #uids == 0 then
        return {}, nil
    end

    -- 分页
    local page = options.page or 1
    local per_page = options.per_page or 50
    local offset = (page - 1) * per_page

    local page_uids = {}
    for i = offset + 1, math.min(offset + per_page, #uids) do
        table.insert(page_uids, uids[i])
    end

    -- 获取邮件摘要
    local messages = {}
    for _, uid in ipairs(page_uids) do
        local summary = self:get_message_summary(uid)
        if summary then
            table.insert(messages, summary)
        end
    end

    return {
        messages = messages,
        total = #uids,
        page = page,
        per_page = per_page,
    }
end

--- 获取邮件摘要
function MailboxClient:get_message_summary(uid)
    -- 检查缓存
    local cache_key = "msg_summary:" .. self.account_id .. ":" .. uid
    local cached = self._cache:get(cache_key)
    if cached then
        return cached
    end

    local ok = self:ensure_connected()
    if not ok then
        return nil
    end

    -- 获取基本字段
    local fields = {
        "ENVELOPE",
        "FLAGS",
        "UID",
        "INTERNALDATE",
        "RFC822.SIZE",
    }

    local response, err = self._imap:fetch(uid, fields)
    if not response then
        return nil, err
    end

    local data = response[uid]
    if not data then
        return nil
    end

    local summary = {
        uid = uid,
        subject = data.envelope and data.envelope.subject or "(No Subject)",
        from = data.envelope and data.envelope.from,
        to = data.envelope and data.envelope.to,
        date = data.envelope and data.envelope.date,
        flags = data.flags or {},
        size = data["rfc822.size"] or 0,
        seen = self:_has_flag(data.flags, "\\Seen"),
        answered = self:_has_flag(data.flags, "\\Answered"),
        flagged = self:_has_flag(data.flags, "\\Flagged"),
        deleted = self:_has_flag(data.flags, "\\Deleted"),
        draft = self:_has_flag(data.flags, "\\Draft"),
    }

    -- 缓存
    self._cache:set(cache_key, summary, 300)  -- 5 分钟

    return summary
end

--- 检查标志
function MailboxClient:_has_flag(flags, flag)
    if not flags then return false end
    for _, f in ipairs(flags) do
        if f == flag then
            return true
        end
    end
    return false
end

--- 获取邮件全文
function MailboxClient:get_message(uid)
    -- 检查缓存
    local cache_key = "msg:" .. self.account_id .. ":" .. uid
    local cached = self._cache:get(cache_key)
    if cached then
        return cached
    end

    local ok = self:ensure_connected()
    if not ok then
        return nil, ok
    end

    local response, err = self._imap:fetch(uid, {"BODY[]"})
    if not response then
        return nil, err
    end

    local data = response[uid]
    if not data then
        return nil, "Message not found"
    end

    local message = {
        uid = uid,
        raw = data["body[]"],
        size = #data["body[]"],
    }

    -- 缓存
    self._cache:set(cache_key, message, 600)  -- 10 分钟

    return message
end

--- 标记已读
function MailboxClient:mark_read(uid)
    return self:_set_flags(uid, {"\\Seen"})
end

--- 标记未读
function MailboxClient:mark_unread(uid)
    return self:_remove_flags(uid, {"\\Seen"})
end

--- 标记旗帜
function MailboxClient:mark_flagged(uid, flagged)
    if flagged then
        return self:_add_flags(uid, {"\\Flagged"})
    else
        return self:_remove_flags(uid, {"\\Flagged"})
    end
end

--- 移动到文件夹
function MailboxClient:move_message(uid, target_folder)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    -- 尝试 MOVE 命令（RFC 6851）
    local ok, err = self._imap:move(uid, target_folder)
    if ok then
        -- 清除缓存
        self._cache:delete("msg:" .. self.account_id .. ":" .. uid)
        self._cache:delete("msg_summary:" .. self.account_id .. ":" .. uid)
        return true
    end

    -- 回退到 COPY + STORE +DELETED
    ok, err = self._imap:copy(uid, target_folder)
    if not ok then
        return false, "Failed to copy: " .. (err or "unknown")
    end

    return self:_add_flags(uid, {"\\Deleted"})
end

--- 删除邮件
function MailboxClient:delete_message(uid)
    return self:_add_flags(uid, {"\\Deleted"})
end

--- 永久删除
function MailboxClient:expunge_message(uid)
    local ok = self:delete_message(uid)
    if ok then
        return self:expunge()
    end
    return ok
end

--- 永久删除（执行）
function MailboxClient:expunge()
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    return self._imap:expunge()
end

--- 设置标志
function MailboxClient:_set_flags(uid, flags)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    local ok, err = self._imap:store(uid, "FLAGS", flags)
    if ok then
        self._cache:delete("msg_summary:" .. self.account_id .. ":" .. uid)
    end
    return ok, err
end

--- 添加标志
function MailboxClient:_add_flags(uid, flags)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    local ok, err = self._imap:store(uid, "+FLAGS", flags)
    if ok then
        self._cache:delete("msg_summary:" .. self.account_id .. ":" .. uid)
    end
    return ok, err
end

--- 移除标志
function MailboxClient:_remove_flags(uid, flags)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    local ok, err = self._imap:store(uid, "-FLAGS", flags)
    if ok then
        self._cache:delete("msg_summary:" .. self.account_id .. ":" .. uid)
    end
    return ok, err
end

-- ============================================
-- 搜索
-- ============================================

--- 搜索邮件
function MailboxClient:search(criteria, charset)
    local ok = self:ensure_connected()
    if not ok then
        return nil, ok
    end

    return self._imap:search(criteria, charset)
end

--- 按日期搜索
function MailboxClient:search_by_date(since, before)
    local criteria = {}

    if since then
        table.insert(criteria, "SINCE " .. since)
    end

    if before then
        table.insert(criteria, "BEFORE " .. before)
    end

    return self:search(table.concat(criteria, " "))
end

--- 搜索未读
function MailboxClient:search_unread()
    return self:search("UNSEEN")
end

--- 搜索旗帜
function MailboxClient:search_flagged()
    return self:search("FLAGGED")
end

-- ============================================
-- 发送邮件
-- ============================================

--- 发送邮件
function MailboxClient:send_message(message)
    -- 连接到 SMTP
    self._log:info("Connecting to SMTP: " .. self.account.smtp_host)

    local ok, err = self._smtp:connect()
    if not ok then
        return false, "Failed to connect to SMTP: " .. (err or "unknown")
    end

    -- 认证
    local auth_type = self.account.auth_type or "password"
    if auth_type == "oauth2" then
        local dao = xiyuan_account.create_service():_get_dao()
        local token = dao:get_token(self.account_id)
        if token then
            ok, err = self._smtp:authenticate_oauth2(token.access_token)
        else
            ok, err = false, "No OAuth token"
        end
    else
        local dao = xiyuan_account.create_service():_get_dao()
        local account = dao:get_by_id(self.account_id)
        if account then
            ok, err = self._smtp:authenticate_login(
                self.account.username,
                account.password_encrypted
            )
        end
    end

    if not ok then
        self._smtp:disconnect()
        return false, "Failed to authenticate with SMTP: " .. (err or "unknown")
    end

    -- 发送
    ok, err = self._smtp:send(message)
    self._smtp:disconnect()

    if not ok then
        return false, "Failed to send: " .. (err or "unknown")
    end

    self._log:info("Message sent successfully")

    -- 如果配置了发送后同步到已发送
    -- 可以在这里处理

    return true
end

-- ============================================
-- 草稿
-- ============================================

--- 保存草稿
function MailboxClient:save_draft(message)
    -- 保存到草稿箱
    local ok, err = self:deliver_to_folder(message, "[Gmail]/Drafts")
    if not ok then
        -- 尝试普通 Drafts
        ok, err = self:deliver_to_folder(message, "Drafts")
    end
    return ok, err
end

--- 递送到文件夹
function MailboxClient:deliver_to_folder(message, folder)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    -- 构建 MIME
    local mime_builder = require("xiyuan.xiyuan_mime.builder")
    local raw_message = mime_builder.build_message(message)

    -- APPEND 到指定文件夹
    return self._imap:append(folder, raw_message)
end

-- ============================================
-- IDLE
-- ============================================

--- 开始 IDLE
function MailboxClient:idle_start(folder, callback)
    local ok = self:ensure_connected()
    if not ok then
        return false, ok
    end

    -- 选择文件夹
    ok, err = self._imap:select(folder)
    if not ok then
        return false, err
    end

    -- 启动 IDLE
    return self._imap:idle_start(callback)
end

--- 停止 IDLE
function MailboxClient:idle_stop()
    if self._imap then
        return self._imap:idle_stop()
    end
    return true
end

-- ============================================
-- 缓存管理
-- ============================================

--- 清除缓存
function MailboxClient:clear_cache()
    if self._cache then
        self._cache:clear()
    end
end

--- 获取缓存统计
function MailboxClient:get_cache_stats()
    if self._cache then
        return self._cache:get_stats()
    end
    return {}
end

-- ============================================
-- 事件处理
-- ============================================

--- 注册事件处理器
function MailboxClient:on(event, handler)
    if not self._handlers[event] then
        self._handlers[event] = {}
    end
    table.insert(self._handlers[event], handler)
end

--- 触发事件
function MailboxClient:_emit(event, data)
    local handlers = self._handlers[event]
    if handlers then
        for _, handler in ipairs(handlers) do
            handler(data)
        end
    end
end

return _M
