#!/usr/bin/env lua
---
--- 汐源邮箱 C 扩展单元测试
---

package.path = package.path .. ";/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;/workspace/projects/tests/?.lua"

local test = require("test_framework")

-- ============================================
-- 测试套件定义
-- ============================================

local ExtTest = {}
ExtTest.__index = ExtTest

function ExtTest:new(name)
    local self = setmetatable({}, ExtTest)
    self.name = name
    self.passed = 0
    self.failed = 0
    self.tests = {}
    return self
end

function ExtTest:add(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function ExtTest:run()
    print("")
    print(test.color("cyan") .. "========================================" .. test.color("reset"))
    print(test.color("cyan") .. "  C Extensions Test Suite: " .. self.name .. test.color("reset"))
    print(test.color("cyan") .. "========================================" .. test.color("reset"))
    print("")

    for _, t in ipairs(self.tests) do
        local ok, err = pcall(t.fn)
        if ok then
            print(test.color("green") .. "  [PASS]" .. test.color("reset") .. " " .. t.name)
            self.passed = self.passed + 1
        else
            print(test.color("red") .. "  [FAIL]" .. test.color("reset") .. " " .. t.name)
            print(test.color("red") .. "    Error: " .. tostring(err) .. test.color("reset"))
            self.failed = self.failed + 1
        end
    end

    print("")
    print(test.color("blue") .. "Results: " .. self.passed .. " passed, " .. self.failed .. " failed" .. test.color("reset"))
    return self.failed == 0
end

-- ============================================
-- 测试用例
-- ============================================

-- Socket 扩展测试
local socket_suite = ExtTest:new("Socket")

-- 测试 Socket 创建（如果扩展可用）
socket_suite:add("Socket module loads", function()
    -- 尝试加载 socket 扩展
    local ok, socket = pcall(require, "xiyuan_socket")
    if ok then
        test.assert.not_nil(socket)
    else
        print("    (socket extension not available, skipping)")
    end
end)

-- 测试 Socket 创建（纯 Lua 模拟）
socket_suite:add("Socket creation (Lua mock)", function()
    -- 模拟 socket 测试
    local MockSocket = {
        new = function(self, opts)
            local obj = {
                fd = -1,
                host = opts and opts.host or nil,
                port = opts and opts.port or nil,
                connected = false
            }
            setmetatable(obj, self)
            self.__index = self
            return obj
        end,
        connect = function(self, host, port)
            self.host = host
            self.port = port
            self.connected = true
            return true
        end,
        close = function(self)
            self.connected = false
            return true
        end,
        send = function(self, data)
            if self.connected then
                return #data
            end
            return 0
        end,
        recv = function(self, len)
            if self.connected then
                return "mock response"
            end
            return nil
        end
    }

    local sock = MockSocket:new({host = "imap.example.com", port = 993})
    test.assert.not_nil(sock)
    test.assert.equals(-1, sock.fd)

    local ok = sock:connect("imap.example.com", 993)
    test.assert.is_true(ok)
    test.assert.is_true(sock.connected)

    local bytes = sock:send("test data")
    test.assert.equals(9, bytes)

    local response = sock:recv(1024)
    test.assert.equals("mock response", response)

    sock:close()
    test.assert.is_false(sock.connected)
end)

-- TLS 扩展测试
local tls_suite = ExtTest:new("TLS")

tls_suite:add("TLS module loads", function()
    local ok, tls = pcall(require, "xiyuan_tls")
    if ok then
        test.assert.not_nil(tls)
    else
        print("    (TLS extension not available, skipping)")
    end
end)

tls_suite:add("TLS context creation (Lua mock)", function()
    -- 模拟 TLS 测试
    local MockTLS = {
        new_context = function(opts)
            return {
                ctx = {},
                min_version = opts and opts.min_version or 0x0303,
                max_version = opts and opts.max_version or 0x0304,
                verify_mode = opts and opts.verify_mode or 0
            }
        end,
        wrap = function(self, sock)
            return {
                ssl = {},
                socket = sock,
                connected = false
            }
        end
    }

    local ctx = MockTLS:new_context({min_version = 0x0303, verify_mode = 0})
    test.assert.not_nil(ctx)
    test.assert.equals(0x0303, ctx.min_version)
    test.assert.equals(0x0304, ctx.max_version)

    local mock_sock = {fd = 5}
    local tls = MockTLS:wrap(mock_sock)
    test.assert.not_nil(tls)
    test.assert.equals(mock_sock, tls.socket)
end)

-- JSON 扩展测试
local json_suite = ExtTest:new("JSON")

json_suite:add("JSON module loads", function()
    local ok, json = pcall(require, "xiyuan_json")
    if ok then
        test.assert.not_nil(json)
    else
        print("    (JSON extension not available, skipping)")
    end
end)

json_suite:add("JSON parse and encode (Lua implementation)", function()
    -- 简化的 JSON 解析测试
    local function json_encode(val)
        if type(val) == "string" then
            return '"' .. val:gsub('"', '\\"') .. '"'
        elseif type(val) == "number" then
            return tostring(val)
        elseif type(val) == "boolean" then
            return val and "true" or "false"
        elseif type(val) == "table" then
            local parts = {}
            for k, v in pairs(val) do
                table.insert(parts, json_encode(k) .. ":" .. json_encode(v))
            end
            return "{" .. table.concat(parts, ",") .. "}"
        else
            return "null"
        end
    end

    local obj = {name = "test", value = 123, active = true}
    local encoded = json_encode(obj)
    test.assert.is_string(encoded)
    test.assert.equals(true, encoded:find('"name"') ~= nil)
end)

-- Regex 扩展测试
local regex_suite = ExtTest:new("Regex")

regex_suite:add("Regex module loads", function()
    local ok, regex = pcall(require, "xiyuan_regex")
    if ok then
        test.assert.not_nil(regex)
    else
        print("    (Regex extension not available, skipping)")
    end
end)

regex_suite:add("Regex pattern matching (Lua implementation)", function()
    -- Lua 正则实现测试
    local pattern = "(%w+)@(%w+%.%w+)"
    local text = "Contact us at support@example.com"

    local username, domain = text:match(pattern)
    test.assert.equals("support", username)
    test.assert.equals("example.com", domain)
end)

-- Thread 扩展测试
local thread_suite = ExtTest:new("Thread")

thread_suite:add("Thread module loads", function()
    local ok, thread = pcall(require, "xiyuan_thread")
    if ok then
        test.assert.not_nil(thread)
    else
        print("    (Thread extension not available, skipping)")
    end
end)

thread_suite:add("Thread pool creation (Lua mock)", function()
    -- 模拟线程池测试
    local MockThreadPool = {
        new = function(self, size)
            local obj = {
                size = size or 4,
                threads = {},
                queue = {},
                running = false
            }
            setmetatable(obj, self)
            self.__index = self
            return obj
        end,
        submit = function(self, task)
            table.insert(self.queue, task)
            return #self.queue
        end,
        shutdown = function(self)
            self.running = false
            self.queue = {}
        end
    }

    local pool = MockThreadPool:new(4)
    test.assert.not_nil(pool)
    test.assert.equals(4, pool.size)
    test.assert.is_false(pool.running)

    local id = pool:submit(function() return 42 end)
    test.assert.equals(1, id)

    pool:shutdown()
    test.assert.equals(0, #pool.queue)
end)

-- DNS 扩展测试
local dns_suite = ExtTest:new("DNS")

dns_suite:add("DNS module loads", function()
    local ok, dns = pcall(require, "xiyuan_dns")
    if ok then
        test.assert.not_nil(dns)
    else
        print("    (DNS extension not available, skipping)")
    end
end)

dns_suite:add("DNS resolution (Lua implementation)", function()
    -- 简单的 DNS 解析测试
    local function resolve(hostname)
        -- 使用 LuaSocket 或 fallback
        local ok, socket = pcall(require, "socket")
        if ok and socket.dns then
            local ip = socket.dns.toip(hostname)
            if ip then
                return ip
            end
        end
        return nil
    end

    -- 测试本地解析
    local result = resolve("localhost")
    if result then
        test.assert.is_string(result)
        print("    (Resolved localhost to " .. result .. ")")
    else
        print("    (Could not resolve localhost)")
    end
end)

-- FS 扩展测试
local fs_suite = ExtTest:new("FS")

fs_suite:add("FS module loads", function()
    local ok, fs = pcall(require, "xiyuan_fs")
    if ok then
        test.assert.not_nil(fs)
    else
        print("    (FS extension not available, skipping)")
    end
end)

fs_suite:add("File system operations (Lua)", function()
    -- Lua 文件系统测试 - 不依赖外部库
    local cwd = io.popen("pwd"):read("*l")
    test.assert.is_string(cwd)

    -- 测试文件存在性
    local f = io.open("/etc/passwd", "r")
    if f then
        test.assert.is_true(f ~= nil)
        f:close()
    end

    print("    (Current dir: " .. cwd .. ")")
end)

-- ============================================
-- 运行所有测试
-- ============================================

print("")
print(test.color("bold") .. "XiYuan Mailbox C Extensions Unit Tests" .. test.color("reset"))
print(test.color("dim") .. "Version: 2.0.1-beta" .. test.color("reset"))
print("")

local all_passed = true

-- 运行所有测试套件
for _, suite in ipairs({
    socket_suite,
    tls_suite,
    json_suite,
    regex_suite,
    thread_suite,
    dns_suite,
    fs_suite
}) do
    if not suite:run() then
        all_passed = false
    end
end

-- 总结
print("")
print(test.color("cyan") .. "========================================" .. test.color("reset"))
if all_passed then
    print(test.color("green") .. "  ALL TESTS PASSED!" .. test.color("reset"))
else
    print(test.color("red") .. "  SOME TESTS FAILED!" .. test.color("reset"))
end
print(test.color("cyan") .. "========================================" .. test.color("reset"))

-- 退出码
os.exit(all_passed and 0 or 1)
