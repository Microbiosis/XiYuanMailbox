---
--- IMAP 响应解析器
--- 汐源邮箱协议服务层 - IMAP 响应解析
---

local xiyuan = require("xiyuan")
local xiyuan_string = require("xiyuan.xiyuan_utils").string
local xiyuan_event = require("xiyuan.xiyuan_event")

local xiyuan_imap_parser = {}

-- ============================================
-- 常量定义
-- ============================================

-- 响应类型
local RESP_TYPE = {
    TAGGED = "tagged",         -- 标签响应
    UNTAGGED = "untagged",     -- 无标签响应
    CONTINUATION = "continuation", -- 继续请求
    LITERAL = "literal",        -- 字面量数据
    BAD = "bad",               -- 错误响应
}

-- OK 响应码
local RESPONSE_CODES = {
    ALERT = "ALERT",
    BADCHARSET = "BADCHARSET",
    CAPABILITY = "CAPABILITY",
    PARSE = "PARSE",
    PERMANENTFLAGS = "PERMANENTFLAGS",
    READ_ONLY = "READ-ONLY",
    READ_WRITE = "READ-WRITE",
    TRYCREATE = "TRYCREATE",
    UIDNEXT = "UIDNEXT",
    UIDVALIDITY = "UIDVALIDITY",
    UNSEEN = "UNSEEN",
}

-- 消息标志
local MESSAGE_FLAGS = {
    "\\Answered",   -- 已回复
    "\\Flagged",    -- 已旗标
    "\\Deleted",    -- 已删除
    "\\Seen",       -- 已读
    "\\Draft",      -- 草稿
    "\\Recent",     -- 最近
    "\\*",          -- 任意系统标志
}

-- ============================================
-- 工具函数
-- ============================================

--- 跳过空格
local function skip_spaces(s, i)
    while i <= #s and s:find("^%s", i) do
        i = i + 1
    end
    return i
end

--- 检查是否到达末尾
local function is_eos(s, i)
    return i > #s
end

--- 读取原子（不带引号和括号的字符串）
local function read_atom(s, i)
    local j = i
    while j <= #s do
        local c = s:sub(j, j)
        if c == "(" or c == ")" or c == "{" or c == " " or c == "\r\n" or c == "\n" then
            break
        end
        j = j + 1
    end
    if j == i then
        return nil, i
    end
    return s:sub(i, j - 1), j
end

--- 读取带引号的字符串
local function read_quoted(s, i)
    if s:sub(i, i) ~= '"' then
        return nil, i
    end
    i = i + 1
    local j = i
    local result = {}
    while j <= #s do
        local c = s:sub(j, j)
        if c == '\\' then
            table.insert(result, s:sub(i, j - 1))
            j = j + 1
            if j <= #s then
                table.insert(result, s:sub(j, j))
            end
            i = j + 1
        elseif c == '"' then
            table.insert(result, s:sub(i, j - 1))
            return table.concat(result), j + 1
        else
            -- continue
        end
        j = j + 1
    end
    return nil, i
end

--- 读取字面量（{n} 表示后面有 n 个字节）
local function read_literal(s, i)
    if s:sub(i, i) ~= '{' then
        return nil, i
    end
    local j = s:find("}", i + 1)
    if not j then
        return nil, i
    end
    local size = tonumber(s:sub(i + 1, j - 1))
    if not size then
        return nil, i
    end
    -- 跳过 } 和 \r\n
    i = j + 1
    if s:sub(i, i + 1) == "\r\n" then
        i = i + 2
    else
        i = i + 1
    end
    -- 检查 + 表示等待继续
    if s:sub(i, i) == "+" then
        return { type = "continuation_request" }, j + 1
    end
    local data = s:sub(i, i + size - 1)
    return { type = "literal", data = data, size = size }, i + size
end

--- 解析列表
local function read_list(s, i)
    if s:sub(i, i) ~= "(" then
        return nil, i
    end
    i = i + 1
    local items = {}
    i = skip_spaces(s, i)
    while s:sub(i, i) ~= ")" and not is_eos(s, i) do
        local item, new_i = read_atom(s, i)
        if not item then
            local quoted, q_i = read_quoted(s, i)
            if quoted then
                item = quoted
                i = q_i
            else
                local lit, l_i = read_literal(s, i)
                if lit then
                    item = lit
                    i = l_i
                end
            end
        else
            i = i + #item
        end
        if item then
            table.insert(items, item)
        end
        i = skip_spaces(s, i)
    end
    if s:sub(i, i) == ")" then
        i = i + 1
    end
    return items, i
end

--- 解析带 NIL 的值
local function read_nstring(s, i)
    i = skip_spaces(s, i)
    if s:sub(i, i + 2) == "NIL" and (s:sub(i + 3, i + 3) == " " or s:sub(i + 3, i + 3) == ")" or s:sub(i + 3, i + 3) == "\r" or s:sub(i + 3, i + 3) == "\n") then
        return nil, i + 3
    end
    local atom, atom_i = read_atom(s, i)
    if atom then
        return atom, atom_i
    end
    local quoted, quoted_i = read_quoted(s, i)
    if quoted then
        return quoted, quoted_i
    end
    local lit, lit_i = read_literal(s, i)
    if lit then
        return lit, lit_i
    end
    return nil, i
end

--- 解析 RFC 5322 日期时间
local function read_datetime(s, i)
    i = skip_spaces(s, i)
    -- 格式: 15-Feb-2024 10:30:45 +0800
    local pattern = "(%d+)-(%a+)-(%d+) (%d+):(%d+):(%d+) ([%+%-]?%d+)"
    local d, mon, y, h, m, s2, tz = s:match(pattern, i)
    if d then
        local months = {
            Jan = 1, Feb = 2, Mar = 3, Apr = 4, May = 5, Jun = 6,
            Jul = 7, Aug = 8, Sep = 9, Oct = 10, Nov = 11, Dec = 12
        }
        return {
            day = tonumber(d),
            month = months[mon],
            year = tonumber(y),
            hour = tonumber(h),
            min = tonumber(m),
            sec = tonumber(s2),
            timezone = tz
        }, i + #d + #mon + #y + #h + #m + #s2 + #tz + 4
    end
    return nil, i
end

--- 解析 FETCH 响应中的消息标志
local function parse_flags(flags_str)
    local flags = {}
    for flag in flags_str:gmatch("(%\\?%w+)") do
        table.insert(flags, flag)
    end
    return flags
end

--- 解析 RFC 822/2822/5322 日期
local function parse_rfc822_date(date_str)
    if not date_str or date_str == "" then
        return nil
    end
    -- 解析各种日期格式
    local patterns = {
        "(%a+),%s+(%d+)%s+(%a+)%s+(%d+)%s+(%d+):(%d+):(%d+)%s*(.*)",  -- RFC 2822
        "(%d+)%-(%a+)%-(%d+)%s+(%d+):(%d+):(%d+)%s*(.*)",  -- IMAP
    }
    for _, pattern in ipairs(patterns) do
        local y, mon, d, h, m, s, tz = date_str:match(pattern)
        if y then
            local months = {
                Jan = 1, Feb = 2, Mar = 3, Apr = 4, May = 5, Jun = 6,
                Jul = 7, Aug = 8, Sep = 9, Oct = 10, Nov = 11, Dec = 12
            }
            if months[mon] then
                mon = months[mon]
            else
                mon = tonumber(mon) or 1
            end
            return {
                day = tonumber(d),
                month = mon,
                year = tonumber(y),
                hour = tonumber(h),
                min = tonumber(m),
                sec = tonumber(s),
                timezone = tz or "+0000"
            }
        end
    end
    return nil
end

-- ============================================
-- 主要解析函数
-- ============================================

--- 解析标签
local function parse_tag(response_str)
    local tag = response_str:match("^(%S+)")
    return tag
end

--- 解析响应码
local function parse_response_code(s, i)
    i = skip_spaces(s, i)
    if s:sub(i, i) ~= "[" then
        return nil, i
    end
    i = i + 1
    local j = s:find("]", i)
    if not j then
        return nil, i
    end
    local code = s:sub(i, j - 1)
    -- 解析代码内容
    local code_name, code_value = code:match("^(%w+)%s*(.*)")
    if not code_name then
        code_name = code
        code_value = nil
    end
    return {
        code = code_name,
        value = code_value
    }, j + 1
end

--- 解析邮箱列表响应
local function parse_list_response(response_str)
    local attributes, delimiter, name = response_str:match("^%*%s+LIST%s+%(([^)]*)%([^"]*\"(.)\"%)%s+([^%[]+)%[")
    if not (attributes and name) then
        attributes, delimiter, name = response_str:match("^%*%s+LIST%s+%(([^)]*)%[%s*\"(.)\"%s*%]%s+([^%[]+)%[")
    end
    if not (attributes and name) then
        attributes, delimiter, name = response_str:match("^%*%s+LIST%s+%(([^)]*)%s+\"([^\"]+)\"%s+([^%[]+)")
    end
    if not (attributes and name) then
        attributes, delimiter, name = response_str:match("^%*%s+LIST%s+%(([^)]*)%s+([^%s]+)%s+([^%[]+)")
    end
    if not (attributes and delimiter and name) then
        return nil
    end
    -- 解析属性
    local flags = {}
    for flag in attributes:gmatch("(%\\?%w+)") do
        if flag ~= "" then
            table.insert(flags, flag)
        end
    end
    -- 清理名称
    name = name:gsub("%s*%[.*$", ""):gsub("%s*$", "")
    if name:sub(1, 1) == "\"" and name:sub(-1) == "\"" then
        name = name:sub(2, -2)
    end
    return {
        type = "list",
        attributes = flags,
        delimiter = delimiter,
        name = name
    }
end

--- 解析 SEARCH 响应
local function parse_search_response(response_str)
    local numbers = {}
    for num in response_str:gmatch("%*%s+SEARCH%s+([%d%s]+)") do
        for n in num:gmatch("%d+") do
            table.insert(numbers, tonumber(n))
        end
    end
    if #numbers > 0 then
        return { type = "search", numbers = numbers }
    end
    return nil
end

--- 解析 STATUS 响应
local function parse_status_response(response_str)
    local name, items_str = response_str:match("^%*%s+STATUS%s+\"([^\"]+)\"%s+%(([^)]+)%)")
    if not name then
        name, items_str = response_str:match("^%*%s+STATUS%s+(%S+)%s+%(([^)]+)%)")
    end
    if not name or not items_str then
        return nil
    end
    local items = {}
    for k, v in items_str:gmatch("(%w+)%s+(%d+)") do
        items[k:lower()] = tonumber(v)
    end
    return {
        type = "status",
        mailbox = name,
        items = items
    }
end

--- 解析 FETCH 响应
local function parse_fetch_response(response_str)
    local seqnum, items_str = response_str:match("^%*%s+(%d+)%s+FETCH%s+(.+)$")
    if not seqnum then
        return nil
    end
    seqnum = tonumber(seqnum)
    -- 简化解析 - 提取关键字段
    local items = { seqnum = seqnum }
    -- 提取 UID
    local uid = items_str:match("UID%s+(%d+)")
    if uid then
        items.uid = tonumber(uid)
    end
    -- 提取 Flags
    local flags_str = items_str:match("FLAGS%s+%(([^)]+)%)")
    if flags_str then
        items.flags = parse_flags(flags_str)
    end
    -- 提取 INTERNALDATE
    local internaldate = items_str:match("INTERNALDATE%s+\"([^\"]+)\"")
    if internaldate then
        items.internaldate = internaldate
    end
    -- 提取 RFC822.SIZE
    local size = items_str:match("RFC822%.SIZE%s+(%d+)")
    if size then
        items.size = tonumber(size)
    end
    -- 提取 BODY[]
    local body_match = items_str:match("BODY%[%[]?%]([^%[]*)$")
    if body_match then
        body_match = body_match:gsub("%s*$", "")
    end
    -- 提取 ENVELOPE
    local envelope_str = items_str:match("ENVELOPE%s+%(([^%)]+)%)")
    if envelope_str then
        items.envelope = envelope_str
    end
    -- 提取 BODYSTRUCTURE
    if items_str:match("BODYSTRUCTURE") then
        items.has_bodystructure = true
    end
    return { type = "fetch", items = items }
end

--- 解析 FLAGS 响应
local function parse_flags_response(response_str)
    local flags_str = response_str:match("^%*%s+FLAGS%s+%(([^)]+)%)")
    if flags_str then
        return {
            type = "flags",
            flags = parse_flags(flags_str)
        }
    end
    return nil
end

--- 解析 EXISTS/RECENT/EXPUNGE 响应
local function parse_number_response(response_str)
    local num, msg_type = response_str:match("^%*%s+(%d+)%s+(EXISTS|RECENT|EXPUNGE)")
    if num then
        return {
            type = "number",
            number = tonumber(num),
            message_type = msg_type:lower()
        }
    end
    return nil
end

--- 解析 CAPABILITY 响应
local function parse_capability_response(response_str)
    local caps_str = response_str:match("^%*%s+CAPABILITY%s+(.+)$")
    if caps_str then
        local caps = {}
        for cap in caps_str:gmatch("%S+") do
            table.insert(caps, cap)
        end
        return { type = "capability", capabilities = caps }
    end
    return nil
end

--- 解析 NAMESPACE 响应 (RFC 2342)
local function parse_namespace_response(response_str)
    -- 简化实现
    if response_str:match("NAMESPACE") then
        return { type = "namespace" }
    end
    return nil
end

--- 解析 ID 响应 (RFC 2971)
local function parse_id_response(response_str)
    local id_str = response_str:match("^%*%s+ID%s+(.+)$")
    if id_str then
        return { type = "id", data = id_str }
    end
    return nil
end

--- 解析取消标识
local function is_continuation(response_str)
    return response_str:match("^%+")
end

--- 解析取消响应
local function is_cancel(response_str)
    return response_str:match("^%*%s+CANCEL")
end

--- 解析 BYE 响应
local function parse_bye(response_str)
    local msg = response_str:match("^%*%s+BYE%s*(.*)$")
    if msg then
        return { type = "bye", message = msg }
    end
    return nil
end

-- ============================================
-- 主解析器
-- ============================================

--- 解析完整响应行
local function parse_line(response_str)
    -- 移除尾部空白
    response_str = response_str:gsub("%s+$", "")
    -- 移除 CR
    response_str = response_str:gsub("\r$", "")

    -- 检查 BYE
    local bye = parse_bye(response_str)
    if bye then
        return bye
    end

    -- 检查继续请求
    if is_continuation(response_str) then
        return { type = RESP_TYPE.CONTINUATION }
    end

    -- 检查 CANCEL
    if is_cancel(response_str) then
        return { type = "cancel" }
    end

    -- 检查标签响应
    local tag, rest = response_str:match("^(%S+)%s+(OK|BAD|NO)%s*(.*)$")
    if tag and rest then
        local status = tag:match("^(%w+)%s*$")
        local response_text = rest
        -- 解析响应码
        local response_code, remaining = parse_response_code(rest, 1)
        if response_code then
            response_text = rest:sub(response_code.value and #response_code.code + #response_code.value + 3 or #response_code.code + 2)
        end
        return {
            type = RESP_TYPE.TAGGED,
            tag = tag,
            status = rest:match("^(%w+)"),
            response_text = response_text,
            response_code = response_code,
            ok = rest:match("^OK") ~= nil,
            bad = rest:match("^BAD") ~= nil,
            no = rest:match("^NO") ~= nil
        }
    end

    -- 检查无标签响应
    if response_str:sub(1, 2) == "* " then
        local rest = response_str:sub(3)

        -- 尝试各种无标签响应类型
        local num_resp = parse_number_response(response_str)
        if num_resp then
            return num_resp
        end

        local cap_resp = parse_capability_response(response_str)
        if cap_resp then
            return cap_resp
        end

        local list_resp = parse_list_response(response_str)
        if list_resp then
            return list_resp
        end

        local search_resp = parse_search_response(response_str)
        if search_resp then
            return search_resp
        end

        local status_resp = parse_status_response(response_str)
        if status_resp then
            return status_resp
        end

        local fetch_resp = parse_fetch_response(response_str)
        if fetch_resp then
            return fetch_resp
        end

        local flags_resp = parse_flags_response(response_str)
        if flags_resp then
            return flags_resp
        end

        local ns_resp = parse_namespace_response(response_str)
        if ns_resp then
            return ns_resp
        end

        local id_resp = parse_id_response(response_str)
        if id_resp then
            return id_resp
        end

        -- 通用无标签响应
        return {
            type = RESP_TYPE.UNTAGGED,
            response = rest
        }
    end

    -- 未知响应
    return {
        type = "unknown",
        raw = response_str
    }
end

--- 解析多行响应（用于 BODY[] 等）
local function parse_literal_response(responses, literal_data)
    if literal_data then
        -- 最后一个响应需要处理字面量数据
        local last = responses[#responses]
        if last and last.type == "fetch" then
            last.items.body = literal_data
        end
    end
    return responses
end

-- ============================================
-- 导出接口
-- ============================================

return {
    -- 解析单行响应
    parse_line = parse_line,

    -- 解析多行响应
    parse_literal_response = parse_literal_response,

    -- 解析搜索响应
    parse_search = parse_search_response,

    -- 解析邮箱列表
    parse_list = parse_list_response,

    -- 解析 FETCH 响应
    parse_fetch = parse_fetch_response,

    -- 解析 STATUS 响应
    parse_status = parse_status_response,

    -- 解析_FLAGS
    parse_flags = parse_flags,

    -- 解析日期
    parse_datetime = parse_datetime,
    parse_rfc822_date = parse_rfc822_date,

    -- 响应类型常量
    RESP_TYPE = RESP_TYPE,

    -- 响应码常量
    RESPONSE_CODES = RESPONSE_CODES,

    -- 消息标志常量
    MESSAGE_FLAGS = MESSAGE_FLAGS,
}
