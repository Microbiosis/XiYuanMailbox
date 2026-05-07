--[[
ext.bindings — XiYuan Mailbox Rust 后端绑定

Rust 侧将模块注入 package.preloaded["ext.bindings.*"]，
此文件提供 ext.* 便捷别名。require("ext.bindings") 即得此表。
]]

local ext = {}

local json   = require("ext.bindings.json")
local socket = require("ext.bindings.socket")
local hash   = require("ext.bindings.hash")
local tls    = require("ext.bindings.tls")

-- JSON
ext.json_parse     = json.parse
ext.json_stringify = json.stringify
ext.json_validate  = json.validate

-- Socket
ext.socket_create   = socket.create
ext.socket_fileno   = function(s) return s:fileno() end
function ext.socket_connect(host, port, timeout)
    local s = socket.create("tcp")
    if timeout then s:setopt("timeout", timeout * 1000) end
    local ok, err = pcall(s.connect, s, host, port)
    return ok and s or nil, err
end

-- Hash
ext.hash   = hash.digest
ext.hmac   = hash.hmac
ext.md5    = function(data) return hash.digest("md5", data) end
ext.sha256 = function(data) return hash.digest("sha256", data) end
ext.sha512 = function(data) return hash.digest("sha512", data) end

-- TLS
ext.tls_new_context = tls.new_context
function ext.tls_wrap_socket(sock, hostname)
    local fd = sock:fileno()
    local ctx = tls.new_context(false)
    local ok, err = pcall(ctx.connect, ctx, fd, hostname)
    if not ok then return nil, err end
    ok, err = pcall(ctx.handshake, ctx)
    return ok and ctx or nil, err
end

function ext.is_available(name)
    return name == "json" or name == "socket" or name == "hash" or name == "tls"
end

function ext.list_available()
    return { json = true, socket = true, hash = true, tls = true }
end

return ext
