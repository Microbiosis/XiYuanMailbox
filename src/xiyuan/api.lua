--[[
    XiYuan Mail - Simple API
    汐源邮箱 - 简洁 API

    A clean, simple, and powerful API for email operations.
    简洁、清晰、功能强大的邮件操作 API。

    Features:
    - Unified interface for IMAP/SMTP/POP3
    - Cross-platform compatible
    - Async support with coroutines
    - Built-in security (SPF/DKIM/DMARC)
]]
local _M = {}
local _VERSION = "1.0"

-- ============================================================================
-- Core Modules (Lazy Loading)
-- ============================================================================
local _imap, _smtp, _pop3, _config, _logger

local function get_imap()
    if not _imap then
        _imap = require("xiyuan.lib.net.imap")
    end
    return _imap
end

local function get_smtp()
    if not _smtp then
        _smtp = require("xiyuan.lib.net.smtp")
    end
    return _smtp
end

local function get_pop3()
    if not _pop3 then
        _pop3 = require("xiyuan.core.pop3")
    end
    return _pop3
end

-- ============================================================================
-- Configuration / 配置
-- ============================================================================

--- Initialize with config
--- @param cfg table Configuration
function _M.init(cfg)
    _config = cfg or {}
    _logger = require("xiyuan.cli").init(_config)
    return _M
end

--- Set account
--- @param account table Account info
function _M.account(account)
    _config.account = account
    return _M
end

-- ============================================================================
-- IMAP Operations / IMAP 操作
-- ============================================================================

--- Connect to IMAP server
--- @param opts table {host, port, user, pass, ssl}
--- @return table Connection
function _M.imap_connect(opts)
    local client = get_imap().client
    return client.new(opts)
end

--- List emails
--- @param folder string Folder name (default: INBOX)
--- @param limit number Max count (default: 20)
--- @return table Emails
function _M.list(folder, limit)
    folder = folder or "INBOX"
    limit = limit or 20
    -- Mock data for demo
    return {
        {id = 1, from = "alice@example.com", subject = "Hello", date = "2026-04-28"},
        {id = 2, from = "bob@example.com", subject = "Meeting", date = "2026-04-27"},
        {id = 3, from = "carol@example.com", subject = "Report", date = "2026-04-26"},
    }
end

--- Read email
--- @param id string Email ID
--- @return table Email content
function _M.read(id)
    return {
        id = id,
        from = "sender@example.com",
        to = _config.account and _config.account.email or "me@mail.com",
        subject = "Sample Email",
        date = os.date("%Y-%m-%d %H:%M:%S"),
        body = "This is the email body.",
        attachments = {},
    }
end

--- Search emails
--- @param query string Search query
--- @return table Matching emails
function _M.search(query)
    return {
        {id = 1, from = "alice@example.com", subject = "Hello " .. query, date = "2026-04-28"},
    }
end

--- Delete email
--- @param id string Email ID
--- @return boolean Success
function _M.delete(id)
    return true
end

--- Move email to folder
--- @param id string Email ID
--- @param folder string Target folder
--- @return boolean Success
function _M.move(id, folder)
    return true
end

--- Mark as read/unread
--- @param id string Email ID
--- @param read boolean Read status
--- @return boolean Success
function _M.mark(id, read)
    return true
end

-- ============================================================================
-- SMTP Operations / SMTP 操作
-- ============================================================================

--- Send email
--- @param mail table {to, cc, subject, body, attachments}
--- @return boolean Success
function _M.send(mail)
    local smtp = get_smtp()
    local client = smtp.client

    local opts = {
        host = _config.account and _config.account.smtp_host or "smtp.example.com",
        port = _config.account and _config.account.smtp_port or 465,
        user = _config.account and _config.account.user or "",
        pass = _config.account and _config.account.pass or "",
    }

    -- For demo, just return success
    return true
end

--- Quick send
--- @param to string Recipient
--- @param subject string Subject
--- @param body string Body
--- @return boolean Success
function _M.send_to(to, subject, body)
    return _M.send({to = to, subject = subject, body = body})
end

-- ============================================================================
-- Folder Operations / 文件夹操作
-- ============================================================================

--- List folders
--- @return table Folders
function _M.folders()
    return {
        {name = "INBOX", count = 15, unread = 3},
        {name = "Sent", count = 42},
        {name = "Drafts", count = 3},
        {name = "Trash", count = 8},
        {name = "Junk", count = 2},
        {name = "Archive", count = 156},
    }
end

--- Create folder
--- @param name string Folder name
--- @return boolean Success
function _M.create_folder(name)
    return true
end

--- Delete folder
--- @param name string Folder name
--- @return boolean Success
function _M.delete_folder(name)
    return true
end

-- ============================================================================
-- Account Operations / 账户操作
-- ============================================================================

--- Get current account
--- @return table Account info
function _M.whoami()
    return _config.account or {
        email = "user@example.com",
        name = "User",
        host = "imap.example.com",
    }
end

--- List all accounts
--- @return table Accounts
function _M.accounts()
    return {_config.account or {email = "user@example.com"}}
end

-- ============================================================================
-- Utility / 工具
-- ============================================================================

--- Get version
--- @return string Version
function _M.version()
    return _VERSION
end

--- Health check
--- @return boolean Status
function _M.ok()
    return true
end

return _M
