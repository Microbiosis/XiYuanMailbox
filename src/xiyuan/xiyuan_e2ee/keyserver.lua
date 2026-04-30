--[[
  xiyuan_e2ee/keyserver - 密钥服务器集成

  支持 HKP (HTTP Keyserver Protocol) 和 WKD (Web Key Directory)
]]

local M = {}

-- 依赖
local xiyuan_crypto = require("xiyuan_crypto")

-- 常用密钥服务器
local DEFAULT_KEYSERVERS = {
    "hkps://keys.openpgp.org",
    "hkps://keyserver.ubuntu.com",
    "hkps://pgp.mit.edu",
}

-- HTTP 状态码
local HTTP_STATUS = {
    OK = 200,
    NOT_FOUND = 404,
    BAD_REQUEST = 400,
    SERVER_ERROR = 500,
}

-- 搜索结果
local SearchResult = {}
SearchResult.__index = SearchResult

function SearchResult.new(options)
    local self = setmetatable({}, SearchResult)
    self.key_id = options.key_id
    self.fingerprint = options.fingerprint
    self.identities = options.identities or {}
    self.public_key = options.public_key
    self.source = options.source
    self.created = os.time()
    return self
end

-- 查找公钥（通过 HKP）
function M.lookup_hkp(email, keyserver)
    keyserver = keyserver or DEFAULT_KEYSERVERS[1]

    -- 构建搜索 URL
    local search_url = keyserver .. "/pks/lookup"

    -- 参数
    local options = {
        search = email,
        op = "get",
        options = "mr",
    }

    -- 构建查询字符串
    local query_parts = {}
    for k, v in pairs(options) do
        table.insert(query_parts, k .. "=" .. require("socket.url").escape(v))
    end
    local query = table.concat(query_parts, "&")

    local full_url = search_url .. "?" .. query

    -- 发送 HTTP 请求
    local http = require("socket.http")
    local ltn12 = require("ltn12")

    local response_body = {}
    local request, code

    -- 同步 HTTP 请求（简化实现）
    -- 实际应该使用异步或 C 扩展
    pcall(function()
        request, code = http.request{
            url = full_url,
            sink = ltn12.sink.table(response_body),
            method = "GET",
        }
    end)

    if not request or code ~= HTTP_STATUS.OK then
        return nil, "Keyserver request failed: " .. (code or "unknown")
    end

    local body = table.concat(response_body)

    -- 检查是否是公钥
    if not body:match("-----BEGIN PGP PUBLIC KEY BLOCK-----") then
        return nil, "Key not found"
    end

    -- 解析公钥
    local key_data = M.parse_armored_key(body)
    if key_data then
        return SearchResult.new({
            key_id = key_data.key_id,
            fingerprint = key_data.fingerprint,
            identities = key_data.identities,
            public_key = body,
            source = keyserver,
        })
    end

    return nil, "Failed to parse key"
end

-- 查找公钥（通过 WKD）
function M.lookup_wkd(email, options)
    options = options or {}

    local domain = email:match("@(.+)$")
    if not domain then
        return nil, "Invalid email address"
    end

    -- WKD 域名
    local wkd_domain = "openpgpkey." .. domain

    -- 协议
    local protocol = options.secure ~= false and "https" or "http"

    -- 计算用户 ID 的哈希（使用 Z-Base-32）
    local user_id_hash = M.wkd_user_id_hash(email)

    -- 构建 URL
    local url = protocol .. "://" .. wkd_domain .. "/.well-known/openpgpkey/hu/" .. user_id_hash

    -- 发送请求
    local http = require("socket.http")
    local ltn12 = require("ltn12")

    local response_body = {}
    local request, code

    pcall(function()
        request, code = http.request{
            url = url,
            sink = ltn12.sink.table(response_body),
            method = "GET",
        }
    end)

    if not request or code ~= HTTP_STATUS.OK then
        -- WKD 可能返回多种错误
        if code == HTTP_STATUS.NOT_FOUND then
            return nil, "Key not found in WKD"
        end
        return nil, "WKD request failed: " .. (code or "unknown")
    end

    local body = table.concat(response_body)

    -- 解析公钥
    local key_data = M.parse_armored_key(body)
    if key_data then
        return SearchResult.new({
            key_id = key_data.key_id,
            fingerprint = key_data.fingerprint,
            identities = key_data.identities,
            public_key = body,
            source = "WKD:" .. wkd_domain,
        })
    end

    return nil, "Failed to parse key"
end

-- 查找公钥（联合 HKP 和 WKD）
function M.lookup(email, keyserver, options)
    options = options or {}

    -- 优先使用 WKD
    if options.wkd ~= false then
        local result, err = M.lookup_wkd(email, options)
        if result then
            return result
        end
    end

    -- 回退到 HKP
    if options.hkp ~= false then
        return M.lookup_hkp(email, keyserver)
    end

    return nil, "Key not found"
end

-- 发布公钥（通过 HKP）
function M.publish_hkp(key_id, public_key, keyserver)
    keyserver = keyserver or DEFAULT_KEYSERVERS[1]

    -- 构建发布 URL
    local publish_url = keyserver .. "/pks/add"

    -- 使用 POST 方法
    local http = require("socket.http")
    local ltn12 = require("ltn12")
    local mime = require("mime")

    local response_body = {}
    local request, code

    pcall(function()
        request, code = http.request{
            url = publish_url,
            sink = ltn12.sink.table(response_body),
            method = "POST",
            headers = {
                ["Content-Type"] = "application/x-www-form-urlencoded",
            },
            source = ltn12.source.string("keytext=" .. mime.url.encode(public_key)),
        }
    end)

    local body = table.concat(response_body)

    if request and code == HTTP_STATUS.OK then
        -- 检查响应
        if body:match("Information added") or body:match("key added") then
            return true
        end
        return nil, "Failed to publish key: " .. body
    end

    return nil, "Keyserver publish failed: " .. (code or "unknown")
end

-- WKD 用户 ID 哈希（Z-Base-32 编码）
function M.wkd_user_id_hash(email)
    -- 转换为小写
    local normalized = email:lower()

    -- SHA-1 哈希
    local hash = xiyuan_crypto.sha1(normalized)

    -- Z-Base-32 编码
    return M.zbase32_encode(hash)
end

-- Z-Base-32 编码
function M.zbase32_encode(data)
    -- Z-Base-32 字符表
    local zbase32_chars = "ybndrfg8ejkmcpqxot1uwisza345h769"

    local result = {}
    local bits = 0
    local value = 0

    for i = 1, #data do
        local byte = string.byte(data, i)
        value = (value << 8) | byte
        bits = bits + 8

        while bits >= 5 do
            bits = bits - 5
            local index = (value >> bits) & 0x1F
            table.insert(result, zbase32_chars:sub(index + 1, index + 1))
        end
    end

    -- 处理剩余位
    if bits > 0 then
        local index = (value << (5 - bits)) & 0x1F
        table.insert(result, zbase32_chars:sub(index + 1, index + 1))
    end

    return table.concat(result)
end

-- Z-Base-32 解码
function M.zbase32_decode(encoded)
    -- Z-Base-32 字符表
    local zbase32_chars = "ybndrfg8ejkmcpqxot1uwisza345h769"
    local reverse = {}
    for i = 1, #zbase32_chars do
        reverse[zbase32_chars:sub(i, i)] = i - 1
    end

    local result = {}
    local bits = 0
    local value = 0

    for i = 1, #encoded do
        local char = encoded:sub(i, i):lower()
        if char == "=" then break end

        local digit = reverse[char]
        if not digit then
            return nil, "Invalid Z-Base-32 character: " .. char
        end

        value = (value << 5) | digit
        bits = bits + 5

        if bits >= 8 then
            bits = bits - 8
            table.insert(result, string.char((value >> bits) & 0xFF))
        end
    end

    return table.concat(result)
end

-- 解析 armor 格式的公钥
function M.parse_armored_key(armored)
    local xiyuan_e2ee_key = require("xiyuan_e2ee.key")

    local ok, key = pcall(xiyuan_e2ee_key.parse_public_key, armored)
    if not ok then
        return nil, key
    end

    -- 提取用户 ID
    local identities = {}
    for name, email, comment in armored:gmatch("Name[^:]*: ([^\n]+)\n") do
        if email then
            email = email:match("<([^>]+)>")
            if email then
                table.insert(identities, {
                    name = name,
                    email = email,
                    comment = comment,
                })
            end
        end
    end

    -- 如果没有解析到，尝试从 armor 提取
    if #identities == 0 then
        local uid_match = armored:match("Name:%s*([^\n]+)")
        if uid_match then
            local email = uid_match:match("<([^>]+)>")
            table.insert(identities, {
                name = uid_match:gsub("%s*<[^>]+>%s*", ""),
                email = email,
            })
        end
    end

    return {
        key_id = key.key_id,
        fingerprint = key.fingerprint,
        identities = identities,
    }
end

-- 验证公钥（检查签名）
function M.verify_key(public_key, trusting_keyring)
    -- 验证公钥上的用户 ID 签名
    -- TODO: 实现完整的密钥验证逻辑

    return true, "Key verification not implemented"
end

-- 获取密钥服务器列表
function M.get_keyserver_list()
    return DEFAULT_KEYSERVERS
end

-- 添加自定义密钥服务器
function M.add_keyserver(url)
    table.insert(DEFAULT_KEYSERVERS, url)
end

-- 检查密钥是否被撤销
function M.check_revocation(key)
    -- 检查密钥是否有撤销签名
    -- TODO: 实现撤销检查逻辑

    return false, "Not revoked"
end

-- 获取密钥创建信息
function M.get_key_info(key)
    local info = {
        algorithm = key.algorithm,
        created = key.created,
        expires = key.expires,
        fingerprint = key.fingerprint,
        key_id = key.key_id,
    }

    -- 检查过期
    if key.expires and key.expires > 0 then
        if os.time() > key.expires then
            info.expired = true
            info.expires_in = -math.floor((os.time() - key.expires) / 86400) .. " days ago"
        else
            info.expires_in = math.floor((key.expires - os.time()) / 86400) .. " days"
        end
    else
        info.expires_in = "Never"
    end

    -- 计算密钥年龄
    local age_seconds = os.time() - key.created
    local age_days = math.floor(age_seconds / 86400)
    if age_days > 365 then
        info.age = math.floor(age_days / 365) .. " years"
    else
        info.age = age_days .. " days"
    end

    return info
end

-- 导出
M.SearchResult = SearchResult
M.DEFAULT_KEYSERVERS = DEFAULT_KEYSERVERS
M.HTTP_STATUS = HTTP_STATUS

return M
