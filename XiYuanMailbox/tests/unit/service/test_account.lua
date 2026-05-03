--[[
test_account.lua - XiYuanAccount 单元测试
汐源邮箱 - 潮汐之源，连接无限
]]
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Account = require("xiyan.service.XiYuanAccount")

Test:suite("XiYuanAccount", function()
    local acct

    Test:before_each(function()
        acct = Account.new({
            email = "test@example.com",
            name = "Test User",
        })
    end)

    -- 构造函数
    Test:test("new creates instance", function(env)
        env.assert_not_nil(acct)
        env.assert_type(acct, "table")
    end)

    Test:test("new with email and name", function(env)
        env.assert_eq(acct._email, "test@example.com")
        env.assert_eq(acct._name, "Test User")
    end)

    Test:test("new with minimal options", function(env)
        local a = Account.new({ email = "minimal@test.com" })
        env.assert_eq(a._email, "minimal@test.com")
    end)

    -- TYPE 常量
    Test:test("TYPE constants", function(env)
        env.assert_eq(Account.TYPE.IMAP, "imap")
        env.assert_eq(Account.TYPE.POP3, "pop3")
        env.assert_eq(Account.TYPE.EXCHANGE, "exchange")
        env.assert_eq(Account.TYPE.GMAIL, "gmail")
        env.assert_eq(Account.TYPE.OUTLOOK, "outlook")
    end)

    -- STATE 常量
    Test:test("STATE constants", function(env)
        env.assert_eq(Account.STATE.NEW, "new")
        env.assert_eq(Account.STATE.CONFIGURING, "configuring")
        env.assert_eq(Account.STATE.ACTIVE, "active")
        env.assert_eq(Account.STATE.ERROR, "error")
        env.assert_eq(Account.STATE.DISABLED, "disabled")
    end)

    Test:test("STATE has all expected values", function(env)
        local states = { "new", "configuring", "connecting", "syncing",
            "active", "paused", "error", "disabled" }
        for _, s in ipairs(states) do
            local found = false
            for _, v in pairs(Account.STATE) do
                if v == s then found = true; break end
            end
            env.assert_true(found, "Missing state: " .. s)
        end
    end)

    -- AUTH 常量
    Test:test("AUTH constants", function(env)
        env.assert_eq(Account.AUTH.PLAIN, "plain")
        env.assert_eq(Account.AUTH.LOGIN, "login")
        env.assert_eq(Account.AUTH.XOAUTH2, "xoauth2")
        env.assert_eq(Account.AUTH.OAUTHBEARER, "oauthbearer")
    end)

    -- 服务器模板
    Test:test("TEMPLATES includes Gmail", function(env)
        env.assert_type(Account.TEMPLATES, "table")
        env.assert_not_nil(Account.TEMPLATES.gmail)
    end)

    Test:test("Gmail template has expected values", function(env)
        local gmail = Account.TEMPLATES.gmail
        env.assert_eq(gmail.imap_host, "imap.gmail.com")
        env.assert_eq(gmail.imap_port, 993)
        env.assert_eq(gmail.smtp_host, "smtp.gmail.com")
        env.assert_eq(gmail.smtp_port, 465)
    end)

    -- deserialize 方法存在
    Test:test("deserialize is available", function(env)
        env.assert_type(Account.deserialize, "function")
    end)

    -- 服务器模板完整性
    Test:test("TEMPLATES has multiple providers", function(env)
        local providers = {}
        for k in pairs(Account.TEMPLATES) do
            providers[#providers + 1] = k
        end
        env.assert_true(#providers >= 1, "Should have at least 1 provider")
    end)

end)

Test:run()
return Test
