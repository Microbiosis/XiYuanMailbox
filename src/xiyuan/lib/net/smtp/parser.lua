--[[
    SMTP Parser Module
    SMTP 解析器模块

    Provides SMTP protocol parsing functionality
    提供 SMTP 协议解析功能

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- SMTP response codes / SMTP 响应码
_M.Codes = {
    -- Success codes / 成功码
    SYNTAX_ERROR = 500,
    PARAM_SYNTAX_ERROR = 501,
    COMMAND_NOT_IMPLEMENTED = 502,
    BAD_SEQUENCE = 503,
    PARAM_NOT_IMPLEMENTED = 504,

    -- Positive Preliminary / 正面前置
    READY = 220,
    CLOSING = 221,
    AUTH_SUCCESS = 235,
    COMPLETED = 250,
    AUTH_CONTINUE = 334,
    START_INPUT = 354,

    -- Negative / 负面
    MAILBOX_BUSY = 450,
    LOCAL_ERROR = 451,
    NO_STORAGE = 452,
    CMD_SYNTAX = 500,
    PARAM_SYNTAX = 501,
    CMD_NOT_IMPL = 502,
    BAD_CMD_SEQ = 503,
    PARAM_NOT_IMPL = 504,
    MAILBOX_UNAVAILABLE = 550,
    USER_NOT_LOCAL = 551,
    EXCEED_STORAGE = 552,
    MAILBOX_NOT_FOUND = 553,
    TRANSACTION_FAILED = 554
}
--[[
    Parse SMTP response line
    解析 SMTP 响应行

    @param response string Response line / 响应行
    @return number Code / 响应码
    @return string Message / 消息
    @return boolean Is multiline / 是否多行
]]
function _M.parse_response(response)
    if not response or #response < 4 then
        return 0, "", false
    end

    local code = tonumber(response:sub(1, 3))
    local is_multiline = response:sub(4, 4) == "-"
    local message = response:sub(5)

    return code, message, is_multiline
end
--[[
    Parse MAIL FROM command
    解析 MAIL FROM 命令

    @param command string Command / 命令
    @return string|nil Email address / 邮箱地址
    @return table|nil Parameters / 参数
]]
function _M.parse_mail_from(command)
    local addr = command:match("FROM:<([^>]+)>")
    local params = {}

    -- Parse additional parameters / 解析附加参数
    local param_str = command:match("FROM:<[^>]+>(.+)")
    if param_str then
        for key, val in param_str:gmatch("(%w+)=(%S+)") do
            params[key:upper()] = val
        end
    end

    return addr, params
end
--[[
    Parse RCPT TO command
    解析 RCPT TO 命令

    @param command string Command / 命令
    @return string|nil Email address / 邮箱地址
    @return table|nil Parameters / 参数
]]
function _M.parse_rcpt_to(command)
    local addr = command:match("TO:<([^>]+)>")
    local params = {}

    -- Parse additional parameters / 解析附加参数
    local param_str = command:match("TO:<[^>]+>(.+)")
    if param_str then
        for key, val in param_str:gmatch("(%w+)=(%S+)") do
            params[key:upper()] = val
        end
    end

    return addr, params
end
--[[
    Parse EHLO response
    解析 EHLO 响应

    @param response string EHLO response / EHLO 响应
    @return table Extensions / 扩展列表
]]
function _M.parse_ehlo_response(response)
    local extensions = {}

    for line in response:gmatch("[^\r\n]+") do
        local code, msg = _M.parse_response(line)
        if code == 250 then
            local ext = msg:match("^%s*(%a[%w-]*)")
            if ext then
                local params = {}
                for param in msg:gmatch("%S+") do
                    table.insert(params, param)
                end
                extensions[ext] = params
            end
        end
    end

    return extensions
end
--[[
    Check if response indicates success
    检查响应是否表示成功

    @param code number Response code / 响应码
    @return boolean Whether code indicates success / 响应码是否表示成功
]]
function _M.is_success(code)
    return code >= 200 and code < 300
end
--[[
    Check if response indicates temporary failure
    检查响应是否表示临时失败

    @param code number Response code / 响应码
    @return boolean Whether code indicates temp failure / 响应码是否表示临时失败
]]
function _M.is_temporary_failure(code)
    return code >= 400 and code < 500
end
--[[
    Check if response indicates permanent failure
    检查响应是否表示永久失败

    @param code number Response code / 响应码
    @return boolean Whether code indicates permanent failure / 响应码是否表示永久失败
]]
function _M.is_permanent_failure(code)
    return code >= 500 and code < 600
end
--[[
    Format SMTP command
    格式化 SMTP 命令

    @param command string Command name / 命令名称
    @param ... string Arguments / 参数
    @return string Formatted command / 格式化的命令
]]
function _M.format_command(command, ...)
    local args = {...}
    if #args > 0 then
        return command .. " " .. table.concat(args, " ") .. "\r\n"
    end
    return command .. "\r\n"
end
--[[
    Encode email address for SMTP
    为 SMTP 编码邮箱地址

    @param address string Email address / 邮箱地址
    @return string Encoded address / 编码后的地址
]]
function _M.encode_address(address)
    -- Simple encoding for internationalized addresses / 国际化地址的简单编码
    if address:match("^[^@]+@[^@]+$") then
        return address
    end
    return "<" .. address .. ">"
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
