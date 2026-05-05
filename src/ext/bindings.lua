--[[
ext.bindings - XiYuan Mailbox C 扩展绑定

汐源邮箱 - 潮汐之源，连接无限

提供 C 扩展的 Lua 封装。
]]

local ext = {}

------------------------------------------------------------------------------
-- JSON
------------------------------------------------------------------------------

local _json_loaded = false
local _json = nil

--- 加载 JSON 扩展
local function _load_json()
    if _json_loaded then
        return _json
    end

    local ok, json = pcall(require, "ext.bindings.json")
    if ok then
        _json = json
        _json_loaded = true
    end

    return _json
end

--- 解析 JSON
function ext.json_parse(str)
    local json = _load_json()
    if not json then
        -- 回退到纯 Lua 实现
        return _json_parse_fallback(str)
    end
    return json.parse(str)
end

--- 序列化 JSON
function ext.json_stringify(value, pretty)
    local json = _load_json()
    if not json then
        return _json_stringify_fallback(value, pretty)
    end
    if pretty then
        return json.stringify(value, { pretty = true })
    end
    return json.stringify(value)
end

--- 验证 JSON
function ext.json_validate(str)
    local json = _load_json()
    if not json then
        -- 尝试解析
        local ok, _ = _json_parse_fallback(str)
        return ok
    end
    return json.validate(str)
end

------------------------------------------------------------------------------
-- Socket
------------------------------------------------------------------------------

local _socket_loaded = false
local _socket = nil

--- 加载 Socket 扩展
local function _load_socket()
    if _socket_loaded then
        return _socket
    end

    local ok, socket = pcall(require, "ext.bindings.socket")
    if ok then
        _socket = socket
        _socket_loaded = true
    end

    return _socket
end

--- 创建 Socket
function ext.socket_create(domain, sock_type)
    local socket = _load_socket()
    if not socket then
        error("socket extension not available")
    end
    return socket.create(domain, sock_type)
end

--- 连接 (返回 socket 对象和成功状态)
function ext.socket_connect(host, port, timeout)
    local socket = _load_socket()
    if not socket then
        error("socket extension not available")
    end
    local s = socket.create("tcp")
    if timeout then
        s:setopt("timeout", timeout * 1000)
    end
    local ok, err = pcall(s.connect, s, host, port)
    if not ok then
        return nil, err
    end
    return s, nil
end

--- 获取 socket 文件描述符 (用于 TLS 包装)
function ext.socket_fileno(s)
    return s:fileno()
end

------------------------------------------------------------------------------
-- Hash
------------------------------------------------------------------------------

local _hash_loaded = false
local _hash = nil

--- 加载 Hash 扩展
local function _load_hash()
    if _hash_loaded then
        return _hash
    end

    local ok, hash = pcall(require, "ext.bindings.hash")
    if ok then
        _hash = hash
        _hash_loaded = true
    end

    return _hash
end

--- 计算哈希
function ext.hash(algorithm, data)
    local hash = _load_hash()
    if not hash then
        return _hash_fallback(algorithm, data)
    end
    return hash.digest(algorithm, data)
end

--- 计算 HMAC
function ext.hmac(algorithm, data, key)
    local hash = _load_hash()
    if not hash then
        error("hmac extension not available")
    end
    return hash.hmac(algorithm, data, key)
end

--- MD5
function ext.md5(data)
    return ext.hash("md5", data)
end

--- SHA256
function ext.sha256(data)
    return ext.hash("sha256", data)
end

--- SHA512
function ext.sha512(data)
    return ext.hash("sha512", data)
end

------------------------------------------------------------------------------
-- TLS
------------------------------------------------------------------------------

local _tls_loaded = false
local _tls = nil

--- 加载 TLS 扩展
local function _load_tls()
    if _tls_loaded then
        return _tls
    end

    local ok, tls = pcall(require, "ext.bindings.tls")
    if ok then
        _tls = tls
        _tls_loaded = true
    end

    return _tls
end

--- 创建 TLS 上下文
function ext.tls_new_context(server)
    local tls = _load_tls()
    if not tls then
        error("tls extension not available")
    end
    return tls.new_context(server)
end

--- 为 socket 包装 TLS
-- @param sock socket 对象 (来自 ext.socket_create)
-- @param hostname 服务器主机名 (用于 SNI)
-- @return tls 对象
-- @return error 错误信息
function ext.tls_wrap_socket(sock, hostname)
    local tls = _load_tls()
    if not tls then
        return nil, "TLS extension not available"
    end
    local fd = sock:fileno()
    local ctx = tls.new_context(false)
    local ok, err = pcall(ctx.connect, ctx, fd, hostname)
    if not ok then
        return nil, err
    end
    ok, err = pcall(ctx.handshake, ctx)
    if not ok then
        return nil, err
    end
    return ctx, nil
end

------------------------------------------------------------------------------
-- 回退实现 (纯 Lua)
------------------------------------------------------------------------------

-- JSON 回退
function _json_parse_fallback(str)
    local ok, json = pcall(require, "cjson")
    if not ok then return nil, "cjson not available" end
    return json.decode(str)
end

function _json_stringify_fallback(value, pretty)
    local ok, json = pcall(require, "cjson")
    if not ok then return value end
    if pretty then
        json.encode_sparse_array(true)
    end
    return json.encode(value)
end

-- Hash 回退
local _hash_impl = {
    md5 = function(data)
        local ok, md5 = pcall(require, "md5")
        if not ok then return nil end
        return md5.sumhexa(data)
    end,
}

function _hash_fallback(algorithm, data)
    local impl = _hash_impl[algorithm]
    if impl then
        return impl(data)
    end
    error("unsupported hash algorithm: " .. algorithm)
end

------------------------------------------------------------------------------
-- 检查扩展可用性
------------------------------------------------------------------------------

--- 检查扩展是否可用
function ext.is_available(ext_name)
    if ext_name == "json" then
        return _load_json() ~= nil
    elseif ext_name == "socket" then
        return _load_socket() ~= nil
    elseif ext_name == "hash" then
        return _load_hash() ~= nil
    elseif ext_name == "tls" then
        return _load_tls() ~= nil
    end
    return false
end

--- 获取所有可用扩展
function ext.list_available()
    return {
        json = ext.is_available("json"),
        socket = ext.is_available("socket"),
        hash = ext.is_available("hash"),
        tls = ext.is_available("tls"),
    }
end

------------------------------------------------------------------------------
-- 性能检测
------------------------------------------------------------------------------

--- Benchmark 扩展速度
function ext.benchmark(ext_name, iterations)
    iterations = iterations or 1000

    if ext_name == "json" then
        local data = { hello = "world", count = 123 }
        local json_str = ext.json_stringify(data)

        local start = os.clock()
        for i = 1, iterations do
            ext.json_parse(json_str)
        end
        local duration = os.clock() - start

        return {
            iterations = iterations,
            duration = duration,
            ops_per_sec = iterations / duration,
        }
    end

    return nil
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return ext
