--[[
    XYuan Core - 错误码定义
    统一的错误码和错误消息定义
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 错误码范围
--------------------------------------------------------------------------------

_M.RANGE = {
    SYSTEM      = {1000, 1999},   -- 系统错误
    NETWORK     = {2000, 2999},  -- 网络错误
    PROTOCOL    = {3000, 3999},  -- 协议错误
    STORAGE     = {4000, 4999},  -- 存储错误
    AUTH        = {5000, 5999},  -- 认证错误
    CONFIG      = {6000, 6999},  -- 配置错误
    VALIDATION  = {7000, 7999},  -- 验证错误
    USER        = {8000, 8999},  -- 用户错误
    INTERNAL    = {9000, 9999},  -- 内部错误
}

--------------------------------------------------------------------------------
-- 错误码定义
--------------------------------------------------------------------------------

_M.CODES = {
    -- 系统错误 (1000-1999)
    SYS_SUCCESS           = 1000,
    SYS_UNKNOWN           = 1001,
    SYS_NOT_IMPLEMENTED   = 1002,
    SYS_OUT_OF_MEMORY     = 1003,
    SYS_PERMISSION_DENIED = 1004,
    SYS_FILE_NOT_FOUND    = 1005,
    SYS_DIR_NOT_FOUND     = 1006,
    SYS_FILE_EXISTS       = 1007,
    SYS_INVALID_PATH      = 1008,
    SYS_IO_ERROR          = 1009,
    SYS_TIMEOUT           = 1010,
    SYS_INTERRUPTED       = 1011,
    SYS_RESOURCE_BUSY     = 1012,
    SYS_TOO_MANY_FILES    = 1013,

    -- 网络错误 (2000-2999)
    NET_SUCCESS           = 2000,
    NET_CONNECT_FAILED    = 2001,
    NET_CONNECT_TIMEOUT   = 2002,
    NET_SEND_FAILED       = 2003,
    NET_RECV_FAILED       = 2004,
    NET_DNS_FAILED        = 2005,
    NET_DNS_NOT_FOUND     = 2006,
    NET_SSL_FAILED        = 2007,
    NET_SSL_VERIFY_FAILED = 2008,
    NET_CONNECTION_CLOSED = 2009,
    NET_PROXY_ERROR       = 2010,
    NET_HOST_UNREACHABLE  = 2011,
    NET_NET_UNREACHABLE   = 2012,
    NET_RESET             = 2013,
    NET_REFUSED           = 2014,
    NET_TOO_MANY_REDIRS    = 2015,
    NET_REQUEST_TOO_LARGE = 2016,
    NET_RESPONSE_TOO_LARGE = 2017,

    -- 协议错误 (3000-3999)
    PROT_SUCCESS          = 3000,
    PROT_INVALID_RESPONSE = 3001,
    PROT_UNEXPECTED_CMD   = 3002,
    PROT_BAD_sequence     = 3003,
    PROT_IMAP_BAD         = 3004,
    PROT_IMAP_BYE         = 3005,
    PROT_SMTP_ERROR       = 3006,
    PROT_SMTP_AUTH_FAILED = 3007,
    PROT_POP3_ERROR       = 3008,
    PROT_PARSE_ERROR      = 3009,
    PROT_ENCODE_ERROR     = 3010,
    PROT_DECODE_ERROR     = 3011,
    PROT_INVALID_MIME     = 3012,
    PROT_INVALID_HEADER   = 3013,

    -- 存储错误 (4000-4999)
    STO_SUCCESS           = 4000,
    STO_OPEN_FAILED       = 4001,
    STO_READ_FAILED       = 4002,
    STO_WRITE_FAILED      = 4003,
    STO_DELETE_FAILED     = 4004,
    STO_MKDIR_FAILED      = 4005,
    STO_RMDIR_FAILED      = 4006,
    STO_LOCK_FAILED       = 4007,
    STO_CORRUPT           = 4008,
    STO_FULL              = 4009,
    STO_QUOTA_EXCEEDED    = 4010,
    STO_NOT_FOUND         = 4011,
    STO_ALREADY_EXISTS    = 4012,
    STO_INVALID_FORMAT    = 4013,

    -- 认证错误 (5000-5999)
    AUTH_SUCCESS          = 5000,
    AUTH_FAILED           = 5001,
    AUTH_INVALID_USER     = 5002,
    AUTH_INVALID_PASS     = 5003,
    AUTH_TOKEN_EXPIRED    = 5004,
    AUTH_TOKEN_INVALID    = 5005,
    AUTH_TOKEN_REQUIRED   = 5006,
    AUTH_2FA_REQUIRED     = 5007,
    AUTH_2FA_FAILED       = 5008,
    AUTH_ACCESS_DENIED    = 5009,
    AUTH_ACCOUNT_LOCKED   = 5010,
    AUTH_ACCOUNT_DISABLED = 5011,
    AUTH_OAUTH_FAILED     = 5012,
    AUTH_OAUTH_REVOKED    = 5013,

    -- 配置错误 (6000-6999)
    CFG_SUCCESS           = 6000,
    CFG_NOT_FOUND         = 6001,
    CFG_INVALID_FORMAT   = 6002,
    CFG_INVALID_VALUE     = 6003,
    CFG_MISSING_REQUIRED = 6004,
    CFG_READ_FAILED       = 6005,
    CFG_WRITE_FAILED      = 6006,
    CFG_SCHEMA_MISMATCH   = 6007,
    CFG_ENV_VAR_ERROR     = 6008,

    -- 验证错误 (7000-7999)
    VAL_SUCCESS           = 7000,
    VAL_INVALID_EMAIL     = 7001,
    VAL_INVALID_HOST      = 7002,
    VAL_INVALID_PORT      = 7003,
    VAL_INVALID_URL       = 7004,
    VAL_INVALID_DATE      = 7005,
    VAL_TOO_SHORT         = 7006,
    VAL_TOO_LONG          = 7007,
    VAL_FORMAT_ERROR      = 7008,
    VAL_TYPE_MISMATCH     = 7009,
    VAL_OUT_OF_RANGE      = 7010,
    VAL_PATTERN_MISMATCH  = 7011,

    -- 用户错误 (8000-8999)
    USR_SUCCESS           = 8000,
    USR_CANCELLED         = 8001,
    USR_INVALID_INPUT     = 8002,
    USR_OPERATION_FAILED  = 8003,
    USR_QUOTA_EXCEEDED    = 8004,
    USR_RATE_LIMITED      = 8005,
    USR_NOT_SUPPORTED     = 8006,
    USR_DEPRECATED        = 8007,
    USR_CONFIRM_REQUIRED  = 8008,

    -- 内部错误 (9000-9999)
    INT_SUCCESS           = 9000,
    INT_ASSERTION_FAILED  = 9001,
    INT_UNREACHABLE       = 9002,
    INT_NOT_INITIALIZED   = 9003,
    INT_ALREADY_RUNNING   = 9004,
    INT_STOPPED           = 9005,
    INT_CONFLICT          = 9006,
    INT_CIRCULAR_REF      = 9007,
    INT_PANIC             = 9008,
}

--------------------------------------------------------------------------------
-- 错误消息
--------------------------------------------------------------------------------

_M.MESSAGES = {
    [_M.CODES.SYS_SUCCESS]          = "操作成功",
    [_M.CODES.SYS_UNKNOWN]           = "未知错误",
    [_M.CODES.SYS_NOT_IMPLEMENTED]   = "功能未实现",
    [_M.CODES.SYS_OUT_OF_MEMORY]     = "内存不足",
    [_M.CODES.SYS_PERMISSION_DENIED] = "权限不足",
    [_M.CODES.SYS_FILE_NOT_FOUND]    = "文件不存在",
    [_M.CODES.SYS_DIR_NOT_FOUND]     = "目录不存在",
    [_M.CODES.SYS_FILE_EXISTS]       = "文件已存在",
    [_M.CODES.SYS_INVALID_PATH]      = "无效路径",
    [_M.CODES.SYS_IO_ERROR]          = "I/O 错误",
    [_M.CODES.SYS_TIMEOUT]           = "操作超时",
    [_M.CODES.SYS_INTERRUPTED]       = "操作被中断",
    [_M.CODES.SYS_RESOURCE_BUSY]    = "资源忙碌中",
    [_M.CODES.SYS_TOO_MANY_FILES]    = "打开文件过多",

    [_M.CODES.NET_SUCCESS]           = "网络操作成功",
    [_M.CODES.NET_CONNECT_FAILED]    = "连接失败",
    [_M.CODES.NET_CONNECT_TIMEOUT]   = "连接超时",
    [_M.CODES.NET_SEND_FAILED]        = "发送数据失败",
    [_M.CODES.NET_RECV_FAILED]       = "接收数据失败",
    [_M.CODES.NET_DNS_FAILED]        = "DNS 解析失败",
    [_M.CODES.NET_DNS_NOT_FOUND]     = "域名未找到",
    [_M.CODES.NET_SSL_FAILED]        = "SSL 握手失败",
    [_M.CODES.NET_SSL_VERIFY_FAILED] = "SSL 证书验证失败",
    [_M.CODES.NET_CONNECTION_CLOSED]  = "连接已关闭",
    [_M.CODES.NET_PROXY_ERROR]       = "代理服务器错误",
    [_M.CODES.NET_HOST_UNREACHABLE]  = "主机不可达",
    [_M.CODES.NET_NET_UNREACHABLE]   = "网络不可达",
    [_M.CODES.NET_RESET]             = "连接被重置",
    [_M.CODES.NET_REFUSED]           = "连接被拒绝",
    [_M.CODES.NET_TOO_MANY_REDIRS]   = "重定向次数过多",
    [_M.CODES.NET_REQUEST_TOO_LARGE] = "请求数据过大",
    [_M.CODES.NET_RESPONSE_TOO_LARGE] = "响应数据过大",

    [_M.CODES.PROT_SUCCESS]          = "协议操作成功",
    [_M.CODES.PROT_INVALID_RESPONSE] = "无效的协议响应",
    [_M.CODES.PROT_UNEXPECTED_CMD]   = "意外的协议命令",
    [_M.CODES.PROT_BAD_SEQUENCE]     = "协议序列错误",
    [_M.CODES.PROT_IMAP_BAD]         = "IMAP 命令错误",
    [_M.CODES.PROT_IMAP_BYE]         = "IMAP 服务器关闭连接",
    [_M.CODES.PROT_SMTP_ERROR]       = "SMTP 协议错误",
    [_M.CODES.PROT_SMTP_AUTH_FAILED] = "SMTP 认证失败",
    [_M.CODES.PROT_POP3_ERROR]       = "POP3 协议错误",
    [_M.CODES.PROT_PARSE_ERROR]      = "解析错误",
    [_M.CODES.PROT_ENCODE_ERROR]     = "编码错误",
    [_M.CODES.PROT_DECODE_ERROR]     = "解码错误",
    [_M.CODES.PROT_INVALID_MIME]      = "无效的 MIME 格式",
    [_M.CODES.PROT_INVALID_HEADER]   = "无效的邮件头",

    [_M.CODES.STO_SUCCESS]           = "存储操作成功",
    [_M.CODES.STO_OPEN_FAILED]       = "打开存储失败",
    [_M.CODES.STO_READ_FAILED]       = "读取存储失败",
    [_M.CODES.STO_WRITE_FAILED]      = "写入存储失败",
    [_M.CODES.STO_DELETE_FAILED]     = "删除存储失败",
    [_M.CODES.STO_MKDIR_FAILED]      = "创建目录失败",
    [_M.CODES.STO_RMDIR_FAILED]      = "删除目录失败",
    [_M.CODES.STO_LOCK_FAILED]       = "获取锁失败",
    [_M.CODES.STO_CORRUPT]           = "存储数据损坏",
    [_M.CODES.STO_FULL]              = "存储空间已满",
    [_M.CODES.STO_QUOTA_EXCEEDED]    = "超出存储配额",
    [_M.CODES.STO_NOT_FOUND]         = "数据未找到",
    [_M.CODES.STO_ALREADY_EXISTS]    = "数据已存在",
    [_M.CODES.STO_INVALID_FORMAT]    = "无效的数据格式",

    [_M.CODES.AUTH_SUCCESS]          = "认证成功",
    [_M.CODES.AUTH_FAILED]           = "认证失败",
    [_M.CODES.AUTH_INVALID_USER]     = "无效的用户名",
    [_M.CODES.AUTH_INVALID_PASS]     = "无效的密码",
    [_M.CODES.AUTH_TOKEN_EXPIRED]    = "认证令牌已过期",
    [_M.CODES.AUTH_TOKEN_INVALID]    = "无效的认证令牌",
    [_M.CODES.AUTH_TOKEN_REQUIRED]   = "需要认证令牌",
    [_M.CODES.AUTH_2FA_REQUIRED]     = "需要二次验证",
    [_M.CODES.AUTH_2FA_FAILED]       = "二次验证失败",
    [_M.CODES.AUTH_ACCESS_DENIED]    = "访问被拒绝",
    [_M.CODES.AUTH_ACCOUNT_LOCKED]   = "账户已被锁定",
    [_M.CODES.AUTH_ACCOUNT_DISABLED] = "账户已被禁用",
    [_M.CODES.AUTH_OAUTH_FAILED]     = "OAuth 认证失败",
    [_M.CODES.AUTH_OAUTH_REVOKED]    = "OAuth 授权已撤销",

    [_M.CODES.CFG_SUCCESS]           = "配置操作成功",
    [_M.CODES.CFG_NOT_FOUND]         = "配置文件未找到",
    [_M.CODES.CFG_INVALID_FORMAT]    = "无效的配置格式",
    [_M.CODES.CFG_INVALID_VALUE]      = "无效的配置值",
    [_M.CODES.CFG_MISSING_REQUIRED]  = "缺少必需的配置项",
    [_M.CODES.CFG_READ_FAILED]        = "读取配置失败",
    [_M.CODES.CFG_WRITE_FAILED]       = "写入配置失败",
    [_M.CODES.CFG_SCHEMA_MISMATCH]   = "配置与 Schema 不匹配",
    [_M.CODES.CFG_ENV_VAR_ERROR]      = "环境变量配置错误",

    [_M.CODES.VAL_SUCCESS]           = "验证成功",
    [_M.CODES.VAL_INVALID_EMAIL]     = "无效的邮箱地址",
    [_M.CODES.VAL_INVALID_HOST]      = "无效的主机名",
    [_M.CODES.VAL_INVALID_PORT]      = "无效的端口号",
    [_M.CODES.VAL_INVALID_URL]       = "无效的 URL",
    [_M.CODES.VAL_INVALID_DATE]      = "无效的日期格式",
    [_M.CODES.VAL_TOO_SHORT]         = "值太短",
    [_M.CODES.VAL_TOO_LONG]          = "值太长",
    [_M.CODES.VAL_FORMAT_ERROR]       = "格式错误",
    [_M.CODES.VAL_TYPE_MISMATCH]     = "类型不匹配",
    [_M.CODES.VAL_OUT_OF_RANGE]      = "超出范围",
    [_M.CODES.VAL_PATTERN_MISMATCH] = "模式不匹配",

    [_M.CODES.USR_SUCCESS]           = "操作成功",
    [_M.CODES.USR_CANCELLED]          = "操作已取消",
    [_M.CODES.USR_INVALID_INPUT]     = "无效的输入",
    [_M.CODES.USR_OPERATION_FAILED]  = "操作失败",
    [_M.CODES.USR_QUOTA_EXCEEDED]    = "超出配额",
    [_M.CODES.USR_RATE_LIMITED]       = "操作过于频繁",
    [_M.CODES.USR_NOT_SUPPORTED]     = "不支持的操作",
    [_M.CODES.USR_DEPRECATED]        = "已弃用的功能",
    [_M.CODES.USR_CONFIRM_REQUIRED]  = "需要确认",

    [_M.CODES.INT_SUCCESS]           = "内部操作成功",
    [_M.CODES.INT_ASSERTION_FAILED]  = "断言失败",
    [_M.CODES.INT_UNREACHABLE]        = "不可达的代码",
    [_M.CODES.INT_NOT_INITIALIZED]   = "未初始化",
    [_M.CODES.INT_ALREADY_RUNNING]   = "已经在运行",
    [_M.CODES.INT_STOPPED]           = "已停止",
    [_M.CODES.INT_CONFLICT]          = "资源冲突",
    [_M.CODES.INT_CIRCULAR_REF]      = "循环引用",
    [_M.CODES.INT_PANIC]             = "严重错误",
}

--------------------------------------------------------------------------------
-- 辅助函数
--------------------------------------------------------------------------------

--[[
    获取错误码名称
    @param code number 错误码
    @return string
]]
function _M.get_name(code)
    for name, c in pairs(_M.CODES) do
        if c == code then
            return name
        end
    end
    return "UNKNOWN"
end

--[[
    获取错误消息
    @param code number 错误码
    @param default string 默认消息
    @return string
]]
function _M.get_message(code, default)
    return _M.MESSAGES[code] or default or "未知错误"
end

--[[
    获取错误范围
    @param code number 错误码
    @return string|nil
]]
function _M.get_range(code)
    for name, range in pairs(_M.RANGE) do
        if code >= range[1] and code <= range[2] then
            return name
        end
    end
    return nil
end

--[[
    检查是否成功
    @param code number 错误码
    @return boolean
]]
function _M.is_success(code)
    return code % 1000 == 0
end

--[[
    检查是否应该重试
    @param code number 错误码
    @return boolean
]]
function _M.is_retryable(code)
    local retryable = {
        [_M.CODES.SYS_TIMEOUT] = true,
        [_M.CODES.SYS_RESOURCE_BUSY] = true,
        [_M.CODES.NET_CONNECT_TIMEOUT] = true,
        [_M.CODES.NET_CONNECTION_CLOSED] = true,
        [_M.CODES.NET_RESET] = true,
        [_M.CODES.STO_LOCK_FAILED] = true,
    }
    return retryable[code] == true
end

return _M
