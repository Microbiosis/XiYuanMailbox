--[[
    Error Codes Definition
    错误码定义模块

    提供统一的错误码系统，支持国际化 (中/英双语)

    @module xiyuan.core.error.codes
    @version 1.0.0
    @date 2025-01-27
    @see xiyuan.core.error.result
    @see xiyuan.core.error.formatter

    Features:
    - 系统错误 (SYS_*)
    - 配置错误 (CFG_*)
    - 网络错误 (NET_*, CONN_*, TIMEOUT_*)
    - 认证错误 (AUTH_*)
    - 协议错误 (PROTO_*)
    - 解析错误 (PARSE_*)
    - 文件错误 (FILE_*)
    - 邮件错误 (MAIL_*, SMTP_*, IMAP_*, POP3_*)
    - 加密错误 (CRYPTO_*)
    - 平台错误 (PLATFORM_*)
    - 业务错误 (BIZ_*)

    Usage:
    ```lua
    local Codes = require("xiyuan.core.error.codes")

    print(Codes.CONN_001.message_zh)  -- "无法建立网络连接"
    print(Codes.FILE_NOT_FOUND.code)  -- "FILE_001"

    -- 创建错误
    local Result = require("xiyuan.core.error.result")
    return Result.err(Codes.CONN_001.code, Codes.CONN_001.message_zh, Codes.CONN_001.hint_zh)
    ```
]]
local _M = {}
--============================================================================
-- 错误码分类
--============================================================================
---@class ErrorCategory
---@field SYSTEM string 系统错误
---@field CONFIG string 配置错误
---@field CONNECTION string 连接错误
---@field TIMEOUT string 超时错误
---@field NETWORK string 网络错误
---@field AUTH string 认证错误
---@field PROTOCOL string 协议错误
---@field PARSE string 解析错误
---@field FILE string 文件错误
---@field MAIL string 邮件错误
---@field SMTP string SMTP错误
---@field IMAP string IMAP错误
---@field POP3 string POP3错误
---@field CRYPTO string 加密错误
---@field PLATFORM string 平台错误
---@field BUSINESS string 业务错误
_M.Category = {
    SYSTEM = "SYS",
    CONFIG = "CFG",
    CONNECTION = "CONN",
    TIMEOUT = "TIMEOUT",
    NETWORK = "NET",
    AUTH = "AUTH",
    PROTOCOL = "PROTO",
    PARSE = "PARSE",
    FILE = "FILE",
    MAIL = "MAIL",
    SMTP = "SMTP",
    IMAP = "IMAP",
    POP3 = "POP3",
    CRYPTO = "CRYPTO",
    PLATFORM = "PLATFORM",
    BUSINESS = "BIZ"
}
--============================================================================
-- 错误码定义
--============================================================================
local ErrorCodes = {
    -- =========================================================================
    -- 系统错误 (SYS_*) - 通用内部错误
    -- =========================================================================

    ["SYS_001"] = {
        category = _M.Category.SYSTEM,
        code = "SYS_001",
        name = "INTERNAL_ERROR",
        message_zh = "内部错误",
        message_en = "Internal error",
        hint_zh = "请联系开发者或查看日志获取更多信息",
        hint_en = "Please contact developer or check logs for more details"
    },

    ["SYS_002"] = {
        category = _M.Category.SYSTEM,
        code = "SYS_002",
        name = "NOT_IMPLEMENTED",
        message_zh = "功能未实现",
        message_en = "Feature not implemented",
        hint_zh = "该功能正在开发中，请稍后再试",
        hint_en = "This feature is under development, please try again later"
    },

    ["SYS_003"] = {
        category = _M.Category.SYSTEM,
        code = "SYS_003",
        name = "INVALID_STATE",
        message_zh = "无效状态",
        message_en = "Invalid state",
        hint_zh = "对象状态不正确，无法执行该操作",
        hint_en = "Object state is invalid for this operation"
    },

    ["SYS_004"] = {
        category = _M.Category.SYSTEM,
        code = "SYS_004",
        name = "ASSERTION_FAILED",
        message_zh = "断言失败",
        message_en = "Assertion failed",
        hint_zh = "程序内部检查失败，请报告此问题",
        hint_en = "Internal program check failed, please report this issue"
    },

    ["SYS_005"] = {
        category = _M.Category.SYSTEM,
        code = "SYS_005",
        name = "PANIC",
        message_zh = "程序异常",
        message_en = "Program panic",
        hint_zh = "程序遇到无法恢复的错误，请重启程序",
        hint_en = "Program encountered unrecoverable error, please restart"
    },
    -- =========================================================================
    -- 配置错误 (CFG_*) - 配置相关错误
    -- =========================================================================

    ["CFG_001"] = {
        category = _M.Category.CONFIG,
        code = "CFG_001",
        name = "MISSING_CONFIG",
        message_zh = "配置缺失",
        message_en = "Missing configuration",
        hint_zh = "请检查配置文件是否完整",
        hint_en = "Please check if configuration file is complete"
    },

    ["CFG_002"] = {
        category = _M.Category.CONFIG,
        code = "CFG_002",
        name = "INVALID_CONFIG",
        message_zh = "配置无效",
        message_en = "Invalid configuration",
        hint_zh = "配置格式或值不符合要求",
        hint_en = "Configuration format or value is invalid"
    },

    ["CFG_003"] = {
        category = _M.Category.CONFIG,
        code = "CFG_003",
        name = "CONFIG_NOT_FOUND",
        message_zh = "配置文件未找到",
        message_en = "Configuration file not found",
        hint_zh = "请确认配置文件路径是否正确",
        hint_en = "Please verify the configuration file path"
    },

    ["CFG_004"] = {
        category = _M.Category.CONFIG,
        code = "CFG_004",
        name = "CONFIG_PARSE_ERROR",
        message_zh = "配置解析错误",
        message_en = "Configuration parse error",
        hint_zh = "配置文件格式不正确",
        hint_en = "Configuration file format is incorrect"
    },

    ["CFG_005"] = {
        category = _M.Category.CONFIG,
        code = "CFG_005",
        name = "INVALID_TYPE",
        message_zh = "类型错误",
        message_en = "Invalid type",
        hint_zh = "配置项类型不匹配",
        hint_en = "Configuration item type mismatch"
    },
    -- =========================================================================
    -- 连接错误 (CONN_*) - 网络连接错误
    -- =========================================================================

    ["CONN_001"] = {
        category = _M.Category.CONNECTION,
        code = "CONN_001",
        name = "CONNECTION_FAILED",
        message_zh = "无法建立网络连接",
        message_en = "Failed to establish network connection",
        hint_zh = "请检查网络连接和服务器地址是否正确",
        hint_en = "Please check your network connection and server address"
    },

    ["CONN_002"] = {
        category = _M.Category.CONNECTION,
        code = "CONN_002",
        name = "CONNECTION_REFUSED",
        message_zh = "连接被服务器拒绝",
        message_en = "Connection refused by server",
        hint_zh = "请确认服务器端口号是否正确，服务是否运行",
        hint_en = "Please verify the server port and ensure the service is running"
    },

    ["CONN_003"] = {
        category = _M.Category.CONNECTION,
        code = "CONN_003",
        name = "CONNECTION_RESET",
        message_zh = "连接被重置",
        message_en = "Connection reset by peer",
        hint_zh = "可能是服务器主动断开，请稍后重试",
        hint_en = "Server may have terminated the connection, please retry"
    },

    ["CONN_004"] = {
        category = _M.Category.CONNECTION,
        code = "CONN_004",
        name = "NETWORK_UNREACHABLE",
        message_zh = "网络不可达",
        message_en = "Network is unreachable",
        hint_zh = "请检查网络配置和防火墙设置",
        hint_en = "Please check network configuration and firewall"
    },

    ["CONN_005"] = {
        category = _M.Category.CONNECTION,
        code = "CONN_005",
        name = "ADDRESS_IN_USE",
        message_zh = "地址已被占用",
        message_en = "Address already in use",
        hint_zh = "请等待或更换端口",
        hint_en = "Please wait or use a different port"
    },

    ["CONN_006"] = {
        category = _M.Category.CONNECTION,
        code = "CONN_006",
        name = "CONNECTION_CLOSED",
        message_zh = "连接已关闭",
        message_en = "Connection closed",
        hint_zh = "连接可能已超时，请重新建立连接",
        hint_en = "Connection may have timed out, please reconnect"
    },
    -- =========================================================================
    -- 超时错误 (TIMEOUT_*) - 超时相关错误
    -- =========================================================================

    ["TIMEOUT_001"] = {
        category = _M.Category.TIMEOUT,
        code = "TIMEOUT_001",
        name = "OPERATION_TIMEOUT",
        message_zh = "操作超时",
        message_en = "Operation timeout",
        hint_zh = "服务器响应时间过长，请检查网络或增加超时时间",
        hint_en = "Server response is slow, please check network or increase timeout"
    },

    ["TIMEOUT_002"] = {
        category = _M.Category.TIMEOUT,
        code = "TIMEOUT_002",
        name = "READ_TIMEOUT",
        message_zh = "读取超时",
        message_en = "Read timeout",
        hint_zh = "数据传输中断，请检查网络稳定性",
        hint_en = "Data transfer interrupted, please check network stability"
    },

    ["TIMEOUT_003"] = {
        category = _M.Category.TIMEOUT,
        code = "TIMEOUT_003",
        name = "WRITE_TIMEOUT",
        message_zh = "写入超时",
        message_en = "Write timeout",
        hint_zh = "数据发送失败，请检查网络连接",
        hint_en = "Failed to send data, please check network connection"
    },

    ["TIMEOUT_004"] = {
        category = _M.Category.TIMEOUT,
        code = "TIMEOUT_004",
        name = "AUTH_TIMEOUT",
        message_zh = "认证超时",
        message_en = "Authentication timeout",
        hint_zh = "认证过程过长，可能是服务器负载过高",
        hint_en = "Authentication taking too long, server may be overloaded"
    },
    -- =========================================================================
    -- 网络错误 (NET_*) - 通用网络错误
    -- =========================================================================

    ["NET_001"] = {
        category = _M.Category.NETWORK,
        code = "NET_001",
        name = "DNS_FAILED",
        message_zh = "DNS解析失败",
        message_en = "DNS resolution failed",
        hint_zh = "请检查域名是否正确，或尝试使用 IP 地址",
        hint_en = "Please check if domain name is correct, or try using IP address"
    },

    ["NET_002"] = {
        category = _M.Category.NETWORK,
        code = "NET_002",
        name = "PROXY_ERROR",
        message_zh = "代理错误",
        message_en = "Proxy error",
        hint_zh = "请检查代理设置是否正确",
        hint_en = "Please verify proxy settings"
    },

    ["NET_003"] = {
        category = _M.Category.NETWORK,
        code = "NET_003",
        name = "SSL_ERROR",
        message_zh = "SSL/TLS错误",
        message_en = "SSL/TLS error",
        hint_zh = "请检查证书是否有效或日期是否正确",
        hint_en = "Please check if certificate is valid or date is correct"
    },
    -- =========================================================================
    -- 认证错误 (AUTH_*) - 认证授权相关错误
    -- =========================================================================

    ["AUTH_001"] = {
        category = _M.Category.AUTH,
        code = "AUTH_001",
        name = "INVALID_CREDENTIALS",
        message_zh = "用户名或密码错误",
        message_en = "Invalid username or password",
        hint_zh = "请确认凭据是否正确",
        hint_en = "Please verify your credentials"
    },

    ["AUTH_002"] = {
        category = _M.Category.AUTH,
        code = "AUTH_002",
        name = "UNSUPPORTED_AUTH_METHOD",
        message_zh = "不支持的认证方式",
        message_en = "Unsupported authentication method",
        hint_zh = "请使用支持的认证方式 (LOGIN, PLAIN, CRAM-MD5)",
        hint_en = "Please use a supported auth method (LOGIN, PLAIN, CRAM-MD5)"
    },

    ["AUTH_003"] = {
        category = _M.Category.AUTH,
        code = "AUTH_003",
        name = "OAUTH_FAILED",
        message_zh = "OAuth认证失败",
        message_en = "OAuth authentication failed",
        hint_zh = "请刷新OAuth令牌或重新授权",
        hint_en = "Please refresh OAuth token or re-authorize"
    },

    ["AUTH_004"] = {
        category = _M.Category.AUTH,
        code = "AUTH_004",
        name = "ACCOUNT_LOCKED",
        message_zh = "账户已被锁定",
        message_en = "Account is locked",
        hint_zh = "请稍后重试或联系管理员",
        hint_en = "Please wait or contact administrator"
    },

    ["AUTH_005"] = {
        category = _M.Category.AUTH,
        code = "AUTH_005",
        name = "TOKEN_EXPIRED",
        message_zh = "令牌已过期",
        message_en = "Token expired",
        hint_zh = "请重新获取访问令牌",
        hint_en = "Please obtain a new access token"
    },

    ["AUTH_006"] = {
        category = _M.Category.AUTH,
        code = "AUTH_006",
        name = "ACCESS_DENIED",
        message_zh = "访问被拒绝",
        message_en = "Access denied",
        hint_zh = "您没有权限执行此操作",
        hint_en = "You don't have permission to perform this operation"
    },
    -- =========================================================================
    -- 协议错误 (PROTO_*) - 协议相关错误
    -- =========================================================================

    ["PROTO_001"] = {
        category = _M.Category.PROTOCOL,
        code = "PROTO_001",
        name = "INCOMPATIBLE_VERSION",
        message_zh = "协议版本不兼容",
        message_en = "Incompatible protocol version",
        hint_zh = "请升级到支持的协议版本",
        hint_en = "Please upgrade to a supported protocol version"
    },

    ["PROTO_002"] = {
        category = _M.Category.PROTOCOL,
        code = "PROTO_002",
        name = "INVALID_RESPONSE",
        message_zh = "协议响应格式错误",
        message_en = "Invalid protocol response format",
        hint_zh = "服务器响应不符合协议规范",
        hint_en = "Server response does not conform to protocol specification"
    },

    ["PROTO_003"] = {
        category = _M.Category.PROTOCOL,
        code = "PROTO_003",
        name = "COMMAND_REJECTED",
        message_zh = "命令被拒绝",
        message_en = "Command rejected",
        hint_zh = "服务器不支持该命令或命令格式错误",
        hint_en = "Server does not support this command or format is incorrect"
    },

    ["PROTO_004"] = {
        category = _M.Category.PROTOCOL,
        code = "PROTO_004",
        name = "UNEXPECTED_RESPONSE",
        message_zh = "意外的服务器响应",
        message_en = "Unexpected server response",
        hint_zh = "服务器返回了意外响应",
        hint_en = "Server returned an unexpected response"
    },
    -- =========================================================================
    -- 解析错误 (PARSE_*) - 数据解析相关错误
    -- =========================================================================

    ["PARSE_001"] = {
        category = _M.Category.PARSE,
        code = "PARSE_001",
        name = "PARSE_FAILED",
        message_zh = "解析失败",
        message_en = "Parse failed",
        hint_zh = "数据格式可能损坏或不标准",
        hint_en = "Data format may be corrupted or non-standard"
    },

    ["PARSE_002"] = {
        category = _M.Category.PARSE,
        code = "PARSE_002",
        name = "MIME_PARSE_ERROR",
        message_zh = "MIME解析错误",
        message_en = "MIME parse error",
        hint_zh = "MIME消息结构不完整或损坏",
        hint_en = "MIME message structure is incomplete or corrupted"
    },

    ["PARSE_003"] = {
        category = _M.Category.PARSE,
        code = "PARSE_003",
        name = "INVALID_ENCODING",
        message_zh = "编码格式无效",
        message_en = "Invalid encoding",
        hint_zh = "请使用支持的编码格式 (UTF-8, GBK 等)",
        hint_en = "Please use supported encoding (UTF-8, GBK, etc.)"
    },
    -- =========================================================================
    -- 文件错误 (FILE_*) - 文件系统相关错误
    -- =========================================================================

    ["FILE_001"] = {
        category = _M.Category.FILE,
        code = "FILE_001",
        name = "FILE_NOT_FOUND",
        message_zh = "文件未找到",
        message_en = "File not found",
        hint_zh = "请确认文件路径是否正确",
        hint_en = "Please verify the file path"
    },

    ["FILE_002"] = {
        category = _M.Category.FILE,
        code = "FILE_002",
        name = "PERMISSION_DENIED",
        message_zh = "权限不足",
        message_en = "Permission denied",
        hint_zh = "请检查文件权限设置",
        hint_en = "Please check file permissions"
    },

    ["FILE_003"] = {
        category = _M.Category.FILE,
        code = "FILE_003",
        name = "DISK_FULL",
        message_zh = "磁盘空间不足",
        message_en = "Disk is full",
        hint_zh = "请清理磁盘空间",
        hint_en = "Please free up disk space"
    },

    ["FILE_004"] = {
        category = _M.Category.FILE,
        code = "FILE_004",
        name = "FILE_EXISTS",
        message_zh = "文件已存在",
        message_en = "File already exists",
        hint_zh = "请使用不同的文件名或覆盖现有文件",
        hint_en = "Please use a different filename or overwrite existing file"
    },

    ["FILE_005"] = {
        category = _M.Category.FILE,
        code = "FILE_005",
        name = "FILE_TOO_LARGE",
        message_zh = "文件过大",
        message_en = "File too large",
        hint_zh = "请使用更小的文件或压缩文件",
        hint_en = "Please use a smaller file or compress the file"
    },

    ["FILE_006"] = {
        category = _M.Category.FILE,
        code = "FILE_006",
        name = "DIRECTORY_NOT_EMPTY",
        message_zh = "目录非空",
        message_en = "Directory not empty",
        hint_zh = "请先删除目录内容或使用递归删除",
        hint_en = "Please delete directory contents first or use recursive delete"
    },

    ["FILE_007"] = {
        category = _M.Category.FILE,
        code = "FILE_007",
        name = "INVALID_PATH",
        message_zh = "无效的路径",
        message_en = "Invalid path",
        hint_zh = "路径包含非法字符或格式不正确",
        hint_en = "Path contains illegal characters or incorrect format"
    },
    -- =========================================================================
    -- 邮件错误 (MAIL_*) - 邮件操作通用错误
    -- =========================================================================

    ["MAIL_001"] = {
        category = _M.Category.MAIL,
        code = "MAIL_001",
        name = "SEND_FAILED",
        message_zh = "发送失败",
        message_en = "Failed to send mail",
        hint_zh = "请检查收件人地址和网络连接",
        hint_en = "Please check recipient address and network connection"
    },

    ["MAIL_002"] = {
        category = _M.Category.MAIL,
        code = "MAIL_002",
        name = "RECEIVE_FAILED",
        message_zh = "接收失败",
        message_en = "Failed to receive mail",
        hint_zh = "请检查邮件服务器设置",
        hint_en = "Please check mail server settings"
    },

    ["MAIL_003"] = {
        category = _M.Category.MAIL,
        code = "MAIL_003",
        name = "INVALID_ADDRESS",
        message_zh = "无效的邮件地址",
        message_en = "Invalid mail address",
        hint_zh = "请检查邮件地址格式",
        hint_en = "Please verify the mail address format"
    },

    ["MAIL_004"] = {
        category = _M.Category.MAIL,
        code = "MAIL_004",
        name = "ATTACHMENT_TOO_LARGE",
        message_zh = "附件过大",
        message_en = "Attachment too large",
        hint_zh = "请减小附件大小或使用云附件",
        hint_en = "Please reduce attachment size or use cloud attachment"
    },

    ["MAIL_005"] = {
        category = _M.Category.MAIL,
        code = "MAIL_005",
        name = "MAILBOX_FULL",
        message_zh = "邮箱已满",
        message_en = "Mailbox is full",
        hint_zh = "请清理邮箱或联系管理员扩容",
        hint_en = "Please clean up mailbox or contact administrator"
    },
    -- =========================================================================
    -- SMTP错误 (SMTP_*) - SMTP协议特定错误
    -- =========================================================================

    ["SMTP_001"] = {
        category = _M.Category.SMTP,
        code = "SMTP_001",
        name = "SMTP_SERVICE_UNAVAILABLE",
        message_zh = "SMTP服务不可用",
        message_en = "SMTP service unavailable",
        hint_zh = "请稍后重试或联系邮件服务商",
        hint_en = "Please retry later or contact mail service provider"
    },

    ["SMTP_002"] = {
        category = _M.Category.SMTP,
        code = "SMTP_002",
        name = "SMTP_MAILBOX_UNAVAILABLE",
        message_zh = "收件人邮箱不可用",
        message_en = "Recipient mailbox unavailable",
        hint_zh = "收件人邮箱可能不存在或已满",
        hint_en = "Recipient mailbox may not exist or is full"
    },
    -- =========================================================================
    -- IMAP错误 (IMAP_*) - IMAP协议特定错误
    -- =========================================================================

    ["IMAP_001"] = {
        category = _M.Category.IMAP,
        code = "IMAP_001",
        name = "IMAP_BAD_COMMAND",
        message_zh = "IMAP命令无效",
        message_en = "Invalid IMAP command",
        hint_zh = "请更新邮件客户端或联系管理员",
        hint_en = "Please update mail client or contact administrator"
    },

    ["IMAP_002"] = {
        category = _M.Category.IMAP,
        code = "IMAP_002",
        name = "IMAP_FOLDER_NOT_FOUND",
        message_zh = "IMAP文件夹未找到",
        message_en = "IMAP folder not found",
        hint_zh = "请检查文件夹名称是否正确",
        hint_en = "Please verify the folder name"
    },
    -- =========================================================================
    -- POP3错误 (POP3_*) - POP3协议特定错误
    -- =========================================================================

    ["POP3_001"] = {
        category = _M.Category.POP3,
        code = "POP3_001",
        name = "POP3_AUTH_FAILED",
        message_zh = "POP3认证失败",
        message_en = "POP3 authentication failed",
        hint_zh = "请检查用户名和密码",
        hint_en = "Please check username and password"
    },
    -- =========================================================================
    -- 加密错误 (CRYPTO_*) - 加密解密相关错误
    -- =========================================================================

    ["CRYPTO_001"] = {
        category = _M.Category.CRYPTO,
        code = "CRYPTO_001",
        name = "ENCRYPT_FAILED",
        message_zh = "加密失败",
        message_en = "Encryption failed",
        hint_zh = "加密过程发生错误",
        hint_en = "An error occurred during encryption"
    },

    ["CRYPTO_002"] = {
        category = _M.Category.CRYPTO,
        code = "CRYPTO_002",
        name = "DECRYPT_FAILED",
        message_zh = "解密失败",
        message_en = "Decryption failed",
        hint_zh = "密码错误或数据已损坏",
        hint_en = "Wrong password or data corrupted"
    },

    ["CRYPTO_003"] = {
        category = _M.Category.CRYPTO,
        code = "CRYPTO_003",
        name = "INVALID_KEY",
        message_zh = "无效的密钥",
        message_en = "Invalid key",
        hint_zh = "密钥格式不正确",
        hint_en = "Key format is incorrect"
    },
    -- =========================================================================
    -- 平台错误 (PLATFORM_*) - 平台相关错误
    -- =========================================================================

    ["PLATFORM_001"] = {
        category = _M.Category.PLATFORM,
        code = "PLATFORM_001",
        name = "PLATFORM_NOT_SUPPORTED",
        message_zh = "平台不支持",
        message_en = "Platform not supported",
        hint_zh = "当前操作系统不支持此功能",
        hint_en = "Current operating system does not support this feature"
    },

    ["PLATFORM_002"] = {
        category = _M.Category.PLATFORM,
        code = "PLATFORM_002",
        name = "MISSING_DEPENDENCY",
        message_zh = "缺少依赖",
        message_en = "Missing dependency",
        hint_zh = "请安装必要的依赖库",
        hint_en = "Please install required dependencies"
    },
    -- =========================================================================
    -- 业务错误 (BIZ_*) - 业务逻辑相关错误
    -- =========================================================================

    ["BIZ_001"] = {
        category = _M.Category.BUSINESS,
        code = "BIZ_001",
        name = "INVALID_INPUT",
        message_zh = "输入无效",
        message_en = "Invalid input",
        hint_zh = "请检查输入数据",
        hint_en = "Please check input data"
    },

    ["BIZ_002"] = {
        category = _M.Category.BUSINESS,
        code = "BIZ_002",
        name = "LIMIT_EXCEEDED",
        message_zh = "超出限制",
        message_en = "Limit exceeded",
        hint_zh = "请降低操作频率或等待",
        hint_en = "Please reduce operation frequency or wait"
    },

    ["BIZ_003"] = {
        category = _M.Category.BUSINESS,
        code = "BIZ_003",
        name = "OPERATION_NOT_ALLOWED",
        message_zh = "操作不允许",
        message_en = "Operation not allowed",
        hint_zh = "当前状态下不允许此操作",
        hint_en = "Operation not allowed in current state"
    },
}
--============================================================================
-- 错误码快捷访问
--============================================================================
-- 为每个错误码创建快捷别名
for code, def in pairs(ErrorCodes) do
    _M[code] = def
    -- 驼峰命名别名
    local camel_name = def.name:gsub("_", "")
    if not _M[camel_name] then
        _M[camel_name] = def
    end
end
-- 常用错误码快捷创建
_M.INTERNAL_ERROR = ErrorCodes.SYS_001
_M.FILE_NOT_FOUND = ErrorCodes.FILE_001
_M.CONNECTION_FAILED = ErrorCodes.CONN_001
_M.TIMEOUT = ErrorCodes.TIMEOUT_001
_M.INVALID_CREDENTIALS = ErrorCodes.AUTH_001
--============================================================================
-- 工具函数
--============================================================================
--- 获取错误码定义
---@param code string 错误码
---@return table|nil 错误码定义
function _M.get(code)
    return ErrorCodes[code]
end
--- 检查是否为已知错误码
---@param code string 错误码
---@return boolean
function _M.is_known(code)
    return ErrorCodes[code] ~= nil
end
--- 获取错误消息
---@param code string 错误码
---@param lang string 语言: "zh" 或 "en"
---@return string 错误消息
function _M.get_message(code, lang)
    lang = lang or "zh"
    local def = ErrorCodes[code]
    if not def then
        return "Unknown error: " .. code
    end
    return lang == "en" and def.message_en or def.message_zh
end
--- 获取错误提示
---@param code string 错误码
---@param lang string 语言: "zh" 或 "en"
---@return string 错误提示
function _M.get_hint(code, lang)
    lang = lang or "zh"
    local def = ErrorCodes[code]
    if not def then
        return ""
    end
    return lang == "en" and def.hint_en or def.hint_zh
end
--- 按分类获取错误码
---@param category string 分类
---@return table 错误码列表
function _M.by_category(category)
    local result = {}
    for _, def in pairs(ErrorCodes) do
        if def.category == category then
            table.insert(result, def)
        end
    end
    return result
end
--- 获取所有错误码
---@return table
function _M.all()
    return ErrorCodes
end
--- 获取错误码数量
---@return number
function _M.count()
    local count = 0
    for _ in pairs(ErrorCodes) do
        count = count + 1
    end
    return count
end
--============================================================================
-- 模块导出
--============================================================================
return _M
