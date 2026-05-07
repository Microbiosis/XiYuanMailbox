--[[
XiYuanTemplateHelpers.lua - XiYuan Mailbox 模板助手函数

汐源邮箱 - 潮汐之源，连接无限

内置助手函数库。
]]

local XiYuanTemplateHelpers = {}

--- 注册默认助手函数到引擎
-- @tparam XiYuanTemplateEngine engine 引擎实例
--- function XiYuanTemplateHelpers.register default helpers @en Function XiYuanTemplateHelpers.register default helpers
function XiYuanTemplateHelpers.register_default_helpers(engine)
    -- 格式化日期
    engine:register_helper("date", function(format, timestamp)
        format = format or "%Y-%m-%d"
        timestamp = timestamp or os.time()
        return os.date(format, timestamp)
    end)

    -- 大写
    engine:register_helper("upper", function(str)
        return str and str:upper() or ""
    end)

    -- 小写
    engine:register_helper("lower", function(str)
        return str and str:lower() or ""
    end)

    -- 首字母大写
    engine:register_helper("capitalize", function(str)
        if not str or str == "" then return "" end
        return str:sub(1, 1):upper() .. str:sub(2):lower()
    end)

    -- 截断
    engine:register_helper("truncate", function(str, length, suffix)
        length = tonumber(length) or 50
        suffix = suffix or "..."
        if not str or #str <= length then
            return str or ""
        end
        return str:sub(1, length) .. suffix
    end)

    -- 替换
    engine:register_helper("replace", function(str, from, to)
        if not str then return "" end
        return (str:gsub(from, to))
    end)

    -- 默认值
    engine:register_helper("default", function(value, default)
        if value == nil or value == "" then
            return default or ""
        end
        return value
    end)

    -- 条件助手
    engine:register_helper("eq", function(a, b)
        return a == b
    end)

    engine:register_helper("ne", function(a, b)
        return a ~= b
    end)

    engine:register_helper("gt", function(a, b)
        return a > b
    end)

    engine:register_helper("lt", function(a, b)
        return a < b
    end)

    engine:register_helper("and", function(...)
        for i = 1, select("#", ...) do
            if not select(i, ...) then
                return false
            end
        end
        return true
    end)

    engine:register_helper("or", function(...)
        for i = 1, select("#", ...) do
            if select(i, ...) then
                return true
            end
        end
        return false
    end)

    -- 长度
    engine:register_helper("length", function(arr)
        if type(arr) == "table" then
            return #arr
        elseif type(arr) == "string" then
            return #arr
        end
        return 0
    end)

    -- 重复
    engine:register_helper("repeat", function(str, count)
        count = tonumber(count) or 1
        local result = {}
        for i = 1, count do
            result[i] = str
        end
        return table.concat(result)
    end)

    -- 分割
    engine:register_helper("split", function(str, sep)
        if not str then return {} end
        sep = sep or " "
        local result = {}
        for part in str:gmatch("[^" .. sep .. "]+") do
            table.insert(result, part)
        end
        return result
    end)

    -- 连接
    engine:register_helper("join", function(arr, sep)
        if type(arr) ~= "table" then return tostring(arr) end
        sep = sep or ", "
        return table.concat(arr, sep)
    end)

    -- 去除空白
    engine:register_helper("trim", function(str)
        if not str then return "" end
        return str:match("^%s*(.-)%s*$") or ""
    end)

    -- 缩进
    engine:register_helper("indent", function(str, spaces)
        str = tostring(str or "")
        spaces = tonumber(spaces) or 2
        local prefix = string.rep(" ", spaces)
        return prefix .. str:gsub("\n", "\n" .. prefix)
    end)

    -- 左填充
    engine:register_helper("leftPad", function(str, width, char)
        if not str then str = "" end
        width = tonumber(width) or 0
        char = char or " "
        local pad = string.rep(char, math.max(0, width - #tostring(str)))
        return pad .. tostring(str)
    end)

    -- 右填充
    engine:register_helper("rightPad", function(str, width, char)
        if not str then str = "" end
        width = tonumber(width) or 0
        char = char or " "
        local pad = string.rep(char, math.max(0, width - #tostring(str)))
        return tostring(str) .. pad
    end)

    -- 去除HTML标签
    engine:register_helper("stripTags", function(str)
        if not str then return "" end
        return (str:gsub("<[^>]+>", ""))
    end)

    -- 换行转BR
    engine:register_helper("nl2br", function(str)
        if not str then return "" end
        return (str:gsub("\n", "<br>"))
    end)

    -- JSON编码
    engine:register_helper("json_encode", function(obj)
        local ok, json = pcall(require, "cjson")
        if ok then
            return json.encode(obj)
        end
        local function encode_value(v)
            if type(v) == "nil" then
                return "null"
            elseif type(v) == "boolean" then
                return tostring(v)
            elseif type(v) == "number" then
                return tostring(v)
            elseif type(v) == "string" then
                return '"' .. v:gsub('[\\"\n\r\t]', {
                    ['\\'] = '\\\\', ['"'] = '\\"',
                    ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t',
                }) .. '"'
            elseif type(v) == "table" then
                local is_array = #v > 0 or next(v) == nil
                local parts = {}
                if is_array then
                    for _, item in ipairs(v) do
                        table.insert(parts, encode_value(item))
                    end
                    return "[" .. table.concat(parts, ",") .. "]"
                else
                    for k, val in pairs(v) do
                        if type(k) == "string" then
                            table.insert(parts, '"' .. k:gsub('\\', '\\\\'):gsub('"', '\\"') .. '":' .. encode_value(val))
                        end
                    end
                    return "{" .. table.concat(parts, ",") .. "}"
                end
            else
                return "null"
            end
        end
        return encode_value(obj)
    end)

    -- URL编码
    engine:register_helper("urlencode", function(str)
        if not str then return "" end
        return (str:gsub("[^%w]", function(c)
            return string.format("%%%02X", string.byte(c))
        end))
    end)

    -- 数学助手
    engine:register_helper("add", function(a, b)
        return (tonumber(a) or 0) + (tonumber(b) or 0)
    end)

    engine:register_helper("subtract", function(a, b)
        return (tonumber(a) or 0) - (tonumber(b) or 0)
    end)

    engine:register_helper("multiply", function(a, b)
        return (tonumber(a) or 1) * (tonumber(b) or 1)
    end)

    engine:register_helper("divide", function(a, b)
        b = tonumber(b) or 1
        if b == 0 then return 0 end
        return (tonumber(a) or 0) / b
    end)

    engine:register_helper("modulo", function(a, b)
        b = tonumber(b) or 1
        if b == 0 then return 0 end
        return (tonumber(a) or 0) % b
    end)

    engine:register_helper("round", function(num)
        return math.floor((tonumber(num) or 0) + 0.5)
    end)

    engine:register_helper("floor", function(num)
        return math.floor(tonumber(num) or 0)
    end)

    engine:register_helper("ceil", function(num)
        return math.ceil(tonumber(num) or 0)
    end)

    engine:register_helper("abs", function(num)
        return math.abs(tonumber(num) or 0)
    end)

    engine:register_helper("min", function(a, b)
        return math.min(tonumber(a) or 0, tonumber(b) or 0)
    end)

    engine:register_helper("max", function(a, b)
        return math.max(tonumber(a) or 0, tonumber(b) or 0)
    end)

    engine:register_helper("random", function(min, max)
        min = tonumber(min) or 0
        max = tonumber(max) or 100
        return math.random(min, max)
    end)

    -- UUID
    engine:register_helper("uuid", function()
        return string.format("%08x-%04x-%04x-%04x-%012x",
            math.random(0, 0xffffffff),
            math.random(0, 0xffff),
            math.random(0, 0xffff),
            math.random(0, 0xffff),
            math.random(0, 0xffffffffffff))
    end)

    -- 居中
    engine:register_helper("center", function(str, width)
        str = tostring(str or "")
        width = tonumber(width) or 80
        local padding = math.max(0, width - #str)
        local left_pad = math.floor(padding / 2)
        return string.rep(" ", left_pad) .. str .. string.rep(" ", padding - left_pad)
    end)

    -- 数组助手
    engine:register_helper("first", function(arr)
        if type(arr) == "table" and #arr > 0 then
            return arr[1]
        end
        return nil
    end)

    engine:register_helper("last", function(arr)
        if type(arr) == "table" and #arr > 0 then
            return arr[#arr]
        end
        return nil
    end)

    engine:register_helper("slice", function(arr, start, end_idx)
        if type(arr) ~= "table" then return {} end
        start = tonumber(start) or 1
        end_idx = tonumber(end_idx) or #arr
        local result = {}
        for i = start, end_idx do
            if arr[i] then
                table.insert(result, arr[i])
            end
        end
        return result
    end)

    engine:register_helper("reverse", function(arr)
        if type(arr) ~= "table" then return {} end
        local result = {}
        for i = #arr, 1, -1 do
            table.insert(result, arr[i])
        end
        return result
    end)

    engine:register_helper("sort", function(arr)
        if type(arr) ~= "table" then return {} end
        local result = {}
        for i, v in ipairs(arr) do
            result[i] = v
        end
        table.sort(result)
        return result
    end)

    engine:register_helper("uniq", function(arr)
        if type(arr) ~= "table" then return {} end
        local seen = {}
        local result = {}
        for _, v in ipairs(arr) do
            if not seen[v] then
                seen[v] = true
                table.insert(result, v)
            end
        end
        return result
    end)

    engine:register_helper("compact", function(arr)
        if type(arr) ~= "table" then return {} end
        local result = {}
        for _, v in pairs(arr) do
            if v ~= nil and v ~= false and v ~= "" then
                table.insert(result, v)
            end
        end
        return result
    end)

    engine:register_helper("keys", function(obj)
        if type(obj) ~= "table" then return {} end
        local result = {}
        for k, _ in pairs(obj) do
            table.insert(result, k)
        end
        return result
    end)

    engine:register_helper("values", function(obj)
        if type(obj) ~= "table" then return {} end
        local result = {}
        for _, v in pairs(obj) do
            table.insert(result, v)
        end
        return result
    end)

    -- 对象助手
    engine:register_helper("pick", function(obj, key)
        if type(obj) ~= "table" then return nil end
        return obj[key]
    end)

    engine:register_helper("omit", function(obj, key)
        if type(obj) ~= "table" then return {} end
        local result = {}
        for k, v in pairs(obj) do
            if k ~= key then
                result[k] = v
            end
        end
        return result
    end)

    engine:register_helper("typeof", function(val)
        return type(val)
    end)

    engine:register_helper("increment", function(val)
        return (tonumber(val) or 0) + 1
    end)

    engine:register_helper("decrement", function(val)
        return (tonumber(val) or 0) - 1
    end)

    engine:register_helper("negate", function(val)
        return not val
    end)

    engine:register_helper("gte", function(a, b)
        return (tonumber(a) or 0) >= (tonumber(b) or 0)
    end)

    engine:register_helper("lte", function(a, b)
        return (tonumber(a) or 0) <= (tonumber(b) or 0)
    end)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTemplateHelpers
