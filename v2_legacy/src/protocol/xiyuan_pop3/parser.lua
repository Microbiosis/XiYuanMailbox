--[[
  xiyuan_pop3/parser.lua - POP3 响应解析器

  解析 POP3 服务器响应
]]

local Parser = {}
Parser.__index = Parser

-- 响应类型
local RESPONSE_TYPE = {
    OK = "+OK",
    ERROR = "-ERR",
}

-- 解析响应
function Parser.parse(response_text)
    if not response_text then
        return nil
    end

    local response = {
        raw = response_text,
        is_success = false,
        message = "",
        lines = {},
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

    if first_line:match("^%+OK") then
        response.is_success = true
        response.message = first_line:gsub("^%+OK%s*", "")
    elseif first_line:match("^%-ERR") then
        response.is_success = false
        response.message = first_line:gsub("^%-ERR%s*", "")
    end

    return response
end

-- 解析消息列表
function Parser.parse_message_list(response_text)
    local messages = {}

    if not response_text then
        return messages
    end

    for line in response_text:gmatch("[^\r\n]+") do
        local num, size = line:match("^%s*(%d+)%s+(%d+)")
        if num and size then
            table.insert(messages, {
                number = tonumber(num),
                size = tonumber(size),
            })
        end
    end

    return messages
end

-- 解析唯一消息 ID
function Parser.parse_unique_id_list(response_text)
    local ids = {}

    if not response_text then
        return ids
    end

    for line in response_text:gmatch("[^\r\n]+") do
        local num, uid = line:match("^%s*(%d+)%s+([^%s]+)")
        if num and uid then
            ids[tonumber(num)] = uid
        end
    end

    return ids
end

-- 解析邮件内容
function Parser.parse_mail(response_text)
    if not response_text then
        return nil
    end

    -- 移除状态行
    local content = response_text
    content = content:gsub("^%+OK[^\r\n]*\r?\n", "")

    -- 移除终止符
    content = content:gsub("\r?\n%.%s*$", "")

    return content
end

-- 解析 STAT 响应
function Parser.parse_stat(response)
    if not response or not response.is_success then
        return nil
    end

    local count, size = response.message:match("^(%d+)%s+(%d+)")
    return {
        count = tonumber(count),
        size = tonumber(size),
    }
end

-- 解析 LIST 响应
function Parser.parse_list(response)
    if not response or not response.is_success then
        return nil
    end

    return Parser.parse_message_list(response.raw)
end

-- 解析 RETR 响应
function Parser.parse_retr(response)
    if not response then
        return nil, "No response"
    end

    if not response.is_success then
        return nil, response.message
    end

    return Parser.parse_mail(response.raw), nil
end

-- 解析 TOP 响应
function Parser.parse_top(response)
    -- TOP 响应格式同 RETR
    return Parser.parse_retr(response)
end

-- 解析 UIDL 响应
function Parser.parse_uidl(response)
    if not response or not response.is_success then
        return nil
    end

    return Parser.parse_unique_id_list(response.raw)
end

-- 解析 CAPA 响应
function Parser.parse_capa(response_text)
    local capabilities = {
        capabilities = {},
    }

    if not response_text then
        return capabilities
    end

    for line in response_text:gmatch("[^\r\n]+") do
        -- 跳过第一行状态和最后的 .
        if not line:match("^%+OK") and line ~= "." then
            local words = {}
            for word in line:gmatch("%S+") do
                table.insert(words, word)
            end

            if #words > 0 then
                local name = words[1]:upper()
                table.insert(capabilities.capabilities, name)

                -- 解析参数
                if #words > 1 then
                    capabilities[name] = {}
                    for i = 2, #words do
                        table.insert(capabilities[name], words[i])
                    end
                end
            end
        end
    end

    return capabilities
end

-- 解析 APOP 响应
function Parser.parse_apop(response)
    -- APOP 成功后不返回额外信息
    return response.is_success
end

-- 检查是否支持能力
function Parser.has_capability(capabilities, name)
    if not capabilities then
        return false
    end

    for _, cap in ipairs(capabilities.capabilities or {}) do
        if cap:upper() == name:upper() then
            return true
        end
    end

    return false
end

Parser.RESPONSE_TYPE = RESPONSE_TYPE

return Parser
