---
--- 汐源邮箱网络工具模块
--- URL 解析、编码等网络辅助功能
---

local xiyuan_net = {}

-- ============================================
-- URL 解析
-- ============================================

--- 解析 URL
function xiyuan_net.parse_url(url)
    local parsed = {
        scheme = nil,
        username = nil,
        password = nil,
        host = nil,
        port = nil,
        path = nil,
        query = nil,
        fragment = nil,
    }

    -- 解析 scheme
    local scheme, rest = url:match("^(%w+)://(.+)")
    if not scheme then
        return nil, "Invalid URL: no scheme"
    end
    parsed.scheme = scheme:lower()

    -- 解析认证信息
    local auth_rest = rest
    local at_pos = rest:find("@")
    if at_pos then
        local auth = rest:sub(1, at_pos - 1)
        auth_rest = rest:sub(at_pos + 1)

        local user_pass = auth:match("^([^:]+):(.*)$")
        if user_pass then
            parsed.username = xiyuan_net.url_decode(user_pass[1])
            parsed.password = xiyuan_net.url_decode(user_pass[2])
        else
            parsed.username = xiyuan_net.url_decode(auth)
        end
    end

    -- 解析 host 和 port
    local host_port = auth_rest
    local path_start = auth_rest:find("/")
    if path_start then
        host_port = auth_rest:sub(1, path_start - 1)
        local path_query = auth_rest:sub(path_start)
        parsed.path = path_query

        -- 解析 query 和 fragment
        local query_pos = path_query:find("?")
        local fragment_pos = path_query:find("#")

        if fragment_pos then
            if query_pos and query_pos < fragment_pos then
                parsed.query = path_query:sub(query_pos + 1, fragment_pos - 1)
            end
            parsed.fragment = path_query:sub(fragment_pos + 1)
        elseif query_pos then
            parsed.query = path_query:sub(query_pos + 1)
        end

        -- 清理 path
        parsed.path = (parsed.path or ""):gsub("[?#].*$", "")
    end

    -- 解析端口
    local colon_pos = host_port:find(":")
    if colon_pos then
        parsed.host = host_port:sub(1, colon_pos - 1)
        parsed.port = tonumber(host_port:sub(colon_pos + 1))
    else
        parsed.host = host_port
        -- 默认端口
        if parsed.scheme == "https" then
            parsed.port = 443
        elseif parsed.scheme == "http" then
            parsed.port = 80
        elseif parsed.scheme == "imap" then
            parsed.port = 993
        elseif parsed.scheme == "imaps" then
            parsed.port = 993
        elseif parsed.scheme == "smtp" then
            parsed.port = 25
        elseif parsed.scheme == "smtps" then
            parsed.port = 465
        elseif parsed.scheme == "pop3" then
            parsed.port = 110
        elseif parsed.scheme == "pop3s" then
            parsed.port = 995
        end
    end

    return parsed
end

--- 构建 URL
function xiyuan_net.build_url(parsed)
    local url = {}

    -- scheme
    table.insert(url, parsed.scheme or "http")
    table.insert(url, "://")

    -- 认证信息
    if parsed.username then
        table.insert(url, xiyuan_net.url_encode(parsed.username))
        if parsed.password then
            table.insert(url, ":" .. xiyuan_net.url_encode(parsed.password))
        end
        table.insert(url, "@")
    end

    -- host
    table.insert(url, parsed.host or "")

    -- port
    if parsed.port then
        table.insert(url, ":" .. tostring(parsed.port))
    end

    -- path
    table.insert(url, parsed.path or "/")

    -- query
    if parsed.query then
        table.insert(url, "?" .. parsed.query)
    end

    -- fragment
    if parsed.fragment then
        table.insert(url, "#" .. parsed.fragment)
    end

    return table.concat(url)
end

-- ============================================
-- URL 编码/解码
-- ============================================

local xiyuan_string = require("xiyuan.xiyuan_utils").string

--- URL 编码
function xiyuan_net.url_encode(str, encode_slash)
    return xiyuan_string.url_encode(str, encode_slash)
end

--- URL 解码
function xiyuan_net.url_decode(str)
    return xiyuan_string.url_decode(str)
end

-- ============================================
-- Query String 解析
-- ============================================

--- 解析查询字符串
function xiyuan_net.parse_query(query_str)
    local params = {}

    if not query_str or query_str == "" then
        return params
    end

    for pair in query_str:gmatch("[^&]+") do
        local key, value = pair:match("([^=]+)=?(.*)")
        if key then
            key = xiyuan_net.url_decode(key)
            value = xiyuan_net.url_decode(value or "")
            params[key] = value
        end
    end

    return params
end

--- 构建查询字符串
function xiyuan_net.build_query(params)
    local parts = {}

    for key, value in pairs(params) do
        table.insert(parts, xiyuan_net.url_encode(key) .. "=" .. xiyuan_net.url_encode(value))
    end

    return table.concat(parts, "&")
end

--- 解析带数组的查询字符串
function xiyuan_net.parse_query_array(query_str)
    local params = {}

    if not query_str or query_str == "" then
        return params
    end

    for pair in query_str:gmatch("[^&]+") do
        local key, value = pair:match("([^=]+)=?(.*)")
        if key then
            key = xiyuan_net.url_decode(key)
            value = xiyuan_net.url_decode(value or "")

            -- 检查是否是数组格式 key[]
            local array_key = key:match("^(.+)%[%]$")
            if array_key then
                if not params[array_key] then
                    params[array_key] = {}
                end
                table.insert(params[array_key], value)
            else
                params[key] = value
            end
        end
    end

    return params
end

-- ============================================
-- IP 和主机名工具
-- ============================================

--- 检查是否是 IP 地址
function xiyuan_net.is_ip_address(host)
    -- IPv4
    if host:match("^%d+%.%d+%.%d+%.%d+$") then
        return "ipv4"
    end

    -- IPv6 (简化)
    if host:find(":") then
        return "ipv6"
    end

    return false
end

--- 解析主机名和端口
function xiyuan_net.parse_host_port(host_port)
    local host, port = host_port:match("^([^:]+):(.+)$")
    if host then
        return host, tonumber(port)
    end
    return host_port, nil
end

--- 构建主机名和端口字符串
function xiyuan_net.build_host_port(host, port)
    if port then
        return host .. ":" .. tostring(port)
    end
    return host
end

-- ============================================
-- 邮件地址解析
-- ============================================

--- 解析邮件地址
function xiyuan_net.parse_email(email)
    -- 格式: "Display Name" <user@domain> 或 user@domain
    local display_name, user_domain = email:match("^\"([^\"]+)\"%s*<(.+)>$")
    if not display_name then
        display_name, user_domain = email:match("^(.-)%s*<(.+)>$")
    end
    if not display_name then
        user_domain = email
    end

    if user_domain then
        user_domain = user_domain:gsub("%s+", "")
        local user, domain = user_domain:match("^([^@]+)@(.+)$")
        if user and domain then
            return {
                email = email,
                display_name = display_name,
                user = user,
                domain = domain,
                address = user .. "@" .. domain,
            }
        end
    end

    return {
        email = email,
        display_name = nil,
        user = nil,
        domain = nil,
        address = nil,
    }
end

--- 构建邮件地址
function xiyuan_net.build_email(parsed)
    if parsed.display_name and parsed.display_name ~= "" then
        return string.format("%q <%s@%s>", parsed.display_name, parsed.user, parsed.domain)
    end
    return parsed.address or (parsed.user .. "@" .. parsed.domain)
end

-- ============================================
-- DNS 工具（简化实现）
-- ============================================

--- 解析域名
function xiyuan_net.parse_domain(domain)
    -- 简化实现
    local parts = {}
    for part in domain:gmatch("[^.]+") do
        table.insert(parts, part)
    end

    return {
        domain = domain,
        parts = parts,
        tld = parts[#parts],
        sld = parts[#parts - 1],  -- second level domain
    }
end

--- 检查域名是否有效
function xiyuan_net.is_valid_domain(domain)
    if not domain or domain == "" then
        return false
    end

    -- 基本检查
    if #domain > 253 then
        return false
    end

    -- 字符检查
    if not domain:match("^[%w%-%.]+$") then
        return false
    end

    -- TLD 检查
    if not domain:match("%.[a-zA-Z]+$") then
        return false
    end

    return true
end

-- ============================================
-- 端口工具
-- ============================================

--- 常用端口
xiyuan_net.WELL_KNOWN_PORTS = {
    http = 80,
    https = 443,
    imap = 143,
    imaps = 993,
    pop3 = 110,
    pop3s = 995,
    smtp = 25,
    smtps = 465,
    ssh = 22,
    ftp = 21,
    telnet = 23,
}

--- 获取服务的默认端口
function xiyuan_net.get_default_port(service)
    return xiyuan_net.WELL_KNOWN_PORTS[service:lower()]
end

--- 检查端口是否有效
function xiyuan_net.is_valid_port(port)
    port = tonumber(port)
    return port and port >= 1 and port <= 65535
end

return xiyuan_net
