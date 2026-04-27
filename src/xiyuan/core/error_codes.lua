--[[
    Error Codes Module
    错误码模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides unified error code system with internationalization support
    提供统一的错误码系统，支持国际化
]]
local _M = {}
-- ============================================================================
-- Error Code Definitions
-- 错误码定义
-- ============================================================================
-- Error code categories (Lua 5.5 const)
-- 错误码分类
local ErrorCategory = {
    CONNECTION = "CONN",   -- Connection errors / 连接错误
    TIMEOUT = "TIMEOUT",   -- Timeout errors / 超时错误
    AUTH = "AUTH",         -- Authentication errors / 认证错误
    PROTOCOL = "PROTO",    -- Protocol errors / 协议错误
    PARSE = "PARSE",       -- Parse errors / 解析错误
    DISK = "DISK",         -- Disk/storage errors / 磁盘/存储错误
    PERMISSION = "PERM",   -- Permission errors / 权限错误
    NETWORK = "NET",        -- Network errors / 网络错误
    SYSTEM = "SYS",        -- System errors / 系统错误
    VALIDATION = "VAL",    -- Validation errors / 验证错误
    MAIL = "MAIL",         -- Mail operation errors / 邮件操作错误
    SMTP = "SMTP",         -- SMTP specific errors / SMTP特定错误
    IMAP = "IMAP",        -- IMAP specific errors / IMAP特定错误
    POP3 = "POP3",        -- POP3 specific errors / POP3特定错误
    CONFIG = "CFG",        -- Configuration errors / 配置错误
    CRYPTO = "CRYPTO"      -- Cryptography errors / 加密错误
}
-- Predefined error codes with descriptions
-- 预定义错误码及其描述
local ErrorCodes = {
    -- Connection errors (CONN_xxx)
    -- 连接错误
    ["CONN_001"] = {
        category = ErrorCategory.CONNECTION,
        message_zh = "无法建立网络连接",
        message_en = "Failed to establish network connection",
        hint_zh = "请检查网络连接和服务器地址是否正确",
        hint_en = "Please check your network connection and server address"
    },
    ["CONN_002"] = {
        category = ErrorCategory.CONNECTION,
        message_zh = "连接被服务器拒绝",
        message_en = "Connection refused by server",
        hint_zh = "请确认服务器端口号是否正确，服务是否运行",
        hint_en = "Please verify the server port and ensure the service is running"
    },
    ["CONN_003"] = {
        category = ErrorCategory.CONNECTION,
        message_zh = "连接已重置",
        message_en = "Connection reset by peer",
        hint_zh = "可能是服务器主动断开，请稍后重试",
        hint_en = "Server may have terminated the connection, please retry later"
    },
    ["CONN_004"] = {
        category = ErrorCategory.CONNECTION,
        message_zh = "网络不可达",
        message_en = "Network is unreachable",
        hint_zh = "请检查网络配置和防火墙设置",
        hint_en = "Please check network configuration and firewall settings"
    },
    ["CONN_005"] = {
        category = ErrorCategory.CONNECTION,
        message_zh = "连接地址正在使用中",
        message_en = "Address already in use",
        hint_zh = "请等待或更换端口",
        hint_en = "Please wait or use a different port"
    },

    -- Timeout errors (TIMEOUT_xxx)
    -- 超时错误
    ["TIMEOUT_001"] = {
        category = ErrorCategory.TIMEOUT,
        message_zh = "操作超时",
        message_en = "Operation timeout",
        hint_zh = "服务器响应时间过长，请检查网络或增加超时时间",
        hint_en = "Server response is slow, please check network or increase timeout"
    },
    ["TIMEOUT_002"] = {
        category = ErrorCategory.TIMEOUT,
        message_zh = "读取数据超时",
        message_en = "Read operation timeout",
        hint_zh = "数据传输中断，请检查网络稳定性",
        hint_en = "Data transfer interrupted, please check network stability"
    },
    ["TIMEOUT_003"] = {
        category = ErrorCategory.TIMEOUT,
        message_zh = "写入数据超时",
        message_en = "Write operation timeout",
        hint_zh = "数据发送失败，请检查网络连接",
        hint_en = "Failed to send data, please check network connection"
    },
    ["TIMEOUT_004"] = {
        category = ErrorCategory.TIMEOUT,
        message_zh = "认证超时",
        message_en = "Authentication timeout",
        hint_zh = "认证过程过长，可能是服务器负载过高",
        hint_en = "Authentication taking too long, server may be overloaded"
    },

    -- Authentication errors (AUTH_xxx)
    -- 认证错误
    ["AUTH_001"] = {
        category = ErrorCategory.AUTH,
        message_zh = "用户名或密码错误",
        message_en = "Invalid username or password",
        hint_zh = "请确认凭据是否正确",
        hint_en = "Please verify your credentials"
    },
    ["AUTH_002"] = {
        category = ErrorCategory.AUTH,
        message_zh = "认证方式不支持",
        message_en = "Unsupported authentication method",
        hint_zh = "请使用支持的认证方式（如LOGIN、PLAIN、CRAM-MD5）",
        hint_en = "Please use a supported auth method (LOGIN, PLAIN, CRAM-MD5)"
    },
    ["AUTH_003"] = {
        category = ErrorCategory.AUTH,
        message_zh = "OAuth认证失败",
        message_en = "OAuth authentication failed",
        hint_zh = "请刷新OAuth令牌或重新授权",
        hint_en = "Please refresh OAuth token or re-authorize"
    },
    ["AUTH_004"] = {
        category = ErrorCategory.AUTH,
        message_zh = "账户已被锁定",
        message_en = "Account is locked",
        hint_zh = "请稍后重试或联系管理员",
        hint_en = "Please wait or contact administrator"
    },
    ["AUTH_005"] = {
        category = ErrorCategory.AUTH,
        message_zh = "Token已过期",
        message_en = "Token expired",
        hint_zh = "请重新获取访问令牌",
        hint_en = "Please obtain a new access token"
    },

    -- Protocol errors (PROTO_xxx)
    -- 协议错误
    ["PROTO_001"] = {
        category = ErrorCategory.PROTOCOL,
        message_zh = "协议版本不兼容",
        message_en = "Incompatible protocol version",
        hint_zh = "请升级到支持的协议版本",
        hint_en = "Please upgrade to a supported protocol version"
    },
    ["PROTO_002"] = {
        category = ErrorCategory.PROTOCOL,
        message_zh = "协议响应格式错误",
        message_en = "Invalid protocol response format",
        hint_zh = "服务器响应不符合协议规范",
        hint_en = "Server response does not conform to protocol specification"
    },
    ["PROTO_003"] = {
        category = ErrorCategory.PROTOCOL,
        message_zh = "SMTP命令被拒绝",
        message_en = "SMTP command rejected",
        hint_zh = "服务器不支持该命令或命令格式错误",
        hint_en = "Server does not support this command or format is incorrect"
    },
    ["PROTO_004"] = {
        category = ErrorCategory.PROTOCOL,
        message_zh = "服务器响应异常",
        message_en = "Unexpected server response",
        hint_zh = "服务器返回了意外响应",
        hint_en = "Server returned an unexpected response"
    },

    -- Parse errors (PARSE_xxx)
    -- 解析错误
    ["PARSE_001"] = {
        category = ErrorCategory.PARSE,
        message_zh = "邮件内容解析失败",
        message_en = "Failed to parse mail content",
        hint_zh = "邮件格式可能损坏或不标准",
        hint_en = "Mail format may be corrupted or non-standard"
    },
    ["PARSE_002"] = {
        category = ErrorCategory.PARSE,
        message_zh = "MIME结构解析失败",
        message_en = "Failed to parse MIME structure",
        hint_zh = "MIME消息结构不完整或损坏",
        hint_en = "MIME message structure is incomplete or corrupted"
    },
    ["PARSE_003"] = {
        category = ErrorCategory.PARSE,
        message_zh = "字符编码转换失败",
        message_en = "Character encoding conversion failed",
        hint_zh = "邮件使用的字符编码不支持",
        hint_en = "Character encoding used in mail is not supported"
    },
    ["PARSE_004"] = {
        category = ErrorCategory.PARSE,
        message_zh = "日期格式解析失败",
        message_en = "Failed to parse date format",
        hint_zh = "日期格式不符合RFC 2822规范",
        hint_en = "Date format does not conform to RFC 2822"
    },

    -- Disk errors (DISK_xxx)
    -- 磁盘错误
    ["DISK_001"] = {
        category = ErrorCategory.DISK,
        message_zh = "磁盘空间不足",
        message_en = "Disk space is full",
        hint_zh = "请清理磁盘空间或扩容",
        hint_en = "Please clean up disk space or expand storage"
    },
    ["DISK_002"] = {
        category = ErrorCategory.DISK,
        message_zh = "无法创建文件",
        message_en = "Failed to create file",
        hint_zh = "可能是权限不足或路径不存在",
        hint_en = "May be due to insufficient permissions or invalid path"
    },
    ["DISK_003"] = {
        category = ErrorCategory.DISK,
        message_zh = "无法写入文件",
        message_en = "Failed to write file",
        hint_zh = "可能是磁盘满或文件被锁定",
        hint_en = "May be due to disk full or file is locked"
    },
    ["DISK_004"] = {
        category = ErrorCategory.DISK,
        message_zh = "文件读取失败",
        message_en = "Failed to read file",
        hint_zh = "文件可能不存在或已损坏",
        hint_en = "File may not exist or is corrupted"
    },

    -- Permission errors (PERM_xxx)
    -- 权限错误
    ["PERM_001"] = {
        category = ErrorCategory.PERMISSION,
        message_zh = "权限不足",
        message_en = "Insufficient permissions",
        hint_zh = "请使用具有足够权限的账户",
        hint_en = "Please use an account with sufficient permissions"
    },
    ["PERM_002"] = {
        category = ErrorCategory.PERMISSION,
        message_zh = "操作被拒绝",
        message_en = "Operation denied",
        hint_zh = "当前账户无权执行此操作",
        hint_en = "Current account has no permission to perform this operation"
    },
    ["PERM_003"] = {
        category = ErrorCategory.PERMISSION,
        message_zh = "访问被服务器拒绝",
        message_en = "Access denied by server",
        hint_zh = "请确认服务器访问策略",
        hint_en = "Please verify server access policy"
    },

    -- Network errors (NET_xxx)
    -- 网络错误
    ["NET_001"] = {
        category = ErrorCategory.NETWORK,
        message_zh = "DNS解析失败",
        message_en = "DNS resolution failed",
        hint_zh = "请检查域名是否正确或DNS服务是否可用",
        hint_en = "Please check if domain is correct or DNS service is available"
    },
    ["NET_002"] = {
        category = ErrorCategory.NETWORK,
        message_zh = "SSL/TLS握手失败",
        message_en = "SSL/TLS handshake failed",
        hint_zh = "可能是证书问题或协议不匹配",
        hint_en = "May be due to certificate issues or protocol mismatch"
    },
    ["NET_003"] = {
        category = ErrorCategory.NETWORK,
        message_zh = "证书验证失败",
        message_en = "Certificate verification failed",
        hint_zh = "请检查证书是否有效或更新根证书",
        hint_en = "Please verify certificate validity or update root certificates"
    },
    ["NET_004"] = {
        category = ErrorCategory.NETWORK,
        message_zh = "代理连接失败",
        message_en = "Proxy connection failed",
        hint_zh = "请检查代理设置是否正确",
        hint_en = "Please verify proxy settings"
    },

    -- Mail operation errors (MAIL_xxx)
    -- 邮件操作错误
    ["MAIL_001"] = {
        category = ErrorCategory.MAIL,
        message_zh = "收件人地址无效",
        message_en = "Invalid recipient address",
        hint_zh = "请检查收件人邮箱地址格式",
        hint_en = "Please verify recipient email address format"
    },
    ["MAIL_002"] = {
        category = ErrorCategory.MAIL,
        message_zh = "发件人地址无效",
        message_en = "Invalid sender address",
        hint_zh = "请检查发件人邮箱地址格式",
        hint_en = "Please verify sender email address format"
    },
    ["MAIL_003"] = {
        category = ErrorCategory.MAIL,
        message_zh = "邮件过大",
        message_en = "Mail size exceeds limit",
        hint_zh = "请减小附件大小或压缩内容",
        hint_en = "Please reduce attachment size or compress content"
    },
    ["MAIL_004"] = {
        category = ErrorCategory.MAIL,
        message_zh = "附件数量超限",
        message_en = "Too many attachments",
        hint_zh = "请减少附件数量",
        hint_en = "Please reduce number of attachments"
    },
    ["MAIL_005"] = {
        category = ErrorCategory.MAIL,
        message_zh = "邮件发送被拒绝",
        message_en = "Mail rejected by server",
        hint_zh = "可能是垃圾邮件过滤或内容违规",
        hint_en = "May be due to spam filter or policy violation"
    },

    -- SMTP specific errors
    -- SMTP特定错误
    ["SMTP_001"] = {
        category = ErrorCategory.SMTP,
        message_zh = "SMTP服务不可用",
        message_en = "SMTP service unavailable",
        hint_zh = "请检查SMTP服务器状态",
        hint_en = "Please check SMTP server status"
    },
    ["SMTP_002"] = {
        category = ErrorCategory.SMTP,
        message_zh = "邮件中继被拒绝",
        message_en = "Mail relay denied",
        hint_zh = "服务器不允许邮件中继",
        hint_en = "Server does not allow mail relay"
    },

    -- IMAP specific errors
    -- IMAP特定错误
    ["IMAP_001"] = {
        category = ErrorCategory.IMAP,
        message_zh = "邮箱文件夹不存在",
        message_en = "Mailbox folder does not exist",
        hint_zh = "请先创建文件夹",
        hint_en = "Please create the folder first"
    },
    ["IMAP_002"] = {
        category = ErrorCategory.IMAP,
        message_zh = "消息ID不存在",
        message_en = "Message ID does not exist",
        hint_zh = "该邮件可能已被删除",
        hint_en = "The message may have been deleted"
    },

    -- Configuration errors
    -- 配置错误
    ["CFG_001"] = {
        category = ErrorCategory.CONFIG,
        message_zh = "配置文件不存在",
        message_en = "Configuration file not found",
        hint_zh = "请创建配置文件或指定正确路径",
        hint_en = "Please create config file or specify correct path"
    },
    ["CFG_002"] = {
        category = ErrorCategory.CONFIG,
        message_zh = "配置项缺失",
        message_en = "Required configuration missing",
        hint_zh = "请提供必要的配置项",
        hint_en = "Please provide required configuration items"
    },
    ["CFG_003"] = {
        category = ErrorCategory.CONFIG,
        message_zh = "配置项格式错误",
        message_en = "Invalid configuration format",
        hint_zh = "请检查配置项的值和格式",
        hint_en = "Please verify configuration values and formats"
    },

    -- Crypto errors
    -- 加密错误
    ["CRYPTO_001"] = {
        category = ErrorCategory.CRYPTO,
        message_zh = "加密失败",
        message_en = "Encryption failed",
        hint_zh = "请检查密钥是否正确",
        hint_en = "Please verify encryption key"
    },
    ["CRYPTO_002"] = {
        category = ErrorCategory.CRYPTO,
        message_zh = "解密失败",
        message_en = "Decryption failed",
        hint_zh = "可能是密钥错误或数据损坏",
        hint_en = "May be due to wrong key or corrupted data"
    },
    ["CRYPTO_003"] = {
        category = ErrorCategory.CRYPTO,
        message_zh = "密钥无效",
        message_en = "Invalid key",
        hint_zh = "请检查密钥长度和格式",
        hint_en = "Please verify key length and format"
    }
}
-- ============================================================================
-- Error Class
-- Error class for structured error information
-- 错误类，用于结构化错误信息
-- ============================================================================
-- Error metatable for error objects
-- 错误对象元表
local Error_mt
Error_mt = {
    __tostring = function(self)
        return self:to_string()
    end,
    __concat = function(self, other)
        return tostring(self) .. tostring(other)
    end,
    __eq = function(self, other)
        if getmetatable(other) == Error_mt then
            return self.code == other.code
        end
        return false
    end
}
--[[
    Create a new error object
    创建新的错误对象
    @param code string Error code / 错误码
    @param message string Optional custom message / 可选自定义消息
    @param context table Optional context information / 可选上下文信息
    @return table Error object / 错误对象
]]
local function new_error(code, message, context)
    local err_def = ErrorCodes[code]

    local err = {
        -- Error code / 错误码
        code = code,
        -- Error category / 错误类别
        category = err_def and err_def.category or ErrorCategory.SYSTEM,
        -- English message / 英文消息
        message_en = err_def and err_def.message_en or "Unknown error",
        -- Chinese message / 中文消息
        message_zh = err_def and err_def.message_zh or "未知错误",
        -- Custom message override / 自定义消息覆盖
        message_custom = message,
        -- English hint / 英文提示
        hint_en = err_def and err_def.hint_en or nil,
        -- Chinese hint / 中文提示
        hint_zh = err_def and err_def.hint_zh or nil,
        -- Context information / 上下文信息
        context = context or {},
        -- Original error (wrapped) / 原始错误（包装）
        cause = nil,
        -- Timestamp / 时间戳
        timestamp = os.time(),
        -- Stack trace / 堆栈跟踪
        stack = debug.traceback("", 2)
    }

    setmetatable(err, Error_mt)

    -- Add methods
    -- 添加方法
    err.is_retryable = function(self)
        -- Check if error is retryable / 检查错误是否可重试
        local retryable_codes = {
            "CONN_001", "CONN_003", "CONN_004",  -- Connection issues / 连接问题
            "TIMEOUT_001", "TIMEOUT_002", "TIMEOUT_003",  -- Timeouts / 超时
            "NET_001", "NET_004",  -- Network issues / 网络问题
            "DISK_002", "DISK_003", "DISK_004"  -- Temporary disk issues / 临时磁盘问题
        }
        for _, c in ipairs(retryable_codes) do
            if self.code == c then
                return true
            end
        end
        return false
    end

    err.get_message = function(self, locale)
        locale = locale or "zh_CN"
        if self.message_custom then
            return self.message_custom
        end
        if locale == "en_US" then
            return self.message_en
        end
        return self.message_zh
    end

    err.get_hint = function(self, locale)
        locale = locale or "zh_CN"
        if locale == "en_US" then
            return self.hint_en
        end
        return self.hint_zh
    end

    err.to_string = function(self)
        local msg = self:get_message()
        local hint = self:get_hint()
        local str = string.format("[%s] %s", self.code, msg)
        if hint then
            str = str .. " | " .. hint
        end
        if next(self.context) then
            str = str .. " | Context: " .. _M.dump_context(self.context)
        end
        return str
    end

    err.to_table = function(self)
        return {
            code = self.code,
            category = self.category,
            message = self.message_custom or self.message_zh,
            message_en = self.message_en,
            message_zh = self.message_zh,
            hint = self.hint_zh,
            hint_en = self.hint_en,
            context = self.context,
            cause = self.cause and self.cause:to_table() or nil,
            timestamp = self.timestamp,
            retryable = self:is_retryable()
        }
    end

    err.add_context = function(self, key, value)
        self.context[key] = value
        return self
    end

    err.wrap = function(self, original_error)
        self.cause = original_error
        return self
    end

    return err
end
-- ============================================================================
-- Module-level Configuration
-- 模块级配置
-- ============================================================================
-- Current locale / 当前语言
local current_locale = "zh_CN"
-- Callback for logging errors / 错误日志回调
local log_callback = nil
-- ============================================================================
-- Public API
-- ============================================================================
--[[
    Set the current locale
    设置当前语言
    @param locale string Locale code (zh_CN or en_US) / 语言代码
]]
function _M.set_locale(locale)
    if locale == "zh_CN" or locale == "en_US" then
        current_locale = locale
    end
end
--[[
    Get the current locale
    获取当前语言
    @return string Current locale / 当前语言
]]
function _M.get_locale()
    return current_locale
end
--[[
    Set error log callback
    设置错误日志回调
    @param callback function Callback function(error_obj) / 回调函数
]]
function _M.set_log_callback(callback)
    log_callback = callback
end
--[[
    Create an error object
    创建错误对象
    @param code string Error code / 错误码
    @param message string Optional custom message / 可选自定义消息
    @param context table Optional context / 可选上下文
    @return table Error object / 错误对象
]]
function _M.new(code, message, context)
    local err = new_error(code, message, context)

    -- Log error if callback is set / 如果设置了回调则记录错误
    if log_callback then
        pcall(log_callback, err)
    end

    return err
end
--[[
    Wrap a raw error (string or table) into an error object
    将原始错误（字符串或表）包装为错误对象
    @param raw_error any Raw error / 原始错误
    @param default_code string Default error code / 默认错误码
    @param context table Optional context / 可选上下文
    @return table Error object / 错误对象
]]
function _M.wrap(raw_error, default_code, context)
    -- If already an error object / 如果已经是错误对象
    if getmetatable(raw_error) == Error_mt then
        if context and next(context) then
            for k, v in pairs(context) do
                raw_error.context[k] = v
            end
        end
        return raw_error
    end

    -- Create new error from raw error / 从原始错误创建新错误
    local message = tostring(raw_error)
    local code = default_code or "SYS_001"
    local err = new_error(code, message, context)

    -- Try to extract code from error message / 尝试从错误消息提取错误码
    local extracted_code = message:match("%[([A-Z]+_%d+)%]")
    if extracted_code and ErrorCodes[extracted_code] then
        err = new_error(extracted_code, message, context)
    end

    return err
end
--[[
    Create an error with context
    创建带上下文的错误
    @param code string Error code / 错误码
    @param context table Context information / 上下文信息
    @return table Error object / 错误对象
]]
function _M.with_context(code, context)
    return new_error(code, nil, context)
end
--[[
    Check if error is retryable
    检查错误是否可重试
    @param error any Error object or code / 错误对象或错误码
    @return boolean Whether error is retryable / 是否可重试
]]
function _M.is_retryable(error)
    if getmetatable(error) == Error_mt then
        return error:is_retryable()
    elseif type(error) == "string" then
        local err_def = ErrorCodes[error]
        if err_def then
            return _M.new(error):is_retryable()
        end
    end
    return false
end
--[[
    Check if error code exists
    检查错误码是否存在
    @param code string Error code / 错误码
    @return boolean Whether code exists / 错误码是否存在
]]
function _M.code_exists(code)
    return ErrorCodes[code] ~= nil
end
--[[
    Get error definition
    获取错误码定义
    @param code string Error code / 错误码
    @return table|nil Error definition or nil / 错误定义或nil
]]
function _M.get_definition(code)
    return ErrorCodes[code]
end
--[[
    Get all error codes
    获取所有错误码
    @return table Array of all error codes / 所有错误码数组
]]
function _M.get_all_codes()
    local codes = {}
    for code, _ in pairs(ErrorCodes) do
        table.insert(codes, code)
    end
    table.sort(codes)
    return codes
end
--[[
    Get errors by category
    按类别获取错误码
    @param category string Error category / 错误类别
    @return table Array of error codes in category / 该类别的错误码数组
]]
function _M.get_by_category(category)
    local codes = {}
    for code, def in pairs(ErrorCodes) do
        if def.category == category then
            table.insert(codes, code)
        end
    end
    table.sort(codes)
    return codes
end
--[[
    Format error for display
    格式化错误用于显示
    @param error any Error object / 错误对象
    @param locale string Optional locale / 可选语言
    @return string Formatted error string / 格式化错误字符串
]]
function _M.format(error, _)
    if getmetatable(error) == Error_mt then
        return error:to_string()
    end
    return tostring(error)
end
--[[
    Dump context to string
    将上下文转储为字符串
    @param context table Context table / 上下文表
    @return string Formatted context string / 格式化的上下文字符串
]]
function _M.dump_context(context)
    local parts = {}
    for k, v in pairs(context) do
        table.insert(parts, tostring(k) .. "=" .. tostring(v))
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end
--[[
    Error categories export
    导出错误类别常量
]]
_M.Category = ErrorCategory
--[[
    Create CONN errors
    创建连接错误
]]
function _M.CONN(code_suffix, message, context)
    return _M.new("CONN_" .. code_suffix, message, context)
end
--[[
    Create TIMEOUT errors
    创建超时错误
]]
function _M.TIMEOUT(code_suffix, message, context)
    return _M.new("TIMEOUT_" .. code_suffix, message, context)
end
--[[
    Create AUTH errors
    创建认证错误
]]
function _M.AUTH(code_suffix, message, context)
    return _M.new("AUTH_" .. code_suffix, message, context)
end
--[[
    Create PROTO errors
    创建协议错误
]]
function _M.PROTO(code_suffix, message, context)
    return _M.new("PROTO_" .. code_suffix, message, context)
end
--[[
    Create PARSE errors
    创建解析错误
]]
function _M.PARSE(code_suffix, message, context)
    return _M.new("PARSE_" .. code_suffix, message, context)
end
--[[
    Create DISK errors
    创建磁盘错误
]]
function _M.DISK(code_suffix, message, context)
    return _M.new("DISK_" .. code_suffix, message, context)
end
--[[
    Create PERM errors
    创建权限错误
]]
function _M.PERM(code_suffix, message, context)
    return _M.new("PERM_" .. code_suffix, message, context)
end
return _M
