---
--- 汐源邮箱 C 扩展集成测试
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
        print("XiYuan Mailbox C Extension Integration Tests")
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
-- TLS + Socket 集成测试
-- ============================================

runner:add_test("TLS context and connection lifecycle", function()
    local TLS = require("ext.src.tls")

    -- 创建上下文
    local ctx = TLS.new_context({
        min_version = TLS.TLS.TLS_1_2,
        max_version = TLS.TLS.TLS_1_3,
    })
    assert(ctx ~= nil, "Context should be created")

    -- 设置验证
    ctx:set_verify(TLS.VERIFY.NONE)

    -- 创建连接
    local conn = TLS.new_connection(ctx)
    assert(conn ~= nil, "Connection should be created")

    -- 关闭
    conn:close()
    ctx:free()
end)

runner:add_test("TLS random bytes generation", function()
    local TLS = require("ext.src.tls")

    local bytes1 = TLS.random_bytes(32)
    assert(bytes1 ~= nil, "Should generate random bytes")
    assert(#bytes1 == 32, "Should have correct length")

    local bytes2 = TLS.random_bytes(32)
    -- 可能相同（小概率），但不应该为 nil
    assert(bytes2 ~= nil, "Second generation should work")
end)

-- ============================================
-- Socket 集成测试
-- ============================================

runner:add_test("Socket lifecycle", function()
    local Socket = require("ext.src.socket")

    -- 创建
    local sock = Socket.tcp()
    assert(sock ~= nil, "Socket should be created")

    -- 设置选项
    sock:set_timeout(1000)
    sock:set_blocking(true)

    -- 关闭
    sock:close()
end)

runner:add_test("Socket UDP lifecycle", function()
    local Socket = require("ext.src.socket")

    local sock = Socket.udp()
    assert(sock ~= nil, "UDP socket should be created")

    sock:close()
end)

runner:add_test("Socket hostname resolution", function()
    local Socket = require("ext.src.socket")

    local results = Socket.resolve("localhost", "80")
    assert(results ~= nil, "Resolution should return results")
    assert(#results > 0, "Should have at least one result")

    local info = results[1]
    assert(info.host ~= nil, "Should have host")
    assert(info.port ~= nil, "Should have port")
end)

-- ============================================
-- JSON 集成测试
-- ============================================

runner:add_test("JSON complex document", function()
    local JSON = require("ext.src.json")

    local complex = {
        name = "Test User",
        age = 30,
        active = true,
        address = {
            street = "123 Main St",
            city = "Beijing",
            country = "China",
        },
        scores = {95, 87, 92, 88},
        metadata = {
            created = "2024-01-01",
            modified = nil,
            tags = {"important", "verified"},
        },
    }

    local encoded = JSON.encode(complex)
    assert(encoded ~= nil, "Should encode complex document")

    local decoded = JSON.parse(encoded)
    assert(decoded.name == complex.name, "Name should match")
    assert(decoded.address.city == complex.address.city, "City should match")
    assert(#decoded.scores == #complex.scores, "Scores length should match")
    assert(decoded.metadata.tags[1] == complex.metadata.tags[1], "Tag should match")
end)

runner:add_test("JSON email format", function()
    local JSON = require("ext.src.json")

    local email_data = {
        message_id = "<abc123@example.com>",
        from = {
            name = "Alice",
            email = "alice@example.com",
        },
        to = {
            {name = "Bob", email = "bob@example.com"},
            {name = "Charlie", email = "charlie@example.com"},
        },
        subject = "Test Subject",
        date = "2024-06-15T10:30:00Z",
        body = "Hello, this is a test email.\nWith multiple lines.",
        headers = {
            ["X-Custom-Header"] = "custom-value",
            ["Received"] = "from mx.example.com",
        },
    }

    local encoded = JSON.encode(email_data)
    local decoded = JSON.parse(encoded)

    assert(decoded.message_id == email_data.message_id, "Message ID should match")
    assert(decoded.from.email == email_data.from.email, "From email should match")
    assert(#decoded.to == 2, "Should have 2 recipients")
    assert(decoded.headers["X-Custom-Header"] == "custom-value", "Header should match")
end)

runner:add_test("JSON IMAP folder structure", function()
    local JSON = require("ext.src.json")

    local folders = {
        {
            name = "INBOX",
            path = "INBOX",
            special_use = "inbox",
            unread = 10,
            total = 100,
        },
        {
            name = "Sent",
            path = "Sent",
            special_use = "sent",
            unread = 0,
            total = 50,
        },
        {
            name = "Work",
            path = "Work",
            children = {
                {
                    name = "Project A",
                    path = "Work/Project A",
                    unread = 5,
                    total = 25,
                },
            },
        },
    }

    local encoded = JSON.encode(folders)
    local decoded = JSON.parse(encoded)

    assert(decoded[1].name == "INBOX", "First folder should be INBOX")
    assert(decoded[1].unread == 10, "INBOX unread should be 10")
    assert(decoded[3].children[1].name == "Project A", "Child folder should exist")
end)

runner:add_test("JSON mail message structure", function()
    local JSON = require("ext.src.json")

    local message = {
        uid = 12345,
        message_id = "<msg123@server.com>",
        subject = "Re: Meeting Tomorrow",
        from = "alice@example.com",
        to = "bob@example.com",
        date = 1718424000,
        flags = {"\\Seen", "\\Answered"},
        size = 2048,
        has_attachments = true,
        attachments = {
            {name = "document.pdf", size = 1024, type = "application/pdf"},
            {name = "image.png", size = 512, type = "image/png"},
        },
        snippet = "Hi Bob, about the meeting tomorrow...",
    }

    local encoded = JSON.encode(message)
    local decoded = JSON.parse(encoded)

    assert(decoded.uid == 12345, "UID should match")
    assert(decoded.has_attachments == true, "Has attachments should match")
    assert(#decoded.attachments == 2, "Should have 2 attachments")
    assert(decoded.attachments[1].name == "document.pdf", "First attachment name should match")
end)

runner:add_test("JSON config format", function()
    local JSON = require("ext.src.json")

    local config = {
        accounts = {
            {
                id = 1,
                email = "test@example.com",
                provider = "gmail",
                imap = {
                    host = "imap.gmail.com",
                    port = 993,
                    ssl = true,
                },
                smtp = {
                    host = "smtp.gmail.com",
                    port = 587,
                    ssl = true,
                },
            },
        },
        settings = {
            theme = "dark",
            language = "zh-CN",
            notifications = true,
            sync_interval = 300,
        },
    }

    local encoded = JSON.encode(config)
    local decoded = JSON.parse(encoded)

    assert(decoded.accounts[1].email == "test@example.com", "Email should match")
    assert(decoded.accounts[1].imap.port == 993, "IMAP port should match")
    assert(decoded.settings.sync_interval == 300, "Sync interval should match")
end)

runner:add_test("JSON pretty print format", function()
    local JSON = require("ext.src.json")

    local data = {
        name = "Test",
        value = 42,
    }

    local pretty = JSON.pretty(data)

    assert(pretty:match("\n"), "Pretty should have newlines")
    assert(pretty:match("  "), "Pretty should have indentation")
end)

-- ============================================
-- 多模块集成测试
-- ============================================

runner:add_test("TLS and Socket can coexist", function()
    local TLS = require("ext.src.tls")
    local Socket = require("ext.src.socket")

    local ctx = TLS.new_context()
    local sock = Socket.tcp()

    assert(ctx ~= nil, "TLS context should exist")
    assert(sock ~= nil, "Socket should exist")

    sock:close()
    ctx:free()
end)

runner:add_test("JSON and TLS can coexist", function()
    local JSON = require("ext.src.json")
    local TLS = require("ext.src.tls")

    local data = {test = true}
    local encoded = JSON.encode(data)
    local decoded = JSON.parse(encoded)

    local ctx = TLS.new_context()
    local conn = TLS.new_connection(ctx)

    assert(decoded.test == true, "JSON should work")
    assert(conn ~= nil, "TLS should work")

    conn:close()
    ctx:free()
end)

runner:add_test("JSON and Socket can coexist", function()
    local JSON = require("ext.src.json")
    local Socket = require("ext.src.socket")

    local data = {port = 8080}
    local encoded = JSON.encode(data)
    local decoded = JSON.parse(encoded)

    local sock = Socket.tcp()
    sock:set_timeout(1000)

    assert(decoded.port == 8080, "JSON should work")
    assert(sock ~= nil, "Socket should work")

    sock:close()
end)

runner:add_test("All three modules can coexist", function()
    local TLS = require("ext.src.tls")
    local Socket = require("ext.src.socket")
    local JSON = require("ext.src.json")

    local ctx = TLS.new_context()
    local sock = Socket.tcp()
    local data = {modules = {"TLS", "Socket", "JSON"}}

    local encoded = JSON.encode(data)
    local decoded = JSON.parse(encoded)

    assert(decoded.modules[1] == "TLS", "JSON should work")
    assert(ctx ~= nil, "TLS should work")
    assert(sock ~= nil, "Socket should work")

    sock:close()
    ctx:free()
end)

-- ============================================
-- 错误处理测试
-- ============================================

runner:add_test("JSON invalid input returns error", function()
    local JSON = require("ext.src.json")

    local result, err, code = JSON.parse("not json")
    assert(result == nil, "Should return nil for invalid JSON")
    assert(err ~= nil, "Should return error message")
    assert(code ~= nil, "Should return error code")
end)

runner:add_test("JSON incomplete object returns error", function()
    local JSON = require("ext.src.json")

    local result, err = JSON.parse('{"incomplete":')
    assert(result == nil, "Should return nil for incomplete JSON")
end)

runner:add_test("JSON is_valid helper", function()
    local JSON = require("ext.src.json")

    local valid, err = JSON.is_valid('{"valid": true}')
    assert(valid == true, "Valid JSON should return true")

    local invalid, err2 = JSON.is_valid("invalid")
    assert(invalid == false, "Invalid JSON should return false")
end)

-- ============================================
-- 性能基准测试（简单）
-- ============================================

runner:add_test("JSON encode/decode performance", function()
    local JSON = require("ext.src.json")

    local data = {
        name = "Performance Test",
        items = {},
    }

    for i = 1, 100 do
        table.insert(data.items, {
            id = i,
            name = "Item " .. i,
            value = math.random(1, 1000),
        })
    end

    -- 编码
    local encoded = JSON.encode(data)
    assert(encoded ~= nil, "Should encode")

    -- 解码
    local decoded = JSON.parse(encoded)
    assert(decoded ~= nil, "Should decode")
    assert(#decoded.items == 100, "Should have 100 items")

    -- 验证数据完整性
    assert(decoded.items[50].id == 50, "Item 50 should exist")
end)

-- 运行测试
local success = runner:run()

-- 返回结果
if success then
    print("All C extension integration tests passed!")
    os.exit(0)
else
    print("Some C extension integration tests failed.")
    os.exit(1)
end
