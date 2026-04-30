--[[
  xiyuan_net/url.lua - URL 解析和构建

  提供 RFC 3986 标准的 URL 解析和处理
]]

local Url = {}
Url.__index = Url

-- 解析 URL
function Url.parse(url_string)
    if not url_string or url_string == "" then
        return nil
    end

    local url = setmetatable({}, Url)

    -- 保存原始 URL
    url.raw = url_string

    -- 解析 scheme
    local scheme, rest = url_string:match("^([%w%+%-%.]+:)//(.+)")
    if not scheme then
        -- 没有 scheme 的 URL
        scheme = nil
        rest = url_string
    else
        url.scheme = scheme:lower():gsub(":$", "")
    end

    -- 解析 authority (user:password@host:port)
    local authority, path_and_query = rest:match("^([^/?#]+)(.*)")
    if authority then
        -- 解析 userinfo
        local userinfo, hostport = authority:match("^([^@]+)@(.+)")
        if userinfo then
            authority = hostport
            local user, password = userinfo:match("^([^:]+):(.+)")
            if user then
                url.username = Url.decode(user)
                url.password = Url.decode(password)
            else
                url.username = Url.decode(userinfo)
            end
        end

        -- 解析 host 和 port
        local host, port = authority:match("^([^:]+):(.+)")
        if host then
            url.host = host
            url.port = tonumber(port)
        else
            url.host = authority
        end
    end

    -- 解析 path, query, fragment
    if rest then
        local path, query, fragment = rest:match("^[^/?#]*([^?#]*)?(?:%?(.*))?(?:#(.*))?$")
        url.path = path or "/"
        url.query = query
        url.fragment = fragment
    else
        url.path = "/"
    end

    return url
end

-- 构建 URL
function Url.build(url)
    local parts = {}

    -- Scheme
    if url.scheme then
        table.insert(parts, url.scheme .. "://")
    end

    -- Username and password
    if url.username then
        local userpart = Url.encode(url.username)
        if url.password then
            userpart = userpart .. ":" .. Url.encode(url.password)
        end
        table.insert(parts, userpart .. "@")
    end

    -- Host
    if url.host then
        table.insert(parts, url.host)
    end

    -- Port
    if url.port then
        table.insert(parts, ":" .. tostring(url.port))
    end

    -- Path
    if url.path then
        table.insert(parts, url.path)
    elseif url.host then
        table.insert(parts, "/")
    end

    -- Query
    if url.query then
        table.insert(parts, "?" .. url.query)
    end

    -- Fragment
    if url.fragment then
        table.insert(parts, "#" .. url.fragment)
    end

    return table.concat(parts)
end

-- 编码 URL 组件
function Url.encode(str, reserved_chars)
    if not str then
        return ""
    end

    reserved_chars = reserved_chars or ""

    -- RFC 3986 unreserved characters
    local unreserved = "[A-Za-z0-9%-_.~]"

    local result = {}
    for i = 1, #str do
        local char = str:sub(i, i)
        local byte = str:byte(i)

        -- 检查是否是非保留字符
        if char:match(unreserved) then
            table.insert(result, char)
        elseif reserved_chars:find(char, 1, true) then
            table.insert(result, char)
        else
            table.insert(result, string.format("%%%02X", byte))
        end
    end

    return table.concat(result)
end

-- 解码 URL 组件
function Url.decode(str)
    if not str then
        return ""
    end

    return str:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)
end

-- 编码查询参数
function Url.encode_query(value)
    if type(value) == "table" then
        local parts = {}
        for k, v in pairs(value) do
            table.insert(parts, Url.encode(tostring(k)) .. "=" .. Url.encode(tostring(v)))
        end
        return table.concat(parts, "&")
    end
    return Url.encode(tostring(value))
end

-- 解码查询参数
function Url.decode_query(query_string)
    if not query_string or query_string == "" then
        return {}
    end

    local params = {}

    for pair in query_string:gmatch("[^&]+") do
        local key, value = pair:match("^([^=]+)=(.+)$")
        if key then
            params[Url.decode(key)] = Url.decode(value or "")
        else
            table.insert(params, Url.decode(pair))
        end
    end

    return params
end

-- 获取查询参数值
function Url.get_query_param(url, param_name)
    if not url.query then
        return nil
    end

    local params = Url.decode_query(url.query)
    return params[param_name]
end

-- 设置查询参数
function Url.set_query_param(url, param_name, param_value)
    local params = Url.decode_query(url.query or "")

    if param_value == nil then
        params[param_name] = nil
    else
        params[param_name] = param_value
    end

    local parts = {}
    for k, v in pairs(params) do
        if type(k) == "string" then
            table.insert(parts, Url.encode(k) .. "=" .. Url.encode(tostring(v)))
        else
            table.insert(parts, Url.encode(tostring(v)))
        end
    end

    url.query = #parts > 0 and table.concat(parts, "&") or nil

    return url
end

-- 添加查询参数
function Url.add_query_param(url, param_name, param_value)
    return Url.set_query_param(url, param_name, param_value)
end

-- 移除查询参数
function Url.remove_query_param(url, param_name)
    return Url.set_query_param(url, param_name, nil)
end

-- 合并 URL 和相对路径
function Url.resolve(base_url, relative_url)
    if not base_url then
        return Url.parse(relative_url)
    end

    base_url = type(base_url) == "string" and Url.parse(base_url) or base_url

    if not relative_url then
        return base_url
    end

    -- 绝对 URL
    if relative_url:match("^[%w%+%-%.]+://") then
        return Url.parse(relative_url)
    end

    local url = setmetatable({}, Url)

    -- 从 base URL 复制组件
    url.scheme = base_url.scheme
    url.host = base_url.host
    url.port = base_url.port
    url.username = base_url.username
    url.password = base_url.password

    -- 相对 URL 处理
    if relative_url:match("^//") then
        -- 协议相对 URL
        url.path = relative_url:match("^//[^/]*(.*)$") or "/"
        local query_frag = relative_url:match("//[^/]*/.*%?([^#]+)#?(.*)")
        -- 简化处理
        url.path = relative_url
    elseif relative_url:match("^/") then
        -- 绝对路径
        url.path = relative_url
    else
        -- 相对路径
        local base_path = base_url.path or "/"
        local dir = base_path:match("^(.*)/") or ""

        if dir == "" then
            dir = "/"
        end

        url.path = dir .. "/" .. relative_url
    end

    -- 规范化路径
    url.path = Url.normalize_path(url.path)

    return url
end

-- 规范化路径
function Url.normalize_path(path)
    if not path then
        return "/"
    end

    -- 移除多余的斜杠
    path = path:gsub("//+", "/")

    -- 处理 . 和 ..
    local parts = {}
    for part in path:gmatch("[^/]+") do
        if part == "." then
            -- 跳过当前目录
        elseif part == ".." then
            local prev = table.remove(parts)
            if prev == ".." then
                table.insert(parts, "..")
                table.insert(parts, "..")
            end
        else
            table.insert(parts, part)
        end
    end

    -- 重建路径
    local normalized = "/" .. table.concat(parts, "/")

    -- 确保以 / 结尾如果原来是 /
    if path:match("/$") and not normalized:match("/$") then
        normalized = normalized .. "/"
    end

    return normalized
end

-- 获取完整查询字符串
function Url.build_query(params)
    local parts = {}

    for key, value in pairs(params) do
        if type(value) == "table" then
            for _, v in ipairs(value) do
                table.insert(parts, Url.encode(tostring(key)) .. "=" .. Url.encode(tostring(v)))
            end
        else
            table.insert(parts, Url.encode(tostring(key)) .. "=" .. Url.encode(tostring(value)))
        end
    end

    return #parts > 0 and table.concat(parts, "&") or ""
end

-- 验证 URL
function Url.is_valid(url_string)
    local url = Url.parse(url_string)

    if not url or not url.scheme or not url.host then
        return false
    end

    -- 检查 scheme 是否有效
    local valid_schemes = {
        http = true, https = true, ftp = true, smtp = true,
        imap = true, pop3 = true, mailto = true, file = true,
    }

    if not valid_schemes[url.scheme] then
        return false
    end

    return true
end

-- 转换为字符串
function Url.__tostring(url)
    return Url.build(url)
end

Url.__index = Url

return Url
