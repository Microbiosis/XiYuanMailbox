--[[
    JSON Parser Module
    JSON 解析器模块

    安全的 JSON 解析实现，支持字符串、数字、布尔值、null、数组和对象

    Author: Microbiosis (明微)
]]
local _M = {}

--[[
    Error codes for JSON parsing / JSON 解析错误码
    @module _M.json_errors
    Author: Microbiosis (明微)
]]
local json_errors = {
    INVALID_CHAR = "E001",      -- Invalid character / 无效字符
    UNEXPECTED_END = "E002",    -- Unexpected end of input / 输入意外结束
    EXPECTED_KEY = "E003",      -- Expected object key / 期望对象键
    EXPECTED_COLON = "E004",    -- Expected colon / 期望冒号
    EXPECTED_VALUE = "E005",    -- Expected value / 期望值
    INVALID_TRUE = "E006",      -- Invalid true literal / 无效的true字面量
    INVALID_FALSE = "E007",     -- Invalid false literal / 无效的false字面量
    INVALID_NULL = "E008",      -- Invalid null literal / 无效的null字面量
    INVALID_NUMBER = "E009",    -- Invalid number / 无效的数字
    UNTERMINATED_STRING = "E010", -- Unterminated string / 未终止的字符串
    INVALID_ESCAPE = "E011",    -- Invalid escape sequence / 无效的转义序列
    INVALID_TOKEN = "E012",     -- Invalid token / 无效的标记
}
_M.json_errors = json_errors
--[[
    Skip whitespace characters / 跳过空白字符
    @param str string Input string / 输入字符串
    @param pos number Current position / 当前位置
    @return number New position after whitespace / 空白后的新位置
    Author: Microbiosis (明微)
]]
local function skip_whitespace(str, pos)
    while pos <= #str and str:sub(pos, pos):match("%s") do
        pos = pos + 1
    end
    return pos
end
--[[
    Find matching closing bracket / 查找匹配的闭括号
    Handles nested brackets and escaped strings / 处理嵌套括号和转义字符串
    @param str string Input string / 输入字符串
    @param pos number Opening bracket position / 开括号位置
    @param open_char string Opening bracket / 开括号
    @param close_char string Closing bracket / 闭括号
    @return number|nil Position after closing bracket / 闭括号后的位置
    @return string|nil Error code / 错误码
    Author: Microbiosis (明微)
]]
-- luacheck: globals parse_value
parse_value = nil  -- Will be defined later / 将在后面定义
local function find_matching_bracket(str, pos, open_char, close_char)
    local depth = 1
    local in_string = false
    local escaped = false

    pos = pos + 1  -- Skip opening bracket / 跳过开括号

    while pos <= #str do
        local c = str:sub(pos, pos)

        if escaped then
            escaped = false
        elseif c == "\\" then
            escaped = true
        elseif c == '"' then
            in_string = not in_string
        elseif not in_string then
            if c == open_char then
                depth = depth + 1
            elseif c == close_char then
                depth = depth - 1
                if depth == 0 then
                    return pos + 1, nil  -- Return position after close bracket / 返回闭括号后的位置
                end
            end
        end

        pos = pos + 1
    end

    return nil, json_errors.UNEXPECTED_END
end
--[[
    Parse JSON string literal / 解析JSON字符串字面量
    @param content string JSON string content / JSON字符串内容
    @param start_pos number Starting position / 起始位置
    @return string|nil Extracted string / 提取的字符串
    @return number|nil New position / 新位置
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
local function parse_string(content, start_pos)
    if content:sub(start_pos, start_pos) ~= '"' then
        return nil, start_pos, json_errors.INVALID_CHAR .. ": Not a string at position " .. start_pos
    end

    local result = {}
    local pos = start_pos + 1
    local escaped = false

    while pos <= #content do
        local char = content:sub(pos, pos)

        if escaped then
            -- Handle escape sequences / 处理转义序列
            if char == "n" then
                table.insert(result, "\n")
            elseif char == "t" then
                table.insert(result, "\t")
            elseif char == "r" then
                table.insert(result, "\r")
            elseif char == "\\" then
                table.insert(result, "\\")
            elseif char == '"' then
                table.insert(result, '"')
            elseif char == "u" then
                -- Unicode escape / Unicode转义
                local hex = content:sub(pos + 1, pos + 4)
                if hex:match("^[0-9a-fA-F]+$") then
                    table.insert(result, "")
                    pos = pos + 4
                end
            else
                table.insert(result, char)
            end
            escaped = false
        elseif char == "\\" then
            escaped = true
        elseif char == '"' then
            return table.concat(result), pos + 1, nil  -- Return with position after quote / 返回引号后的位置
        else
            table.insert(result, char)
        end

        pos = pos + 1
    end

    return nil, pos, json_errors.UNTERMINATED_STRING
end
--[[
    Parse JSON number literal / 解析JSON数字字面量
    @param content string JSON content / JSON内容
    @param start_pos number Starting position / 起始位置
    @return number|nil Parsed number / 解析的数字
    @return number|nil New position / 新位置
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
local function parse_number(content, start_pos)
    -- Match number pattern / 匹配数字模式
    local num_str = content:match("^%-?%d+%.?%d*[eE]?%-?%d*", start_pos)
    if num_str and #num_str > 0 then
        local num = tonumber(num_str)
        if num then
            return num, start_pos + #num_str, nil
        end
    end
    return nil, start_pos, json_errors.INVALID_NUMBER .. ": Invalid number at position " .. start_pos
end
--[[
    Parse JSON literal (true/false/null) / 解析JSON字面量 (true/false/null)
    @param content string JSON content / JSON内容
    @param start_pos number Starting position / 起始位置
    @return any Parsed value / 解析的值
    @return number|nil New position / 新位置
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
local function parse_literal(content, start_pos)
    local remaining = content:sub(start_pos, start_pos + 4)

    if remaining:match("^true[%,%]%}%s]") or remaining == "true" then
        return true, start_pos + 4, nil
    elseif remaining:sub(1, 5):match("^false[%,%]%}%s]") or remaining:sub(1, 5) == "false" then
        return false, start_pos + 5, nil
    elseif remaining:sub(1, 4):match("^null[%,%]%}%s]") or remaining:sub(1, 4) == "null" then
        return nil, start_pos + 4, nil
    end

    return nil, start_pos, json_errors.INVALID_TOKEN .. ": Invalid literal at position " .. start_pos
end
--[[
    Parse JSON array / 解析JSON数组
    @param content string JSON array string / JSON数组字符串
    @param start_pos number Starting position / 起始位置
    @return table|nil Parsed array / 解析后的数组
    @return number|nil New position / 新位置
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
local function parse_array(content, start_pos)
    if content:sub(start_pos, start_pos) ~= "[" then
        return nil, start_pos, json_errors.INVALID_CHAR .. ": Not an array at position " .. start_pos
    end

    -- Find matching bracket / 查找匹配的括号
    local end_pos, err = find_matching_bracket(content, start_pos, "[", "]")
    if not end_pos then
        return nil, start_pos, err
    end

    local inner = content:sub(start_pos + 1, end_pos - 2)  -- Exclude brackets / 排除括号
    local arr = {}

    -- Empty array / 空数组
    local trimmed = inner:match("^%s*(.-)%s*$")
    if not trimmed or trimmed == "" then
        return arr, end_pos, nil
    end

    -- Parse elements / 解析元素
    local pos = 1
    local index = 1

    while pos <= #inner do
        pos = skip_whitespace(inner, pos)
        if pos > #inner then break end

        local value, new_pos, parse_err = parse_value(inner, pos)
        if parse_err then
            return nil, start_pos + pos, parse_err
        end

        arr[index] = value
        index = index + 1
        pos = new_pos

        -- Skip comma / 跳过逗号
        pos = skip_whitespace(inner, pos)
        if inner:sub(pos, pos) == "," then
            pos = pos + 1
        end
    end

    return arr, end_pos, nil
end
--[[
    Parse JSON object / 解析JSON对象
    @param content string JSON object string / JSON对象字符串
    @param start_pos number Starting position / 起始位置
    @return table|nil Parsed object / 解析后的对象
    @return number|nil New position / 新位置
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
local function parse_object(content, start_pos)
    if content:sub(start_pos, start_pos) ~= "{" then
        return nil, start_pos, json_errors.INVALID_CHAR .. ": Not an object at position " .. start_pos
    end

    -- Find matching brace / 查找匹配的大括号
    local end_pos, err = find_matching_bracket(content, start_pos, "{", "}")
    if not end_pos then
        return nil, start_pos, err
    end

    local inner = content:sub(start_pos + 1, end_pos - 2)  -- Exclude braces / 排除大括号
    local obj = {}

    -- Empty object / 空对象
    local trimmed = inner:match("^%s*(.-)%s*$")
    if not trimmed or trimmed == "" then
        return obj, end_pos, nil
    end

    -- Parse key-value pairs / 解析键值对
    local pos = 1

    while pos <= #inner do
        pos = skip_whitespace(inner, pos)
        if pos > #inner then break end

        -- Parse key / 解析键
        if inner:sub(pos, pos) ~= '"' then
            return nil, start_pos + pos, json_errors.EXPECTED_KEY .. ": Expected key at position " .. pos
        end

        local key, key_end, key_err = parse_string(inner, pos)
        if key_err then
            return nil, start_pos + pos, key_err
        end

        pos = key_end

        -- Skip colon / 跳过冒号
        pos = skip_whitespace(inner, pos)
        if inner:sub(pos, pos) ~= ":" then
            return nil, start_pos + pos, json_errors.EXPECTED_COLON .. ": Expected colon at position " .. pos
        end
        pos = pos + 1

        -- Parse value / 解析值
        local value, new_pos, parse_err = parse_value(inner, pos)
        if parse_err then
            return nil, start_pos + pos, parse_err
        end

        obj[key] = value
        pos = new_pos

        -- Skip comma / 跳过逗号
        pos = skip_whitespace(inner, pos)
        if inner:sub(pos, pos) == "," then
            pos = pos + 1
        end
    end

    return obj, end_pos, nil
end
--[[
    Parse JSON value (recursive dispatcher) / 解析JSON值（递归分发器）
    @param content string JSON content / JSON内容
    @param start_pos number Starting position / 起始位置
    @return any Parsed value / 解析的值
    @return number|nil New position / 新位置
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
-- luacheck: ignore 211
local function parse_value(content, start_pos)
    local pos = skip_whitespace(content, start_pos)

    if pos > #content then
        return nil, pos, json_errors.UNEXPECTED_END
    end

    local first_char = content:sub(pos, pos)

    -- String / 字符串
    if first_char == '"' then
        return parse_string(content, pos)

    -- Object / 对象
    elseif first_char == "{" then
        return parse_object(content, pos)

    -- Array / 数组
    elseif first_char == "[" then
        return parse_array(content, pos)

    -- Literal / 字面量
    elseif first_char == "t" or first_char == "f" or first_char == "n" then
        return parse_literal(content, pos)

    -- Number / 数字
    elseif first_char == "-" or first_char:match("%d") then
        return parse_number(content, pos)

    -- Invalid / 无效
    else
        return nil, pos, json_errors.INVALID_CHAR .. ": Unexpected character '" .. first_char .. "' at position " .. pos
    end
end
--============================================
-- Public API
--============================================
--[[
    Safe JSON decode / 安全 JSON 解码
    @param content string JSON string / JSON 字符串
    @return table|nil Parsed data / 解析后的数据
    @return string|nil Error message / 错误消息
]]
function _M.safe_json_decode(content)
    if not content or content == "" then
        return nil, "Empty content"
    end

    -- Try cjson first / 优先使用 cjson
    local ok, result = pcall(require, "cjson")
    if ok and result then
        local decode_ok, data = pcall(result.decode, result, content)
        if decode_ok then
            return data, nil
        end
    end

    -- Try cjson.safe / 尝试 cjson.safe
    local ok_safe, cjson_safe = pcall(require, "cjson.safe")
    if ok_safe and cjson_safe then
        local data, err = cjson_safe.decode(content)
        if data then
            return data, nil
        else
            return nil, err or "JSON decode failed"
        end
    end

    -- Fallback: Manual JSON parser / 回退：手动解析器
    return parse_object(content, 1)
end
--[[
    Parse JSON object (Entry point) / 解析JSON对象（入口点）
    @param content string JSON object string / JSON对象字符串
    @return table|nil Parsed object / 解析后的对象
    @return string|nil Error message / 错误消息
]]
function _M.parse_object(content)
    if type(content) ~= "string" or content == "" then
        return nil, "Empty content"
    end

    if content:sub(1, 1) ~= "{" then
        return nil, "Not a JSON object"
    end

    local result, _, err = parse_object(content, 1)
    return result, err
end
--[[
    Parse JSON array (Entry point) / 解析JSON数组（入口点）
    @param content string JSON array string / JSON数组字符串
    @return table|nil Parsed array / 解析后的数组
    @return string|nil Error message / 错误消息
]]
function _M.parse_array(content)
    if type(content) ~= "string" or content == "" then
        return nil, "Empty content"
    end

    if content:sub(1, 1) ~= "[" then
        return nil, "Not a JSON array"
    end

    local result, _, err = parse_array(content, 1)
    return result, err
end
--[[
    Parse JSON string (Entry point) / 解析JSON字符串（入口点）
    @param content string JSON string / JSON字符串
    @return string|nil Parsed string / 解析后的字符串
    @return string|nil Error message / 错误消息
]]
function _M.parse_string(content)
    if type(content) ~= "string" or content == "" then
        return nil, "Empty content"
    end

    local result, _, err = parse_string(content, 1)
    return result, err
end
--[[
    Parse JSON number (Entry point) / 解析JSON数字（入口点）
    @param content string JSON content / JSON内容
    @return number|nil Parsed number / 解析的数字
    @return string|nil Error message / 错误消息
]]
function _M.parse_number(content)
    if type(content) ~= "string" or content == "" then
        return nil, "Empty content"
    end

    local result, _, err = parse_number(content, 1)
    return result, err
end
--[[
    Parse JSON boolean (Entry point) / 解析JSON布尔值（入口点）
    @param content string JSON content / JSON内容
    @return boolean|nil Parsed boolean / 解析的布尔值
    @return string|nil Error message / 错误消息
]]
function _M.parse_boolean(content)
    if type(content) ~= "string" or content == "" then
        return nil, "Empty content"
    end

    local result, _, err = parse_literal(content, 1)
    if err then
        return nil, err
    end
    if result == nil then
        return nil, "Invalid boolean"
    end
    return result, nil
end
--[[
    Manual JSON parser for simple cases / 简单情况的手动 JSON 解析器
    @param content string JSON string / JSON 字符串
    @return table|nil Parsed data / 解析后的数据
    @return string|nil Error message / 错误消息
]]
function _M.manual_json_parse(content)
    -- Remove whitespace / 移除空白
    content = content:match("^%s*(.-)%s*$")

    if not content or content == "" then
        return nil, "Empty content"
    end

    -- Parse based on type / 根据类型解析
    local first_char = content:sub(1, 1)

    if first_char == "{" then
        return parse_object(content, 1)
    elseif first_char == "[" then
        return parse_array(content, 1)
    elseif first_char == '"' then
        return parse_string(content, 1)
    elseif first_char == "t" or first_char == "f" then
        return parse_literal(content, 1)
    elseif first_char == "n" then
        return parse_literal(content, 1)
    else
        return parse_number(content, 1)
    end
end
return _M
