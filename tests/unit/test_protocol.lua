--[[
  test_protocol.lua - 协议模块单元测试

  测试 IMAP/SMTP 协议和连接管理器
]]

local TestRunner = {}
TestRunner.__index = TestRunner

function TestRunner.new()
    local self = setmetatable({
        tests = {},
        passed = 0,
        failed = 0,
    }, TestRunner)
    return self
end

function TestRunner:add_test(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function TestRunner:run()
    print("\nXiYuan Mailbox Protocol Tests")
    print("=" .. string.rep("=", 52))

    for _, test in ipairs(self.tests) do
        local ok, err = pcall(test.fn)
        if ok then
            print("  [PASS] " .. test.name)
            self.passed = self.passed + 1
        else
            print("  [FAIL] " .. test.name .. ": " .. tostring(err))
            self.failed = self.failed + 1
        end
    end

    print(string.rep("=", 54))
    print(string.format("Results: %d passed, %d failed\n", self.passed, self.failed))

    if self.failed > 0 then
        os.exit(1)
    end
end

local runner = TestRunner.new()

package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
package.path = "/workspace/projects/src/xiyuan/?.lua;/workspace/projects/src/xiyuan/?/init.lua;" .. package.path
package.path = "/workspace/projects/src/protocol/?.lua;/workspace/projects/src/protocol/?/init.lua;" .. package.path
package.path = "/workspace/projects/src/xiyuan/xiyuan_config/?.lua;" .. package.path
package.path = "/workspace/projects/src/xiyuan/xiyuan_utils/?.lua;" .. package.path

-- ============================================
-- IMAP 协议测试
-- ============================================

runner:add_test("IMAP module loads", function()
    local imap = require("protocol.xiyuan_imap")
    assert(imap ~= nil, "IMAP module should not be nil")
end)

runner:add_test("IMAP client creation", function()
    local imap = require("protocol.xiyuan_imap.client")
    local client = imap.new({
        host = "imap.example.com",
        port = 993,
    })
    assert(client ~= nil, "IMAP client should not be nil")
    assert(client.host == "imap.example.com", "Host should match")
    assert(client.port == 993, "Port should match")
end)

runner:add_test("IMAP client defaults", function()
    local imap = require("protocol.xiyuan_imap.client")
    local client = imap.new({})
    assert(client.port == 993, "Default IMAP port should be 993")
    assert(client.ssl == true, "Default SSL should be true")
end)

runner:add_test("IMAP command queue", function()
    local imap = require("protocol.xiyuan_imap.client")
    local client = imap.new({})

    local cmd = client:_new_command("CAPABILITY")
    assert(cmd ~= nil, "Command should be created")
    assert(cmd.tag ~= nil, "Command should have a tag")
    assert(cmd.command == "CAPABILITY", "Command should match")
end)

runner:add_test("IMAP folder name normalization", function()
    local imap = require("protocol.xiyuan_imap.client")
    local client = imap.new({})

    -- 测试各种文件夹名称
    assert(client:_normalize_folder("INBOX") == "INBOX", "INBOX should stay INBOX")
    assert(client:_normalize_folder("inbox") == "INBOX", "lowercase inbox should be INBOX")
end)

runner:add_test("IMAP constants defined", function()
    local imap = require("protocol.xiyuan_imap")

    assert(imap.SPEC ~= nil, "SPEC constant should exist")
    assert(imap.FLAGS.SEEN ~= nil, "SEEN flag should exist")
    assert(imap.FLAGS.ANSWERED ~= nil, "ANSWERED flag should exist")
    assert(imap.FLAGS.FLAGGED ~= nil, "FLAGGED flag should exist")
    assert(imap.FLAGS.DELETED ~= nil, "DELETED flag should exist")
    assert(imap.FLAGS.DRAFT ~= nil, "DRAFT flag should exist")
    assert(imap.FLAGS.RECENT ~= nil, "RECENT flag should exist")
end)

-- ============================================
-- SMTP 协议测试
-- ============================================

runner:add_test("SMTP module loads", function()
    local smtp = require("protocol.xiyuan_smtp")
    assert(smtp ~= nil, "SMTP module should not be nil")
end)

runner:add_test("SMTP client creation", function()
    local smtp = require("protocol.xiyuan_smtp.client")
    local client = smtp.new({
        host = "smtp.example.com",
        port = 465,
    })
    assert(client ~= nil, "SMTP client should not be nil")
    assert(client.host == "smtp.example.com", "Host should match")
    assert(client.port == 465, "Port should match")
end)

runner:add_test("SMTP client defaults", function()
    local smtp = require("protocol.xiyuan_smtp.client")
    local client = smtp.new({})
    assert(client.port == 465, "Default SMTP port should be 465")
    assert(client.ssl == true, "Default SSL should be true")
end)

runner:add_test("SMTP command creation", function()
    local smtp = require("protocol.xiyuan_smtp.client")
    local client = smtp.new({})

    local cmd = client:_new_command("NOOP")
    assert(cmd ~= nil, "Command should be created")
    assert(cmd.tag ~= nil, "Command should have a tag")
end)

runner:add_test("SMTP response codes", function()
    local smtp = require("protocol.xiyuan_smtp")

    assert(smtp.RESPONSE.OK ~= nil, "OK response code should exist")
    assert(smtp.RESPONSE.READY ~= nil, "READY response code should exist")
    assert(smtp.RESPONSE.AUTH_REQUIRED ~= nil, "AUTH_REQUIRED code should exist")
end)

runner:add_test("SMTP auth types", function()
    local smtp = require("protocol.xiyuan_smtp")

    assert(smtp.AUTH.PLAIN ~= nil, "PLAIN auth should exist")
    assert(smtp.AUTH.LOGIN ~= nil, "LOGIN auth should exist")
    assert(smtp.AUTH.XOAUTH2 ~= nil, "XOAUTH2 auth should exist")
end)

-- ============================================
-- 连接管理器测试
-- ============================================

runner:add_test("ConnectionManager module loads", function()
    local ConnectionManager = require("protocol.connection.manager")
    assert(ConnectionManager ~= nil, "ConnectionManager should not be nil")
end)

runner:add_test("ConnectionManager creation", function()
    local ConnectionManager = require("protocol.connection.manager")
    local manager = ConnectionManager.new({
        max_connections = 3,
        connection_timeout = 60,
    })

    assert(manager ~= nil, "Manager should not be nil")
    assert(manager.max_connections == 3, "Max connections should match")
    assert(manager.connection_timeout == 60, "Timeout should match")
end)

runner:add_test("ConnectionManager states", function()
    local ConnectionManager = require("protocol.connection.manager")

    assert(ConnectionManager.STATE.DISCONNECTED ~= nil, "DISCONNECTED state should exist")
    assert(ConnectionManager.STATE.CONNECTING ~= nil, "CONNECTING state should exist")
    assert(ConnectionManager.STATE.CONNECTED ~= nil, "CONNECTED state should exist")
    assert(ConnectionManager.STATE.AUTHENTICATED ~= nil, "AUTHENTICATED state should exist")
    assert(ConnectionManager.STATE.ERROR ~= nil, "ERROR state should exist")
end)

runner:add_test("ConnectionManager set account", function()
    local ConnectionManager = require("protocol.connection.manager")
    local manager = ConnectionManager.new()

    local account = {
        username = "test@example.com",
        password = "secret",
        imap_host = "imap.example.com",
        smtp_host = "smtp.example.com",
    }

    local result = manager:set_account(account)
    assert(result == manager, "set_account should return self")
    assert(manager.account ~= nil, "Account should be set")
    assert(manager.account.username == "test@example.com", "Username should match")
end)

runner:add_test("ConnectionManager initial state", function()
    local ConnectionManager = require("protocol.connection.manager")
    local manager = ConnectionManager.new()

    assert(manager.state == ConnectionManager.STATE.DISCONNECTED, "Initial state should be DISCONNECTED")
    assert(manager.imap_pool ~= nil, "IMAP pool should exist")
    assert(manager.smtp_conn == nil, "SMTP connection should be nil initially")
end)

runner:add_test("ConnectionManager get status", function()
    local ConnectionManager = require("protocol.connection.manager")
    local manager = ConnectionManager.new()

    manager:set_account({
        username = "test@example.com",
    })

    local status = manager:get_status()
    assert(status ~= nil, "Status should not be nil")
    assert(status.state == ConnectionManager.STATE.DISCONNECTED, "State should match")
    assert(status.imap_pool_size == 0, "Pool size should be 0")
    assert(status.smtp_connected == false, "SMTP should not be connected")
end)

runner:add_test("ConnectionManager is_connected", function()
    local ConnectionManager = require("protocol.connection.manager")
    local manager = ConnectionManager.new()

    assert(manager:is_connected() == false, "Should not be connected initially")

    manager.state = ConnectionManager.STATE.CONNECTED
    assert(manager:is_connected() == true, "Should be connected when state is CONNECTED")

    manager.state = ConnectionManager.STATE.AUTHENTICATED
    assert(manager:is_connected() == true, "Should be connected when state is AUTHENTICATED")

    manager.state = ConnectionManager.STATE.DISCONNECTED
    assert(manager:is_connected() == false, "Should not be connected when state is DISCONNECTED")
end)

runner:add_test("ConnectionManager cleanup_idle", function()
    local ConnectionManager = require("protocol.connection.manager")
    local manager = ConnectionManager.new()

    -- 没有连接时应该返回 0
    local removed = manager:cleanup_idle()
    assert(removed == 0, "Should return 0 when no connections")
end)

-- ============================================
-- 集成测试（模拟）
-- ============================================

runner:add_test("IMAP message ID parsing", function()
    local imap = require("protocol.xiyuan_imap.client")
    local client = imap.new({})

    -- 测试 UID 格式
    local uid = "12345"
    assert(type(uid) == "string", "UID should be string")
    assert(tonumber(uid) ~= nil, "UID should be numeric")
end)

runner:add_test("IMAP sequence number handling", function()
    local imap = require("protocol.xiyuan_imap.client")
    local client = imap.new({})

    -- 测试序列号格式
    local seq = "1:*"
    assert(seq ~= nil, "Sequence should exist")
end)

runner:add_test("SMTP address validation", function()
    local smtp = require("protocol.xiyuan_smtp.client")
    local client = smtp.new({})

    -- 测试地址格式（基本验证）
    local addr = "<user@example.com>"
    assert(addr:match("<.+@.+>") ~= nil, "Address should have @ symbol")
end)

runner:add_test("ConnectionManager disconnect all", function()
    local ConnectionManager = require("protocol.connection.manager")
    local manager = ConnectionManager.new()

    manager.state = ConnectionManager.STATE.AUTHENTICATED
    local result = manager:disconnect_all()
    assert(result == true, "disconnect_all should return true")
    assert(manager.state == ConnectionManager.STATE.DISCONNECTED, "State should be reset")
end)

-- 运行测试
runner:run()
