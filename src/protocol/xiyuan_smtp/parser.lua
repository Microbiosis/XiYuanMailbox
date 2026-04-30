--[[
  xiyuan_smtp/parser.lua - SMTP 响应解析器

  解析 SMTP 服务器响应
]]

local Parser = {}
Parser.__index = Parser

-- 响应类型
local RESPONSE_TYPE = {
    POSITIVE_PRELUDE = 1,    -- 120
    POSITIVE_COMPLETION = 2, -- 250
    POSITIVE_INTERMEDIATE = 3, -- 354
    NEGATIVE_TRANSIENT = 4,  -- 421, 450, 451, 452
    NEGATIVE_FATAL = 5,      -- 500, 501, 502, 503, 504, 550, 551, 553, 554
}

-- 解析响应
function Parser.parse(response_text)
    if not response_text then
        return nil
    end

    local response = {
        raw = response_text,
        status_code = nil,
        lines = {},
        message = "",
        is_multiline = false,
        is_success = false,
        is_error = false,
        type = nil,
    }

    -- 分割行
    local lines = {}
    for line in response_text:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end

    response.lines = lines

    if #lines == 0 then
        return nil
    end

    -- 解析第一行
    local first_line = lines[1]
    local code, continuation, message = first_line:match("^(%d%d%d)([%s%-])(.*)")

    if not code then
        return nil
    end

    response.status_code = tonumber(code)
    response.message = message

    -- 检查是否是 multiline 响应
    response.is_multiline = (continuation == "-")

    -- 如果是多行，收集所有内容
    if response.is_multiline then
        local multiline_msg = {}
        for i = 2, #lines do
            local line_code, line_cont, line_msg = lines[i]:match("^(%d%d%d)([%s%-])(.*)")
            if line_code and tonumber(line_code) == response.status_code then
                table.insert(multiline_msg, line_msg)
                if line_cont == " " then
                    break
                end
            end
        end
        response.message = table.concat(multiline_msg, "\n")
    end

    -- 确定响应类型
    response.type = Parser.get_response_type(response.status_code)

    -- 检查是否成功
    response.is_success = response.type == RESPONSE_TYPE.POSITIVE_PRELUDE or
                          response.type == RESPONSE_TYPE.POSITIVE_COMPLETION or
                          response.type == RESPONSE_TYPE.POSITIVE_INTERMEDIATE

    response.is_error = not response.is_success and
                        response.type == RESPONSE_TYPE.NEGATIVE_FATAL

    return response
end

-- 获取响应类型
function Parser.get_response_type(status_code)
    if status_code >= 100 and status_code <= 199 then
        return RESPONSE_TYPE.POSITIVE_PRELUDE
    elseif status_code >= 200 and status_code <= 299 then
        return RESPONSE_TYPE.POSITIVE_COMPLETION
    elseif status_code >= 300 and status_code <= 399 then
        return RESPONSE_TYPE.POSITIVE_INTERMEDIATE
    elseif (status_code >= 400 and status_code <= 499) or
           (status_code >= 420 and status_code <= 429) or
           (status_code >= 450 and status_code <= 459) then
        return RESPONSE_TYPE.NEGATIVE_TRANSIENT
    else
        return RESPONSE_TYPE.NEGATIVE_FATAL
    end
end

-- 检查是否是成功响应
function Parser.is_success(response)
    if not response then
        return false
    end

    return response.type == RESPONSE_TYPE.POSITIVE_PRELUDE or
           response.type == RESPONSE_TYPE.POSITIVE_COMPLETION or
           response.type == RESPONSE_TYPE.POSITIVE_INTERMEDIATE
end

-- 检查是否是错误响应
function Parser.is_error(response)
    if not response then
        return true
    end

    return response.type == RESPONSE_TYPE.NEGATIVE_TRANSIENT or
           response.type == RESPONSE_TYPE.NEGATIVE_FATAL
end

-- 检查是否是临时错误
function Parser.is_transient_error(response)
    if not response then
        return false
    end

    return response.type == RESPONSE_TYPE.NEGATIVE_TRANSIENT
end

-- 获取错误信息
function Parser.get_error_message(response)
    if not response then
        return "Unknown error"
    end

    return response.message or "Unknown error"
end

-- 解析 EHLO 响应
function Parser.parse_ehlo_response(response_text)
    if not response_text then
        return nil
    end

    local capabilities = {
        keywords = {},
        extensions = {},
    }

    for line in response_text:gmatch("[^\r\n]+") do
        local code, continuation, content = line:match("^(%d%d%d)([%s%-])(.*)")

        if code and tonumber(code) == 250 then
            if continuation == "-" then
                -- EHLO 行，解析关键字
                local keyword, params = content:match("^(%S+)%s*(.*)")
                if keyword then
                    keyword = keyword:upper()
                    capabilities.keywords[keyword] = params or true

                    -- 特殊处理某些扩展
                    if keyword == "AUTH" then
                        capabilities.auth_methods = Parser.parse_auth_methods(params)
                    elseif keyword == "SIZE" then
                        capabilities.max_size = tonumber(params)
                    end
                end
            end
        end
    end

    return capabilities
end

-- 解析 AUTH 方法列表
function Parser.parse_auth_methods(auth_string)
    if not auth_string then
        return {}
    end

    local methods = {}
    for method in auth_string:gmatch("%S+") do
        table.insert(methods, method:upper())
    end

    return methods
end

-- 解析地址
function Parser.parse_address(address_string)
    if not address_string or address_string == "" then
        return nil
    end

    -- 检查是否是 <> 格式
    if address_string == "<>" then
        return { mailbox = nil, host = nil, original = address_string }
    end

    -- 解析 display name <mailbox@host> 格式
    local display_name, mailbox, host = address_string:match("^(.+)%s*<([^>@]+)@([^>]+)>")

    if mailbox and host then
        display_name = display_name:gsub('^["\']*(.-)["\']*$', '%1')  -- 移除引号
        return {
            display_name = display_name ~= "" and display_name or nil,
            mailbox = mailbox,
            host = host,
            original = address_string,
        }
    end

    -- 解析 mailbox@host 格式
    mailbox, host = address_string:match("^([^@]+)@(.+)$")
    if mailbox and host then
        return {
            mailbox = mailbox,
            host = host,
            original = address_string,
        }
    end

    -- 解析纯 mailbox (可能在本地)
    return {
        mailbox = address_string,
        host = nil,
        original = address_string,
    }
end

-- 格式化地址
function Parser.format_address(address)
    if not address then
        return ""
    end

    if type(address) == "string" then
        return address
    end

    local result = ""

    if address.display_name then
        result = result .. address.display_name .. " "
    end

    if address.mailbox then
        result = result .. "<" .. address.mailbox
        if address.host then
            result = result .. "@" .. address.host
        end
        result = result .. ">"
    else
        result = result .. "<>"
    end

    return result
end

-- 解析 MAIL FROM 响应
function Parser.parse_mail_from(response)
    if not response or not Parser.is_success(response) then
        return nil
    end

    -- 响应消息中可能包含发送者信息
    local sender = response.message:match("<([^>]+)>")
    return sender
end

-- 解析 RCPT TO 响应
function Parser.parse_rcpt_to(response)
    if not response or not Parser.is_success(response) then
        return nil
    end

    local recipient = response.message:match("<([^>]+)>")
    return recipient
end

-- 解析 DATA 响应
function Parser.parse_data_response(response)
    if not response then
        return {
            accepted = false,
            message_id = nil,
        }
    end

    if response.type == RESPONSE_TYPE.POSITIVE_COMPLETION then
        -- 提取 Message-ID
        local message_id = response.message:match("Message%-ID:%s*<([^>]+)>")
                        or response.message:match("<([^>]+)>")

        return {
            accepted = true,
            message_id = message_id,
        }
    else
        return {
            accepted = false,
            error = response.message,
        }
    end
end

Parser.RESPONSE_TYPE = RESPONSE_TYPE

return Parser
