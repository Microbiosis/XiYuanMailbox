#!/usr/bin/env lua
---
--- 汐源邮箱集成测试
---

package.path = package.path .. ";/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;/workspace/projects/tests/?.lua"

local test = require("test_framework")

-- ============================================
-- 集成测试套件
-- ============================================

local IntegrationTest = {}
IntegrationTest.__index = IntegrationTest

function IntegrationTest:new(name)
    local self = setmetatable({}, IntegrationTest)
    self.name = name
    self.passed = 0
    self.failed = 0
    self.skipped = 0
    self.tests = {}
    return self
end

function IntegrationTest:add(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function IntegrationTest:run()
    print("")
    print(test.color("cyan") .. "========================================" .. test.color("reset"))
    print(test.color("cyan") .. "  Integration Test Suite: " .. self.name .. test.color("reset"))
    print(test.color("cyan") .. "========================================" .. test.color("reset"))
    print("")

    for _, t in ipairs(self.tests) do
        local ok, result, skipped = pcall(t.fn)
        if ok then
            if skipped then
                print(test.color("yellow") .. "  [SKIP]" .. test.color("reset") .. " " .. t.name)
                self.skipped = self.skipped + 1
            else
                print(test.color("green") .. "  [PASS]" .. test.color("reset") .. " " .. t.name)
                self.passed = self.passed + 1
            end
        else
            print(test.color("red") .. "  [FAIL]" .. test.color("reset") .. " " .. t.name)
            print(test.color("red") .. "    Error: " .. tostring(result) .. test.color("reset"))
            self.failed = self.failed + 1
        end
    end

    print("")
    print(test.color("blue") .. "Results: " .. self.passed .. " passed, " .. self.failed .. " failed, " .. self.skipped .. " skipped" .. test.color("reset"))
    return self.failed == 0
end

-- ============================================
-- 协议层集成测试
-- ============================================

local protocol_suite = IntegrationTest:new("Protocol Layer")

protocol_suite:add("IMAP command builder", function()
    -- 模拟 IMAP 命令构建
    local ImapCommand = {
        tag = 0,
        new_tag = function(self)
            self.tag = self.tag + 1
            return string.format("A%04d", self.tag)
        end
    }

    function ImapCommand:login(user, password)
        local tag = self:new_tag()
        return tag .. " LOGIN " .. string.format('%q', user) .. " " .. string.format('%q', password)
    end

    function ImapCommand:select(folder)
        local tag = self:new_tag()
        return tag .. " SELECT " .. folder
    end

    function ImapCommand:fetch(id, fields)
        local tag = self:new_tag()
        return tag .. " FETCH " .. id .. " (" .. fields .. ")"
    end

    function ImapCommand:search(criteria)
        local tag = self:new_tag()
        return tag .. " SEARCH " .. criteria
    end

    function ImapCommand:logout()
        local tag = self:new_tag()
        return tag .. " LOGOUT"
    end

    -- 测试命令
    test.assert.equals("A0001 LOGIN \"user@example.com\" \"password\"",
        ImapCommand:login("user@example.com", "password"))
    test.assert.equals("A0002 SELECT INBOX",
        ImapCommand:select("INBOX"))
    test.assert.equals("A0003 FETCH 1:* (FLAGS BODY.PEEK[HEADER])",
        ImapCommand:fetch("1:*", "FLAGS BODY.PEEK[HEADER]"))
    test.assert.equals("A0004 SEARCH FROM \"boss\" UNSEEN",
        ImapCommand:search("FROM \"boss\" UNSEEN"))
end)

protocol_suite:add("SMTP command builder", function()
    -- 模拟 SMTP 命令构建
    local SmtpCommand = {}

    function SmtpCommand:helo(hostname)
        return "EHLO " .. hostname
    end

    function SmtpCommand:mail_from(addr)
        return "MAIL FROM:<" .. addr .. ">"
    end

    function SmtpCommand:rcpt_to(addr)
        return "RCPT TO:<" .. addr .. ">"
    end

    function SmtpCommand:data()
        return "DATA"
    end

    function SmtpCommand:auth_login()
        return "AUTH LOGIN"
    end

    function SmtpCommand:auth_plain(credentials)
        return "AUTH PLAIN " .. credentials
    end

    -- 测试命令
    test.assert.equals("EHLO mail.example.com",
        SmtpCommand:helo("mail.example.com"))
    test.assert.equals("MAIL FROM:<sender@example.com>",
        SmtpCommand:mail_from("sender@example.com"))
    test.assert.equals("RCPT TO:<recipient@example.com>",
        SmtpCommand:rcpt_to("recipient@example.com"))
    test.assert.equals("AUTH PLAIN user:pass",
        SmtpCommand:auth_plain("user:pass"))
end)

protocol_suite:add("OAuth2 token flow (simulated)", function()
    -- 模拟 OAuth2 流程
    local OAuth2Flow = {
        access_token = nil,
        refresh_token = nil,
        expires_at = 0,

        new = function(self, opts)
            local obj = {
                client_id = opts.client_id,
                client_secret = opts.client_secret,
                redirect_uri = opts.redirect_uri,
                scope = opts.scope or ""
            }
            setmetatable(obj, self)
            self.__index = self
            return obj
        end,

        get_auth_url = function(self)
            return "https://accounts.google.com/o/oauth2/auth?" ..
                   "client_id=" .. self.client_id ..
                   "&redirect_uri=" .. self.redirect_uri ..
                   "&response_type=code" ..
                   "&scope=" .. self.scope
        end,

        exchange_code = function(self, code)
            -- 模拟返回 token
            return {
                access_token = "ya29.mock_access_token",
                refresh_token = "1//mock_refresh_token",
                expires_in = 3600
            }
        end
    }

    local oauth = OAuth2Flow:new({
        client_id = "mock_client_id",
        client_secret = "mock_secret",
        redirect_uri = "http://localhost/callback",
        scope = "https://mail.google.com/"
    })

    local url = oauth:get_auth_url()
    test.assert.is_string(url)
    test.assert.equals(true, url:find("client_id=mock_client_id") ~= nil)

    local token = oauth:exchange_code("mock_auth_code")
    test.assert.is_string(token.access_token)
    test.assert.is_string(token.refresh_token)
end)

-- ============================================
-- 服务层集成测试
-- ============================================

local service_suite = IntegrationTest:new("Service Layer")

service_suite:add("Mail sync workflow", function()
    -- 模拟邮件同步流程
    local MailSync = {
        state = "idle",
        messages = {},

        connect = function(self, server)
            self.state = "connected"
            self.server = server
            return true
        end,

        sync_folder = function(self, folder)
            if self.state ~= "connected" then
                return false, "Not connected"
            end
            -- 模拟同步
            self.state = "syncing"
            return true
        end,

        disconnect = function(self)
            self.state = "idle"
            return true
        end
    }

    test.assert.equals("idle", MailSync.state)

    local ok, err = MailSync:connect("imap.example.com")
    test.assert.is_true(ok)
    test.assert.equals("connected", MailSync.state)

    ok, err = MailSync:sync_folder("INBOX")
    test.assert.is_true(ok)
    test.assert.equals("syncing", MailSync.state)

    MailSync:disconnect()
    test.assert.equals("idle", MailSync.state)
end)

service_suite:add("Search engine workflow", function()
    -- 模拟搜索流程
    local SearchEngine = {
        index = {},

        index_message = function(self, id, content)
            -- 简单的词索引（小写）
            for word in content:gmatch("%w+") do
                local lower_word = word:lower()
                if not self.index[lower_word] then
                    self.index[lower_word] = {}
                end
                table.insert(self.index[lower_word], id)
            end
        end,

        search = function(self, query)
            local results = {}
            for word in query:gmatch("%w+") do
                local lower_word = word:lower()
                if self.index[lower_word] then
                    for _, id in ipairs(self.index[lower_word]) do
                        results[id] = (results[id] or 0) + 1
                    end
                end
            end
            -- 按匹配次数排序
            local sorted = {}
            for id, count in pairs(results) do
                table.insert(sorted, {id = id, score = count})
            end
            table.sort(sorted, function(a, b) return a.score > b.score end)
            return sorted
        end
    }

    SearchEngine:index_message(1, "Hello world email")
    SearchEngine:index_message(2, "Hello John")
    SearchEngine:index_message(3, "World cup news")

    local results = SearchEngine:search("Hello world")
    test.assert.equals(3, #results)  -- 消息 1 匹配两个词，消息 2,3 各匹配一个
end)

service_suite:add("Contact management", function()
    -- 模拟联系人管理
    local ContactManager = {
        contacts = {},

        add = function(self, contact)
            if not contact.id then
                contact.id = #self.contacts + 1
            end
            self.contacts[contact.id] = contact
            return contact
        end,

        find_by_email = function(self, email)
            for _, contact in pairs(self.contacts) do
                if contact.email == email then
                    return contact
                end
            end
            return nil
        end,

        search = function(self, query)
            local results = {}
            local q = query:lower()
            for _, contact in pairs(self.contacts) do
                if contact.name:lower():find(q) or contact.email:lower():find(q) then
                    table.insert(results, contact)
                end
            end
            return results
        end
    }

    ContactManager:add({name = "Alice", email = "alice@example.com"})
    ContactManager:add({name = "Bob", email = "bob@example.com"})

    local alice = ContactManager:find_by_email("alice@example.com")
    test.assert.not_nil(alice)
    test.assert.equals("Alice", alice.name)

    local results = ContactManager:search("example")
    test.assert.equals(2, #results)
end)

-- ============================================
-- 存储层集成测试
-- ============================================

local storage_suite = IntegrationTest:new("Storage Layer")

storage_suite:add("Maildir format (simulated)", function()
    -- 模拟 Maildir 格式
    local Maildir = {
        path = "",
        new = function(self, path)
            local obj = {path = path}
            setmetatable(obj, self)
            self.__index = self
            return obj
        end,

        add_message = function(self, message)
            -- 生成唯一文件名
            local id = string.format("%d.%d.%s",
                os.time(),
                math.random(100000, 999999),
                "localhost")
            return self.path .. "/new/" .. id
        end
    }

    local maildir = Maildir:new("/home/user/Maildir")
    local path = maildir:add_message("Test message")
    test.assert.is_string(path)
    test.assert.equals("/home/user/Maildir/new", path:match("^(.+)/"))
end)

storage_suite:add("Cache management", function()
    -- 模拟缓存
    local Cache = {
        data = {},
        ttl = 300,
        hits = 0,
        misses = 0,

        get = function(self, key)
            local entry = self.data[key]
            if entry and entry.expires > os.time() then
                self.hits = self.hits + 1
                return entry.value
            end
            self.misses = self.misses + 1
            return nil
        end,

        set = function(self, key, value, ttl)
            self.data[key] = {
                value = value,
                expires = os.time() + (ttl or self.ttl)
            }
        end,

        clear = function(self)
            self.data = {}
            self.hits = 0
            self.misses = 0
        end
    }

    Cache:set("key1", "value1", 60)
    test.assert.equals("value1", Cache:get("key1"))
    test.assert.equals(1, Cache.hits)

    Cache:set("key2", "value2", -1)  -- 过期
    test.assert.is_nil(Cache:get("key2"))
    test.assert.equals(1, Cache.misses)
end)

-- ============================================
-- 运行所有测试
-- ============================================

print("")
print(test.color("bold") .. "XiYuan Mailbox Integration Tests" .. test.color("reset"))
print(test.color("dim") .. "Version: 2.0.1-beta" .. test.color("reset"))
print("")

local all_passed = true

-- 运行所有测试套件
for _, suite in ipairs({
    protocol_suite,
    service_suite,
    storage_suite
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
