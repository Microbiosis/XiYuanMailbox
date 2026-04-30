---
--- 汐源邮箱 JSON/Lua 绑定层
---
--- 提供 JSON 编解码接口

local xiyuan_json = {}
local _M = xiyuan_json

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan JSON Binding"

-- 尝试加载 C 扩展
local ok_c, xiyuan_json_c = pcall(require, "xiyuan_json")

-- 错误类型
_M.ERROR = {
    INVALID_INPUT = 1,
    STACK_OVERFLOW = 2,
    UNEXPECTED_TOKEN = 3,
    INVALID_ESCAPE = 4,
    INVALID_NUMBER = 5,
    INVALID_STRING = 6,
    INVALID_UTF8 = 7,
    TRAILING_COMMA = 8,
    EXPECTED_COLON = 9,
}

-- 解析选项
_M.PARSE_OPTIONS = {
    ALLOW_COMMENTS = 1,
    ALLOW_INVALID_UTF8 = 2,
    ALLOW_TRAILING_COMMA = 4,
    PARSE_NUMBERS_AS_INTEGERS = 8,
}

-- 编码选项
_M.ENCODE_OPTIONS = {
    PRETTY_PRINT = 1,
    ESCAPE_SLASH = 2,
    ESCAPE_UNICODE = 4,
    NO_NUMERIC_CHECK = 8,
}

-- ============================================
-- 解析 JSON
-- ============================================

--- 解析 JSON 字符串
function _M.parse(json_str, options)
    if not json_str or type(json_str) ~= "string" then
        return nil, "Invalid input: expected string", _M.ERROR.INVALID_INPUT
    end

    if ok_c then
        -- 使用 C 扩展
        local opts = 0
        if options then
            if options.allow_comments then opts = opts + _M.PARSE_OPTIONS.ALLOW_COMMENTS end
            if options.allow_invalid_utf8 then opts = opts + _M.PARSE_OPTIONS.ALLOW_INVALID_UTF8 end
            if options.allow_trailing_comma then opts = opts + _M.PARSE_OPTIONS.ALLOW_TRAILING_COMMA end
            if options.parse_numbers_as_integers then opts = opts + _M.PARSE_OPTIONS.PARSE_NUMBERS_AS_INTEGERS end
        end

        local result, err_code, err_pos = xiyuan_json_c.parse(json_str, opts)
        if result then
            return result
        else
            local err_msg = _M.get_error_message(err_code)
            return nil, err_msg, err_code, err_pos
        end
    else
        -- 使用 Lua 实现
        return _M._parse_lua(json_str, options)
    end
end

-- Lua JSON 解析器
function _M._parse_lua(json_str, options)
    local pos = 1
    local len = #json_str
    local allow_comments = options and options.allow_comments
    local allow_trailing = options and options.allow_trailing_comma

    local function skip_ws()
        while pos <= len do
            local c = json_str:sub(pos, pos)
            if c == ' ' or c == '\t' or c == '\n' or c == '\r' then
                pos = pos + 1
            elseif c == '/' and allow_comments then
                if json_str:sub(pos + 1, pos + 1) == '/' then
                    pos = pos + 2
                    while pos <= len and json_str:sub(pos, pos) ~= '\n' do
                        pos = pos + 1
                    end
                elseif json_str:sub(pos + 1, pos + 1) == '*' then
                    pos = pos + 2
                    while pos <= len - 1 do
                        if json_str:sub(pos, pos + 1) == '*/' then
                            pos = pos + 2
                            break
                        end
                        pos = pos + 1
                    end
                else
                    break
                end
            else
                break
            end
        end
    end

    local function peek()
        return json_str:sub(pos, pos)
    end

    local function next()
        pos = pos + 1
        return json_str:sub(pos - 1, pos - 1)
    end

    local function parse_val()
        skip_ws()
        local c = peek()
        if not c then return nil, "Unexpected end", _M.ERROR.INVALID_INPUT end

        if c == '{' then return parse_obj()
        elseif c == '[' then return parse_arr()
        elseif c == '"' then return parse_str()
        elseif c == 't' and json_str:sub(pos, pos + 3) == 'true' then
            pos = pos + 4
            return true
        elseif c == 'f' and json_str:sub(pos, pos + 4) == 'false' then
            pos = pos + 5
            return false
        elseif c == 'n' and json_str:sub(pos, pos + 3) == 'null' then
            pos = pos + 4
            return nil
        elseif c == '-' or (c >= '0' and c <= '9') then
            return parse_num()
        end
        return nil, "Unexpected: " .. c, _M.ERROR.UNEXPECTED_TOKEN
    end

    function parse_obj()
        next() -- {
        local obj = {}
        skip_ws()
        if peek() == '}' then next(); return obj end

        while true do
            skip_ws()
            if peek() ~= '"' then return nil, "Expected key", _M.ERROR.UNEXPECTED_TOKEN end
            local k = parse_str()
            skip_ws()
            if peek() ~= ':' then return nil, "Expected :", _M.ERROR.EXPECTED_COLON end
            next()
            local v = parse_val()
            obj[k] = v
            skip_ws()
            local c = peek()
            if c == '}' then next(); return obj
            elseif c == ',' then next()
            else return nil, "Expected ,}", _M.ERROR.UNEXPECTED_TOKEN end
        end
    end

    function parse_arr()
        next() -- [
        local arr = {}
        skip_ws()
        if peek() == ']' then next(); return arr end

        while true do
            local v = parse_val()
            table.insert(arr, v)
            skip_ws()
            local c = peek()
            if c == ']' then next(); return arr
            elseif c == ',' then next()
            else return nil, "Expected ,]", _M.ERROR.UNEXPECTED_TOKEN end
        end
    end

    function parse_str()
        next() -- "
        local parts = {}
        while pos <= len do
            local c = json_str:sub(pos, pos)
            if c == '"' then
                pos = pos + 1
                return table.concat(parts)
            elseif c == '\\' then
                pos = pos + 1
                local e = json_str:sub(pos, pos)
                if e == '"' then table.insert(parts, '"')
                elseif e == '\\' then table.insert(parts, '\\')
                elseif e == '/' then table.insert(parts, '/')
                elseif e == 'n' then table.insert(parts, '\n')
                elseif e == 'r' then table.insert(parts, '\r')
                elseif e == 't' then table.insert(parts, '\t')
                elseif e == 'b' then table.insert(parts, '\b')
                elseif e == 'f' then table.insert(parts, '\f')
                elseif e == 'u' then
                    pos = pos + 1
                    local h = json_str:sub(pos, pos + 3)
                    local code = tonumber(h, 16)
                    if code then
                        if code < 0x80 then
                            table.insert(parts, string.char(code))
                        elseif code < 0x800 then
                            table.insert(parts, string.char(0xC0 + (code >> 6)))
                            table.insert(parts, string.char(0x80 + (code % 64)))
                        else
                            table.insert(parts, string.char(0xE0 + (code >> 12)))
                            table.insert(parts, string.char(0x80 + ((code >> 6) % 64)))
                            table.insert(parts, string.char(0x80 + (code % 64)))
                        end
                    end
                    pos = pos + 3
                else
                    table.insert(parts, e)
                end
                pos = pos + 1
            elseif c == '\n' or c == '\r' then
                return nil, "LF in string", _M.ERROR.INVALID_STRING
            else
                table.insert(parts, c)
                pos = pos + 1
            end
        end
        return nil, "Unterminated string", _M.ERROR.INVALID_STRING
    end

    function parse_num()
        local start = pos
        local c = peek()
        if c == '-' then next() end
        c = peek()
        if c == '0' then next()
        elseif c >= '1' and c <= '9' then
            while true do
                c = peek()
                if c and c >= '0' and c <= '9' then next() else break end
            end
        else
            return nil, "Invalid number", _M.ERROR.INVALID_NUMBER
        end
        c = peek()
        if c == '.' then
            next()
            c = peek()
            if not (c and c >= '0' and c <= '9') then
                return nil, "Invalid fractional", _M.ERROR.INVALID_NUMBER
            end
            while true do
                c = peek()
                if c and c >= '0' and c <= '9' then next() else break end
            end
        end
        c = peek()
        if c == 'e' or c == 'E' then
            next()
            c = peek()
            if c == '+' or c == '-' then next() end
            c = peek()
            if not (c and c >= '0' and c <= '9') then
                return nil, "Invalid exponent", _M.ERROR.INVALID_NUMBER
            end
            while true do
                c = peek()
                if c and c >= '0' and c <= '9' then next() else break end
            end
        end
        return tonumber(json_str:sub(start, pos - 1))
    end

    return parse_val()
end

-- ============================================
-- 编码 JSON
-- ============================================

function _M.encode(value, options)
    options = options or {}
    if ok_c then
        local opts = 0
        if options.pretty_print then opts = opts + _M.ENCODE_OPTIONS.PRETTY_PRINT end
        if options.escape_slash then opts = opts + _M.ENCODE_OPTIONS.ESCAPE_SLASH end
        if options.escape_unicode then opts = opts + _M.ENCODE_OPTIONS.ESCAPE_UNICODE end
        if options.no_numeric_check then opts = opts + _M.ENCODE_OPTIONS.NO_NUMERIC_CHECK end
        local result, err = xiyuan_json_c.encode(value, opts)
        if result then return result else return nil, err end
    else
        return _M._encode_lua(value, options)
    end
end

function _M._encode_lua(value, options)
    local t = type(value)
    if t == "nil" then return "null"
    elseif t == "boolean" then return value and "true" or "false"
    elseif t == "number" then
        if value ~= value or value == math.huge or value == -math.huge then return "null" end
        return tostring(value)
    elseif t == "string" then return encode_str(value, options)
    elseif t == "table" then
        if #value > 0 then return encode_arr(value, options)
        else return encode_obj(value, options) end
    else return nil, "Cannot encode " .. t, _M.ERROR.INVALID_INPUT end
end

function encode_str(s, opts)
    local r = {'"'}
    for i = 1, #s do
        local c = s:sub(i, i)
        local b = string.byte(c)
        if b < 32 then
            if c == '\n' then table.insert(r, '\\n')
            elseif c == '\r' then table.insert(r, '\\r')
            elseif c == '\t' then table.insert(r, '\\t')
            elseif c == '\b' then table.insert(r, '\\b')
            elseif c == '\f' then table.insert(r, '\\f')
            else table.insert(r, string.format('\\u%04x', b)) end
        elseif b == 34 then table.insert(r, '\\"')
        elseif b == 92 then table.insert(r, '\\\\')
        elseif opts and opts.escape_slash and b == 47 then table.insert(r, '\\/')
        elseif opts and opts.escape_unicode and b > 127 then table.insert(r, string.format('\\u%04x', b))
        else table.insert(r, c) end
    end
    table.insert(r, '"')
    return table.concat(r)
end

function encode_arr(arr, opts)
    local parts = {}
    for _, v in ipairs(arr) do
        table.insert(parts, _M._encode_lua(v, opts))
    end
    if opts and opts.pretty_print then
        return "[\n  " .. table.concat(parts, ",\n  ") .. "\n]"
    end
    return "[" .. table.concat(parts, ",") .. "]"
end

function encode_obj(obj, opts)
    local parts = {}
    local keys = {}
    for k in pairs(obj) do table.insert(keys, k) end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v = obj[k]
        if type(v) ~= "function" and v ~= nil then
            table.insert(parts, encode_str(tostring(k), opts) .. ":" .. _M._encode_lua(v, opts))
        end
    end
    if opts and opts.pretty_print then
        return "{\n  " .. table.concat(parts, ",\n  ") .. "\n}"
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

-- ============================================
-- 工具函数
-- ============================================

function _M.get_error_message(code)
    local msgs = {
        [_M.ERROR.INVALID_INPUT] = "Invalid input",
        [_M.ERROR.STACK_OVERFLOW] = "Stack overflow",
        [_M.ERROR.UNEXPECTED_TOKEN] = "Unexpected token",
        [_M.ERROR.INVALID_ESCAPE] = "Invalid escape",
        [_M.ERROR.INVALID_NUMBER] = "Invalid number",
        [_M.ERROR.INVALID_STRING] = "Invalid string",
        [_M.ERROR.INVALID_UTF8] = "Invalid UTF-8",
        [_M.ERROR.TRAILING_COMMA] = "Trailing comma",
        [_M.ERROR.EXPECTED_COLON] = "Expected colon",
    }
    return msgs[code] or "Unknown error"
end

function _M.is_available() return ok_c end

function _M.get_info()
    return {
        available = ok_c,
        version = _M._VERSION,
        name = _M._NAME,
        backend = ok_c and "C (simdjson)" or "Lua",
    }
end

function _M.pretty(value) return _M.encode(value, {pretty_print = true}) end

function _M.is_valid(json_str)
    local r = _M.parse(json_str)
    return r ~= nil
end

return _M
