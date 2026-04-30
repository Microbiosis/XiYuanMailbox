---
--- 汐源邮箱 C 扩展模块单元测试
---

-- 设置模块路径
package.path = "/workspace/projects/ext/src/?.lua;/workspace/projects/src/?.lua;" .. package.path

-- 测试运行器
local function create_test_runner()
    local runner = {
        tests = {},
        passed = 0,
        failed = 0,
        results = {},
    }

    function runner:add_test(name, fn)
        table.insert(self.tests, { name = name, fn = fn })
    end

    function runner:run()
        print("XiYuan Mailbox C Extension Tests")
        print("=" .. string.rep("=", 50))

        for _, test in ipairs(self.tests) do
            local success, err = pcall(test.fn)
            if success then
                print("  [PASS] " .. test.name)
                self.passed = self.passed + 1
            else
                print("  [FAIL] " .. test.name .. ": " .. tostring(err))
                self.failed = self.failed + 1
                table.insert(self.results, { name = test.name, error = tostring(err) })
            end
        end

        print("=" .. string.rep("=", 50))
        print(string.format("Results: %d passed, %d failed\n", self.passed, self.failed))

        if self.failed > 0 then
            print("Failed tests:")
            for _, result in ipairs(self.results) do
                print("  - " .. result.name)
            end
        end

        return self.failed == 0
    end

    return runner
end

local runner = create_test_runner()

-- ============================================
-- TLS 模块测试
-- ============================================

runner:add_test("TLS module loads", function()
    local ok, TLS = pcall(require, "ext.src.tls")
    if not ok then
        -- 尝试直接加载
        TLS = require("tls")
    end
    assert(TLS ~= nil, "TLS module should load")
    assert(TLS._VERSION ~= nil, "TLS should have version")
end)

runner:add_test("TLS constants defined", function()
    local TLS = require("ext.src.tls")

    assert(TLS.TLS ~= nil, "TLS versions should be defined")
    assert(TLS.TLS.TLS_1_2 ~= nil, "TLS 1.2 should be defined")
    assert(TLS.TLS.TLS_1_3 ~= nil, "TLS 1.3 should be defined")
    assert(TLS.VERIFY ~= nil, "VERIFY constants should be defined")
end)

runner:add_test("TLS context creation", function()
    local TLS = require("ext.src.tls")

    local ctx = TLS.new_context()
    assert(ctx ~= nil, "TLS context should be created")
    assert(ctx.free ~= nil, "free method should exist")
end)

runner:add_test("TLS context options", function()
    local TLS = require("ext.src.tls")

    local ctx = TLS.new_context({
        min_version = TLS.TLS.TLS_1_2,
        max_version = TLS.TLS.TLS_1_3,
    })

    assert(ctx ~= nil, "Context with options should be created")
    assert(ctx.set_verify ~= nil, "set_verify method should exist")
    assert(ctx.set_ca ~= nil, "set_ca method should exist")
    assert(ctx.set_cert ~= nil, "set_cert method should exist")
end)

runner:add_test("TLS connection creation", function()
    local TLS = require("ext.src.tls")

    local ctx = TLS.new_context()
    local conn = TLS.new_connection(ctx)

    assert(conn ~= nil, "TLS connection should be created")
    assert(conn.connect ~= nil, "connect method should exist")
    assert(conn.read ~= nil, "read method should exist")
    assert(conn.write ~= nil, "write method should exist")
    assert(conn.close ~= nil, "close method should exist")
end)

runner:add_test("TLS connection methods", function()
    local TLS = require("ext.src.tls")

    local ctx = TLS.new_context()
    local conn = TLS.new_connection(ctx)

    assert(conn.set_fd ~= nil, "set_fd method should exist")
    assert(conn.get_peer_cert ~= nil, "get_peer_cert method should exist")
    assert(conn.verify_cert ~= nil, "verify_cert method should exist")
    assert(conn.get_cipher ~= nil, "get_cipher method should exist")
    assert(conn.get_protocol_version ~= nil, "get_protocol_version should exist")
    assert(conn.is_established ~= nil, "is_established method should exist")
end)

runner:add_test("TLS utility functions", function()
    local TLS = require("ext.src.tls")

    assert(TLS.get_error_string ~= nil, "get_error_string should exist")
    assert(TLS.random_bytes ~= nil, "random_bytes should exist")
    assert(TLS.compute_fingerprint ~= nil, "compute_fingerprint should exist")
    assert(TLS.is_available ~= nil, "is_available should exist")
    assert(TLS.get_info ~= nil, "get_info should exist")
end)

runner:add_test("TLS get_info", function()
    local TLS = require("ext.src.tls")

    local info = TLS.get_info()
    assert(info ~= nil, "get_info should return info")
    assert(info.available ~= nil, "available field should exist")
    assert(info.backend ~= nil, "backend field should exist")
end)

-- ============================================
-- Socket 模块测试
-- ============================================

runner:add_test("Socket module loads", function()
    local ok, Socket = pcall(require, "ext.src.socket")
    if not ok then
        Socket = require("socket")
    end
    assert(Socket ~= nil, "Socket module should load")
    assert(Socket._VERSION ~= nil, "Socket should have version")
end)

runner:add_test("Socket constants defined", function()
    local Socket = require("ext.src.socket")

    assert(Socket.TYPE ~= nil, "TYPE constants should be defined")
    assert(Socket.TYPE.STREAM ~= nil, "STREAM type should be defined")
    assert(Socket.TYPE.DGRAM ~= nil, "DGRAM type should be defined")
    assert(Socket.PROTOCOL ~= nil, "PROTOCOL constants should be defined")
    assert(Socket.ERROR ~= nil, "ERROR constants should be defined")
end)

runner:add_test("Socket creation", function()
    local Socket = require("ext.src.socket")

    local sock = Socket.new()
    assert(sock ~= nil, "Socket should be created")
    assert(sock.close ~= nil, "close method should exist")
end)

runner:add_test("Socket tcp/udp factories", function()
    local Socket = require("ext.src.socket")

    local tcp = Socket.tcp()
    assert(tcp ~= nil, "TCP socket should be created")

    local udp = Socket.udp()
    assert(udp ~= nil, "UDP socket should be created")
end)

runner:add_test("Socket options", function()
    local Socket = require("ext.src.socket")

    local sock = Socket.new()

    assert(sock.set_option ~= nil, "set_option method should exist")
    assert(sock.set_blocking ~= nil, "set_blocking method should exist")
    assert(sock.set_timeout ~= nil, "set_timeout method should exist")

    -- 测试设置选项
    sock:set_timeout(1000)
end)

runner:add_test("Socket connection methods", function()
    local Socket = require("ext.src.socket")

    local sock = Socket.new()

    assert(sock.bind ~= nil, "bind method should exist")
    assert(sock.listen ~= nil, "listen method should exist")
    assert(sock.accept ~= nil, "accept method should exist")
    assert(sock.connect ~= nil, "connect method should exist")
    assert(sock.send ~= nil, "send method should exist")
    assert(sock.recv ~= nil, "recv method should exist")
end)

runner:add_test("Socket address methods", function()
    local Socket = require("ext.src.socket")

    local sock = Socket.new()

    assert(sock.getsockname ~= nil, "getsockname method should exist")
    assert(sock.getpeername ~= nil, "getpeername method should exist")
end)

runner:add_test("Socket utility functions", function()
    local Socket = require("ext.src.socket")

    assert(Socket.resolve ~= nil, "resolve should exist")
    assert(Socket.hostname ~= nil, "hostname should exist")
    assert(Socket.inet_aton ~= nil, "inet_aton should exist")
    assert(Socket.inet_ntoa ~= nil, "inet_ntoa should exist")
    assert(Socket.is_available ~= nil, "is_available should exist")
end)

runner:add_test("Socket IP conversion", function()
    local Socket = require("ext.src.socket")

    -- 测试 inet_aton
    local num = Socket.inet_aton("192.168.1.1")
    assert(num ~= nil, "inet_aton should return number")

    -- 测试 inet_ntoa
    local ip = Socket.inet_ntoa(num)
    assert(ip ~= nil, "inet_ntoa should return string")
end)

-- ============================================
-- JSON 模块测试
-- ============================================

runner:add_test("JSON module loads", function()
    local ok, JSON = pcall(require, "ext.src.json")
    if not ok then
        JSON = require("json")
    end
    assert(JSON ~= nil, "JSON module should load")
    assert(JSON._VERSION ~= nil, "JSON should have version")
end)

runner:add_test("JSON parse null", function()
    local JSON = require("ext.src.json")

    local result = JSON.parse("null")
    assert(result == nil, "null should parse to nil")
end)

runner:add_test("JSON parse boolean", function()
    local JSON = require("ext.src.json")

    local t = JSON.parse("true")
    assert(t == true, "true should parse to true")

    local f = JSON.parse("false")
    assert(f == false, "false should parse to false")
end)

runner:add_test("JSON parse number", function()
    local JSON = require("ext.src.json")

    local n = JSON.parse("42")
    assert(n == 42, "42 should parse to 42")

    local f = JSON.parse("3.14")
    assert(f > 3.13 and f < 3.15, "3.14 should parse correctly")
end)

runner:add_test("JSON parse string", function()
    local JSON = require("ext.src.json")

    local s = JSON.parse('"hello"')
    assert(s == "hello", "hello should parse correctly")
end)

runner:add_test("JSON parse array", function()
    local JSON = require("ext.src.json")

    local arr = JSON.parse("[1, 2, 3]")
    assert(arr ~= nil, "Array should parse")
    assert(#arr == 3, "Array should have 3 elements")
    assert(arr[1] == 1, "First element should be 1")
end)

runner:add_test("JSON parse object", function()
    local JSON = require("ext.src.json")

    local obj = JSON.parse('{"name": "test", "value": 42}')
    assert(obj ~= nil, "Object should parse")
    assert(obj.name == "test", "name should be test")
    assert(obj.value == 42, "value should be 42")
end)

runner:add_test("JSON parse nested", function()
    local JSON = require("ext.src.json")

    local json_str = '{"user": {"name": "Alice", "age": 30}, "scores": [95, 87, 92]}'
    local obj = JSON.parse(json_str)

    assert(obj.user.name == "Alice", "Nested name should be Alice")
    assert(obj.user.age == 30, "Nested age should be 30")
    assert(obj.scores[1] == 95, "First score should be 95")
end)

runner:add_test("JSON parse escape sequences", function()
    local JSON = require("ext.src.json")

    local s = JSON.parse('"line\\nbreak"')
    assert(s == "line\nbreak", "Newline escape should work")
end)

runner:add_test("JSON encode null/boolean", function()
    local JSON = require("ext.src.json")

    assert(JSON.encode(nil) == "null", "nil should encode to null")
    assert(JSON.encode(true) == "true", "true should encode to true")
    assert(JSON.encode(false) == "false", "false should encode to false")
end)

runner:add_test("JSON encode number", function()
    local JSON = require("ext.src.json")

    local s = JSON.encode(42)
    assert(s == "42", "42 should encode to 42")

    local f = JSON.encode(3.14)
    assert(f:match("3.14"), "3.14 should encode correctly")
end)

runner:add_test("JSON encode string", function()
    local JSON = require("ext.src.json")

    local s = JSON.encode("hello")
    assert(s == '"hello"', "hello should encode to \"hello\"")
end)

runner:add_test("JSON encode array", function()
    local JSON = require("ext.src.json")

    local s = JSON.encode({1, 2, 3})
    assert(s ~= nil, "Array should encode")
    assert(s:match("1"), "Array should contain 1")
    assert(s:match("2"), "Array should contain 2")
end)

runner:add_test("JSON encode object", function()
    local JSON = require("ext.src.json")

    local s = JSON.encode({name = "test", value = 42})
    assert(s ~= nil, "Object should encode")
    assert(s:match("name"), "Object should contain name")
    assert(s:match("test"), "Object should contain test value")
end)

runner:add_test("JSON encode escape sequences", function()
    local JSON = require("ext.src.json")

    local s = JSON.encode("line\nbreak")
    -- Lua representation has single \n, JSON should have \\n
    assert(s:match("n"), "Newline should be encoded")
end)

runner:add_test("JSON round-trip", function()
    local JSON = require("ext.src.json")

    local original = {
        name = "Alice",
        age = 30,
        scores = {95, 87, 92},
        active = true,
    }

    local encoded = JSON.encode(original)
    local decoded = JSON.parse(encoded)

    assert(decoded.name == original.name, "Name should match")
    assert(decoded.age == original.age, "Age should match")
    assert(decoded.active == original.active, "Active should match")
    assert(#decoded.scores == #original.scores, "Scores length should match")
end)

runner:add_test("JSON pretty print", function()
    local JSON = require("ext.src.json")

    local obj = {name = "test", value = 42}
    local pretty = JSON.pretty(obj)

    assert(pretty:match("\n"), "Pretty print should contain newlines")
    assert(pretty:match("  "), "Pretty print should contain indentation")
end)

runner:add_test("JSON is_valid", function()
    local JSON = require("ext.src.json")

    local valid, err = JSON.is_valid('{"valid": true}')
    assert(valid, "Valid JSON should return true")

    local invalid, err2 = JSON.is_valid("not json")
    assert(not invalid, "Invalid JSON should return false")
end)

runner:add_test("JSON error constants", function()
    local JSON = require("ext.src.json")

    assert(JSON.ERROR ~= nil, "ERROR constants should exist")
    assert(JSON.ERROR.INVALID_INPUT ~= nil, "INVALID_INPUT should exist")
    assert(JSON.ERROR.UNEXPECTED_TOKEN ~= nil, "UNEXPECTED_TOKEN should exist")
end)

runner:add_test("JSON get_error_message", function()
    local JSON = require("ext.src.json")

    local msg = JSON.get_error_message(JSON.ERROR.INVALID_INPUT)
    assert(msg ~= nil, "Error message should be returned")
end)

-- ============================================
-- 扩展信息测试
-- ============================================

runner:add_test("Extension availability check", function()
    local TLS = require("ext.src.tls")
    local Socket = require("ext.src.socket")
    local JSON = require("ext.src.json")

    assert(TLS.is_available ~= nil, "TLS.is_available should exist")
    assert(Socket.is_available ~= nil, "Socket.is_available should exist")
    assert(JSON.is_available ~= nil, "JSON.is_available should exist")
end)

runner:add_test("Extension info retrieval", function()
    local TLS = require("ext.src.tls")
    local Socket = require("ext.src.socket")
    local JSON = require("ext.src.json")

    local tls_info = TLS.get_info()
    local sock_info = Socket.get_info()
    local json_info = JSON.get_info()

    assert(tls_info.backend ~= nil, "TLS backend should be reported")
    assert(sock_info.backend ~= nil, "Socket backend should be reported")
    assert(json_info.backend ~= nil, "JSON backend should be reported")
end)

-- 运行测试
local success = runner:run()

-- 返回结果
if success then
    print("All C extension tests passed!")
    os.exit(0)
else
    print("Some C extension tests failed.")
    os.exit(1)
end
