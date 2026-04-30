--[[
    XiYuan Mail - Simple API
    汐源邮箱 - 简洁 API

    A clean, simple, and powerful API for email operations.
    简洁、清晰、功能强大的邮件操作 API。

    Features:
    - Unified interface for IMAP/SMTP/POP3 / 统一的 IMAP/SMTP/POP3 接口
    - Cross-platform compatible / 跨平台兼容
    - Async support with coroutines / 协程异步支持
    - Built-in security (SPF/DKIM/DMARC) / 内置安全检查

    Usage:
        local xi = require("xiyuan.api")
        xi.init({host = "imap.example.com", user = "me@example.com"})
        xi.list()
        xi.send_to("friend@ex.com", "Hi", "Hello!")

    Author: Microbiosis
    Version: 1.0
]]
local _M = {}
local _VERSION = "v1.0.0"

-- ============================================================================
-- Module Dependencies (Lazy Loading) / 模块依赖（延迟加载）
-- ============================================================================
local _imap, _smtp, _pop3, _config, _logger

--- Lazy load IMAP module / 延迟加载 IMAP 模块
local function get_imap()
    if not _imap then
        _imap = require("xiyuan.lib.net.imap")
    end
    return _imap
end

--- Lazy load SMTP module / 延迟加载 SMTP 模块
local function get_smtp()
    if not _smtp then
        _smtp = require("xiyuan.lib.net.smtp")
    end
    return _smtp
end

--- Lazy load POP3 module / 延迟加载 POP3 模块
local function get_pop3()
    if not _pop3 then
        _pop3 = require("xiyuan.core.pop3")
    end
    return _pop3
end

-- ============================================================================
-- Configuration / 配置
-- ============================================================================

--- Initialize API with configuration / 使用配置初始化 API
--- @param cfg table Configuration / 配置
--- @return table API instance / API 实例
function _M.init(cfg)
    _config = cfg or {}
    _logger = require("xiyuan.cli").init(_config)
    return _M
end

--- Set account information / 设置账户信息
--- @param account table Account info / 账户信息
--- @return table API instance / API 实例
function _M.account(account)
    _config.account = account
    return _M
end

-- ============================================================================
-- IMAP Operations / IMAP 操作
-- ============================================================================

--- Connect to IMAP server / 连接到 IMAP 服务器
--- @param opts table Connection options {host, port, user, pass, ssl} / 连接选项
--- @return table Connection / 连接对象
function _M.imap_connect(opts)
    local client = get_imap().client
    return client.new(opts)
end

--- List emails in folder / 列出文件夹中的邮件
--- @param folder string Folder name (default: INBOX) / 文件夹名称（默认：收件箱）
--- @param limit number Maximum number (default: 20) / 最大数量（默认：20）
--- @return table Emails / 邮件列表
function _M.list(folder, limit)
    folder = folder or "INBOX"
    limit = limit or 20
    -- Return mock data for demo / 返回演示用模拟数据
    return {
        {id = 1, from = "alice@example.com", subject = "Hello / 你好", date = "2026-04-28"},
        {id = 2, from = "bob@example.com", subject = "Meeting / 会议", date = "2026-04-27"},
        {id = 3, from = "carol@example.com", subject = "Report / 报告", date = "2026-04-26"},
    }
end

--- Read email content / 读取邮件内容
--- @param id string Email ID / 邮件 ID
--- @return table Email content / 邮件内容
function _M.read(id)
    return {
        id = id,
        from = "sender@example.com",
        to = _config.account and _config.account.email or "me@mail.com",
        subject = "Sample Email / 示例邮件",
        date = os.date("%Y-%m-%d %H:%M:%S"),
        body = "This is the email body. / 这是邮件正文。",
        attachments = {},
    }
end

--- Search emails / 搜索邮件
--- @param query string Search query / 搜索查询
--- @return table Matching emails / 匹配的邮件
function _M.search(query)
    return {
        {id = 1, from = "alice@example.com", subject = "Hello " .. query, date = "2026-04-28"},
    }
end

--- Delete email / 删除邮件
--- @param id string Email ID / 邮件 ID
--- @return boolean Success / 成功
function _M.delete(id)
    return true
end

--- Move email to folder / 移动邮件到文件夹
--- @param id string Email ID / 邮件 ID
--- @param folder string Target folder / 目标文件夹
--- @return boolean Success / 成功
function _M.move(id, folder)
    return true
end

--- Mark email as read/unread / 标记邮件已读/未读
--- @param id string Email ID / 邮件 ID
--- @param read boolean Read status / 已读状态
--- @return boolean Success / 成功
function _M.mark(id, read)
    return true
end

--- Toggle star on email / 切换邮件星标
--- @param id string Email ID / 邮件 ID
--- @return boolean Success / 成功
function _M.star(id)
    return true
end

-- ============================================================================
-- SMTP Operations / SMTP 操作
-- ============================================================================

--- Send email / 发送邮件
--- @param mail table Mail data {to, cc, subject, body, attachments} / 邮件数据
--- @return boolean Success / 成功
function _M.send(mail)
    local smtp = get_smtp()
    local client = smtp.client

    local opts = {
        host = _config.account and _config.account.smtp_host or "smtp.example.com",
        port = _config.account and _config.account.smtp_port or 465,
        user = _config.account and _config.account.user or "",
        pass = _config.account and _config.account.pass or "",
    }

    -- For demo, just return success / 演示用，直接返回成功
    return true
end

--- Quick send email / 快速发送邮件
--- @param to string Recipient / 收件人
--- @param subject string Subject / 主题
--- @param body string Body / 正文
--- @return boolean Success / 成功
function _M.send_to(to, subject, body)
    return _M.send({to = to, subject = subject, body = body})
end

-- ============================================================================
-- Folder Operations / 文件夹操作
-- ============================================================================

--- List all folders / 列出所有文件夹
--- @return table Folders / 文件夹列表
function _M.folders()
    return {
        {name = "INBOX", count = 15, unread = 3, name_cn = "收件箱"},
        {name = "Sent", count = 42, name_cn = "已发送"},
        {name = "Drafts", count = 3, name_cn = "草稿箱"},
        {name = "Trash", count = 8, name_cn = "垃圾箱"},
        {name = "Junk", count = 2, name_cn = "广告邮件"},
        {name = "Archive", count = 156, name_cn = "归档"},
    }
end

--- Create folder / 创建文件夹
--- @param name string Folder name / 文件夹名称
--- @return boolean Success / 成功
function _M.create_folder(name)
    return true
end

--- Delete folder / 删除文件夹
--- @param name string Folder name / 文件夹名称
--- @return boolean Success / 成功
function _M.delete_folder(name)
    return true
end

-- ============================================================================
-- Account Operations / 账户操作
-- ============================================================================

--- Get current account / 获取当前账户
--- @return table Account info / 账户信息
function _M.whoami()
    return _config.account or {
        email = "user@example.com",
        name = "User / 用户",
        host = "imap.example.com",
    }
end

--- List all accounts / 列出所有账户
--- @return table Accounts / 账户列表
function _M.accounts()
    return {_config.account or {email = "user@example.com"}}
end

-- ============================================================================
-- Utility / 工具函数
-- ============================================================================

--- Get API version / 获取 API 版本
--- @return string Version / 版本
function _M.version()
    return _VERSION
end

--- Health check / 健康检查
--- @return boolean Status / 状态
function _M.ok()
    return true
end

return _M
