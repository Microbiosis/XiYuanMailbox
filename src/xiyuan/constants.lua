--[[
    常量定义 / Constants Definition
    全局集中管理所有常量、枚举、错误码
]]

local _M = {}

--------------------------------------------------------------------------------
-- 版本信息
--------------------------------------------------------------------------------
_M.VERSION = "1.0"
_M.PROTOCOL_VERSION = "1.0"

--------------------------------------------------------------------------------
-- 状态码 / Status Codes
--------------------------------------------------------------------------------
_M.STATUS = {
    SUCCESS = 0,
    ERROR = 1,
    PENDING = 2,
    RUNNING = 3,
    STOPPED = 4,
    TIMEOUT = 5,
}

--------------------------------------------------------------------------------
-- 错误码 / Error Codes
--------------------------------------------------------------------------------
_M.ERROR = {
    -- 通用错误 (1000-1999)
    UNKNOWN = 1000,
    INVALID_PARAM = 1001,
    NOT_FOUND = 1002,
    ALREADY_EXISTS = 1003,
    PERMISSION_DENIED = 1004,
    TIMEOUT = 1005,
    NETWORK_ERROR = 1006,
    CONFIG_ERROR = 1007,

    -- 账户错误 (2000-2999)
    ACCOUNT_NOT_FOUND = 2000,
    ACCOUNT_EXISTS = 2001,
    AUTH_FAILED = 2002,
    AUTH_TIMEOUT = 2003,
    TOKEN_EXPIRED = 2004,
    INVALID_CREDENTIALS = 2005,

    -- 邮件错误 (3000-3999)
    EMAIL_NOT_FOUND = 3000,
    EMAIL_SEND_FAILED = 3001,
    EMAIL_RECEIVE_FAILED = 3002,
    EMAIL_PARSE_ERROR = 3003,
    ATTACHMENT_TOO_LARGE = 3004,
    INVALID_ADDRESS = 3005,

    -- 网络错误 (4000-4999)
    CONNECTION_FAILED = 4000,
    SSL_ERROR = 4001,
    TLS_ERROR = 4002,
    SMTP_ERROR = 4003,
    IMAP_ERROR = 4004,
    POP3_ERROR = 4005,

    -- 文件错误 (5000-5999)
    FILE_NOT_FOUND = 5000,
    FILE_READ_ERROR = 5001,
    FILE_WRITE_ERROR = 5002,
    FILE_TOO_LARGE = 5003,
    DISK_FULL = 5004,
}

--------------------------------------------------------------------------------
-- 邮件类型 / Email Types
--------------------------------------------------------------------------------
_M.EMAIL_TYPE = {
    INBOX = "inbox",
    SENT = "sent",
    DRAFT = "draft",
    TRASH = "trash",
    SPAM = "spam",
    ARCHIVE = "archive",
}

--------------------------------------------------------------------------------
-- 优先级 / Priority
--------------------------------------------------------------------------------
_M.PRIORITY = {
    LOW = 0,
    NORMAL = 1,
    HIGH = 2,
    URGENT = 3,
}

--------------------------------------------------------------------------------
-- 安全级别 / Security Levels
--------------------------------------------------------------------------------
_M.SECURITY_LEVEL = {
    NONE = 0,
    LOW = 1,
    MEDIUM = 2,
    HIGH = 3,
    MAX = 4,
}

--------------------------------------------------------------------------------
-- 邮件分类 / Email Classification
--------------------------------------------------------------------------------
_M.CLASSIFICATION = {
    IMPORTANT = "important",
    SOCIAL = "social",
    PROMOTION = "promotion",
    NEWS = "news",
    FORUM = "forum",
    UNKNOWN = "unknown",
}

--------------------------------------------------------------------------------
-- 备份类型 / Backup Types
--------------------------------------------------------------------------------
_M.BACKUP_TYPE = {
    FULL = "full",
    INCREMENTAL = "incremental",
    DIFFERENTIAL = "differential",
}

--------------------------------------------------------------------------------
-- 传输状态 / Transfer Status
--------------------------------------------------------------------------------
_M.TRANSFER_STATUS = {
    PENDING = "pending",
    UPLOADING = "uploading",
    COMPLETED = "completed",
    FAILED = "failed",
    CANCELLED = "cancelled",
    EXPIRED = "expired",
}

--------------------------------------------------------------------------------
-- 云存储提供商 / Cloud Providers
--------------------------------------------------------------------------------
_M.CLOUD_PROVIDER = {
    S3 = "s3",
    OSS = "oss",
    OBS = "obs",
    COS = "cos",
    CUSTOM = "custom",
}

--------------------------------------------------------------------------------
-- 协议类型 / Protocol Types
--------------------------------------------------------------------------------
_M.PROTOCOL = {
    IMAP = "imap",
    POP3 = "pop3",
    SMTP = "smtp",
}

--------------------------------------------------------------------------------
-- TLS/SSL 版本
--------------------------------------------------------------------------------
_M.TLS_VERSION = {
    SSL3 = "SSLv3",
    TLS1 = "TLSv1",
    TLS1_1 = "TLSv1.1",
    TLS1_2 = "TLSv1.2",
    TLS1_3 = "TLSv1.3",
}

--------------------------------------------------------------------------------
-- UI 模式
--------------------------------------------------------------------------------
_M.UI_MODE = {
    CLI = "cli",
    TUI = "tui",
    GUI = "gui",
}

--------------------------------------------------------------------------------
-- 主题
--------------------------------------------------------------------------------
_M.THEME = {
    LIGHT = "light",
    DARK = "dark",
}

--------------------------------------------------------------------------------
-- 日志级别
--------------------------------------------------------------------------------
_M.LOG_LEVEL = {
    DEBUG = 0,
    INFO = 1,
    WARN = 2,
    ERROR = 3,
    FATAL = 4,
}

--------------------------------------------------------------------------------
-- 默认配置 / Default Configuration
--------------------------------------------------------------------------------
_M.DEFAULT = {
    -- 网络
    TIMEOUT = 30,
    MAX_RETRIES = 3,
    BUFFER_SIZE = 8192,

    -- 邮件
    MAX_ATTACHMENT_SIZE = 25 * 1024 * 1024, -- 25MB
    MAX_EMAIL_SIZE = 50 * 1024 * 1024,       -- 50MB
    PAGE_SIZE = 20,

    -- 文件
    CLEANUP_INTERVAL = 86400,  -- 24小时
    FILE_EXPIRY_DAYS = 30,

    -- 安全
    MAX_LOGIN_ATTEMPTS = 5,
    LOCKOUT_DURATION = 900,     -- 15分钟
    PASSWORD_MIN_LENGTH = 8,
    SESSION_TIMEOUT = 3600,     -- 1小时

    -- 备份
    BACKUP_RETENTION_DAYS = 30,
    MAX_BACKUP_SIZE = 10 * 1024 * 1024 * 1024, -- 10GB

    -- 传输
    CHUNK_SIZE = 1024 * 1024,   -- 1MB
    MAX_CONCURRENT_UPLOADS = 3,
}

--------------------------------------------------------------------------------
-- 错误码转消息
--------------------------------------------------------------------------------
function _M.error_message(code)
    local messages = {
        [_M.ERROR.UNKNOWN] = "未知错误",
        [_M.ERROR.INVALID_PARAM] = "无效参数",
        [_M.ERROR.NOT_FOUND] = "资源未找到",
        [_M.ERROR.ALREADY_EXISTS] = "资源已存在",
        [_M.ERROR.PERMISSION_DENIED] = "权限被拒绝",
        [_M.ERROR.TIMEOUT] = "操作超时",
        [_M.ERROR.NETWORK_ERROR] = "网络错误",
        [_M.ERROR.CONFIG_ERROR] = "配置错误",
        [_M.ERROR.ACCOUNT_NOT_FOUND] = "账户未找到",
        [_M.ERROR.AUTH_FAILED] = "认证失败",
        [_M.ERROR.EMAIL_NOT_FOUND] = "邮件未找到",
        [_M.ERROR.EMAIL_SEND_FAILED] = "邮件发送失败",
        [_M.ERROR.CONNECTION_FAILED] = "连接失败",
        [_M.ERROR.SSL_ERROR] = "SSL 错误",
        [_M.ERROR.FILE_NOT_FOUND] = "文件未找到",
        [_M.ERROR.DISK_FULL] = "磁盘已满",
    }
    return messages[code] or "未知错误"
end

--------------------------------------------------------------------------------
-- 判断是否为成功状态
--------------------------------------------------------------------------------
function _M.is_success(status)
    return status == _M.STATUS.SUCCESS
end

--------------------------------------------------------------------------------
-- 判断是否为错误状态
--------------------------------------------------------------------------------
function _M.is_error(status)
    return status ~= _M.STATUS.SUCCESS
end

return _M
