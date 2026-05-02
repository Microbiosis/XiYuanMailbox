--[[
XiYuanError.lua - XiYuan Mailbox 错误处理模块

汐源邮箱 - 潮汐之源，连接无限
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanError 错误类
-- @type XiYuanError
local XiYuanError = {}
XiYuanError.__index = XiYuanError
XiYuanError.__tostring = function(self)
    return self:to_string()
end

------------------------------------------------------------------------------
-- 依赖模块
------------------------------------------------------------------------------

local type = type
local pairs = pairs
local tostring = tostring
local pcall = pcall
local error = error

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 错误类型
XiYuanError.TYPE = {
    UNKNOWN         = "unknown_error",
    CONFIG          = "config_error",
    NETWORK         = "network_error",
    PROTOCOL        = "protocol_error",
    STORAGE         = "storage_error",
    CRYPTO          = "crypto_error",
    AUTH            = "auth_error",
    VALIDATION      = "validation_error",
    TIMEOUT         = "timeout_error",
    NOT_FOUND       = "not_found_error",
    PERMISSION      = "permission_error",
    IO              = "io_error",
}

--- 错误码
XiYuanError.CODE = {
    -- 通用错误 (1xxx)
    E_UNKNOWN       = 1000,
    E_INVALID_PARAM = 1001,
    E_INIT_FAILED   = 1002,

    -- 配置错误 (2xxx)
    E_CONFIG_LOAD    = 2001,
    E_CONFIG_PARSE  = 2002,
    E_CONFIG_SAVE   = 2003,

    -- 网络错误 (3xxx)
    E_CONNECT       = 3001,
    E_TIMEOUT       = 3002,
    E_DISCONNECT    = 3003,
    E_DNS           = 3004,

    -- 协议错误 (4xxx)
    E_PROTOCOL      = 4001,
    E_IMAP          = 4002,
    E_SMTP          = 4003,
    E_POP3          = 4004,

    -- 存储错误 (5xxx)
    E_DB            = 5001,
    E_DB_QUERY      = 5002,
    E_DB_CONNECT    = 5003,

    -- 加密错误 (6xxx)
    E_CRYPTO        = 6001,
    E_DECRYPT       = 6002,
    E_ENCRYPT       = 6003,
    E_CERT          = 6004,
}

------------------------------------------------------------------------------
-- XiYuanError 方法
------------------------------------------------------------------------------

--- 创建错误实例
-- @function new
-- @tparam string|number err_type_or_code 错误类型或错误码
-- @tparam[opt] string message 错误消息 @en Create error
-- @tparam[opt] table context 错误上下文
-- @treturn XiYuanError 错误实例
function XiYuanError.new(err_type_or_code, message, context)
    local self = setmetatable({}, XiYuanError)

    -- 确定错误类型和码
    if type(err_type_or_code) == "number" then
        self._code = err_type_or_code
        self._type = XiYuanError.TYPE.UNKNOWN
    else
        self._type = err_type_or_code or XiYuanError.TYPE.UNKNOWN
        self._code = XiYuanError.CODE.E_UNKNOWN
    end

    self._message = message or ""
    self._context = context or {}
    self._cause = nil
    self._trace = {}

    -- 生成错误描述
    self:_generate_description()

    return self
end

--- 从已有错误创建 (包装)
-- @function from
-- @tparam string|table err 原始错误
-- @tparam[opt] string context 上下文描述
-- @treturn XiYuanError 错误实例
function XiYuanError.from(err, context)
    if XiYuanError.is(err) then
        return err
    end

    local message = ""
    if type(err) == "string" then
        message = err
    elseif type(err) == "table" and err.message then
        message = err.message
    else
        message = tostring(err)
    end

    local error = XiYuanError.new(XiYuanError.TYPE.UNKNOWN, message)
    error._cause = err

    if context then
        error._message = context .. ": " .. message
    end

    return error
end

--- 生成错误描述
-- @local
function XiYuanError:_generate_description()
    local parts = {}

    -- 添加错误类型
    table.insert(parts, "[" .. self._type .. "]")

    -- 添加错误码
    table.insert(parts, "(code=" .. self._code .. ")")

    -- 添加错误消息
    if self._message and self._message ~= "" then
        table.insert(parts, self._message)
    end

    self._description = table.concat(parts, " ")
end

--- 添加上下文信息
-- @function with_context
-- @tparam string key 上下文键
-- @tparam mixed value 上下文值
-- @treturn XiYuanError self
function XiYuanError:with_context(key, value)
    self._context[key] = value
    return self
end

--- 添加调用栈跟踪
-- @function add_trace
-- @tparam string info 跟踪信息
-- @treturn XiYuanError self
function XiYuanError:add_trace(info)
    table.insert(self._trace, info)
    return self
end

--- 获取错误码
-- @function get_code
-- @treturn number 错误码
function XiYuanError:get_code()
    return self._code
end

--- 获取错误类型
-- @function get_type
-- @treturn string 错误类型
function XiYuanError:get_type()
    return self._type
end

--- 获取错误消息 @en Get error message
-- @function get_message
-- @treturn string 错误消息
function XiYuanError:get_message()
    return self._message
end

--- 获取错误描述
-- @function get_description
-- @treturn string 错误描述
function XiYuanError:get_description()
    return self._description
end

--- 获取上下文
-- @function get_context
-- @treturn table 错误上下文
function XiYuanError:get_context()
    return self._context
end

--- 获取原始错误
-- @function get_cause
-- @treturn mixed 原始错误
function XiYuanError:get_cause()
    return self._cause
end

--- 获取调用栈 @en Get error trace
-- @function get_trace
-- @treturn table 调用栈
function XiYuanError:get_trace()
    return self._trace
end

--- 转换为字符串
-- @function to_string
-- @treturn string 字符串表示
function XiYuanError:to_string()
    local parts = {self._description}

    -- 添加上下文
    local ctx_parts = {}
    for k, v in pairs(self._context) do
        table.insert(ctx_parts, k .. "=" .. tostring(v))
    end
    if #ctx_parts > 0 then
        table.insert(parts, "{" .. table.concat(ctx_parts, ", ") .. "}")
    end

    -- 添加调用栈
    if #self._trace > 0 then
        table.insert(parts, "\n  at " .. table.concat(self._trace, "\n  at "))
    end

    return table.concat(parts, " ")
end

--- 检查是否为 XiYuanError
-- @function is
-- @tparam mixed value 值
-- @treturn boolean 是 XiYuanError 返回 true
function XiYuanError.is(value)
    return type(value) == "table" and getmetatable(value) == XiYuanError
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

--- 创建配置错误
-- @function config(message, context)
function XiYuanError.config(message, context)
    return XiYuanError.new(XiYuanError.TYPE.CONFIG, message, context)
        :with_context("type", "config")
end

--- 创建网络错误
-- @function network(message, context)
function XiYuanError.network(message, context)
    return XiYuanError.new(XiYuanError.TYPE.NETWORK, message, context)
        :with_context("type", "network")
end

--- 创建协议错误
-- @function protocol(message, context)
function XiYuanError.protocol(message, context)
    return XiYuanError.new(XiYuanError.TYPE.PROTOCOL, message, context)
        :with_context("type", "protocol")
end

--- 创建存储错误
-- @function storage(message, context)
function XiYuanError.storage(message, context)
    return XiYuanError.new(XiYuanError.TYPE.STORAGE, message, context)
        :with_context("type", "storage")
end

--- 创建加密错误
-- @function crypto(message, context)
function XiYuanError.crypto(message, context)
    return XiYuanError.new(XiYuanError.TYPE.CRYPTO, message, context)
        :with_context("type", "crypto")
end

--- 安全调用函数
-- @function safe_call
-- @tparam function fn 函数
-- @param ... 函数参数
-- @treturn[1] boolean true
-- @treturn[1] mixed 函数返回值
-- @treturn[2] boolean false
-- @treturn[2] XiYuanError 错误对象
function XiYuanError.safe_call(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then
        return true, result
    else
        return false, XiYuanError.from(result)
    end
end

--- 抛出错误
-- @function raise
-- @tparam string|number err_type_or_code 错误类型或错误码
-- @tparam[opt] string message 错误消息 @en Raise error
-- @tparam[opt] table context 错误上下文
-- @raises XiYuanError
function XiYuanError.raise(err_type_or_code, message, context)
    error(XiYuanError.new(err_type_or_code, message, context))
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanError
