--[[
test_mbox_parser.lua - XiYuanMboxParser 单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanMboxParser = require("xiyan.io.XiYuanMboxParser")

------------------------------------------------------------------------------
-- 测试数据
------------------------------------------------------------------------------

local TEST_MBOX_SIMPLE = [[From "Sender Name" <sender@example.com> Wed May 15 10:30:00 2024
From: Sender Name <sender@example.com>
To: Recipient <recipient@example.com>
Subject: Test Email
Date: Wed, 15 May 2024 10:30:00 +0800
Message-ID: <test123@example.com>

This is the email body.
]]

local TEST_MBOX_MULTI = [[From alice@example.com Wed May 15 10:00:00 2024
From: Alice <alice@example.com>
To: Bob <bob@example.com>
Subject: First Email
Date: Wed, 15 May 2024 10:00:00 +0800

First email body.

From bob@example.com Wed May 15 11:00:00 2024
From: Bob <bob@example.com>
To: Alice <alice@example.com>
Subject: Second Email
Date: Wed, 15 May 2024 11:00:00 +0800

Second email body.
]]

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanMboxParser", function()

    Test:test("parse_simple", function(env)
        local parser = XiYuanMboxParser.new()
        local ok, err = parser:parse_string(TEST_MBOX_SIMPLE)
        env.assert_true(ok, "解析应成功: " .. tostring(err))

        local mail = parser:parse_next()
        env.assert_not_nil(mail, "应解析出邮件")
        env.assert_eq(mail.sender.address, "sender@example.com", "发件人地址应正确")
        env.assert_eq(mail.sender.display_name, "Sender Name", "显示名称应正确")
        env.assert_eq(mail.headers.subject, "Test Email", "主题应正确")

        local next_mail = parser:parse_next()
        env.assert_nil(next_mail, "只有一封邮件")

        parser:close()
    end)

    Test:test("parse_multi", function(env)
        local parser = XiYuanMboxParser.new()
        parser:parse_string(TEST_MBOX_MULTI)

        local mails = parser:parse_all()
        env.assert_eq(#mails, 2, "应有 2 封邮件，实际: " .. #mails)
        env.assert_eq(mails[1].sender.address, "alice@example.com", "第一封发件人应正确")
        env.assert_eq(mails[2].sender.address, "bob@example.com", "第二封发件人应正确")

        parser:close()
    end)

    Test:test("from_parsing", function(env)
        local parser = XiYuanMboxParser.new()

        -- 测试标准格式
        local sender = parser:_parse_from_line("From user@domain.com Wed May 15 10:00:00 2024")
        env.assert_eq(sender.address, "user@domain.com", "地址解析失败")

        -- 测试带引号格式
        local sender2 = parser:_parse_from_line('From "Display Name" <user@domain.com>')
        env.assert_eq(sender2.address, "user@domain.com", "带引号地址解析失败")
        env.assert_eq(sender2.display_name, "Display Name", "显示名称解析失败")

        parser:close()
    end)

    Test:test("header_parsing", function(env)
        local parser = XiYuanMboxParser.new()
        parser:parse_string(TEST_MBOX_SIMPLE)

        local mail = parser:parse_next()
        env.assert_not_nil(mail, "应解析出邮件")

        -- 验证头部键名规范化
        env.assert_not_nil(mail.headers["from"], "应有 from 头")
        env.assert_not_nil(mail.headers["to"], "应有 to 头")
        env.assert_not_nil(mail.headers["subject"], "应有 subject 头")
        env.assert_not_nil(mail.headers["date"], "应有 date 头")

        parser:close()
    end)

    Test:test("body_parsing", function(env)
        local parser = XiYuanMboxParser.new()
        parser:parse_string(TEST_MBOX_SIMPLE)

        local mail = parser:parse_next()
        env.assert_not_nil(mail, "应解析出邮件")
        env.assert_true(mail.body:find("email body") ~= nil, "正文应包含预期内容")

        parser:close()
    end)

    Test:test("iterator", function(env)
        local parser = XiYuanMboxParser.new()
        parser:parse_string(TEST_MBOX_MULTI)

        local count = 0
        for mail in parser:iter() do
            if mail then
                count = count + 1
            else
                break
            end
        end

        env.assert_eq(count, 2, "迭代器应返回 2 封邮件")

        parser:close()
    end)

    Test:test("stats", function(env)
        local parser = XiYuanMboxParser.new()
        parser:parse_string(TEST_MBOX_MULTI)
        parser:parse_all()

        local stats = parser:get_stats()
        env.assert_eq(stats.mail_count, 2, "邮件计数应正确")
        env.assert_true(stats.total_size > 0, "总大小应大于 0")

        parser:close()
    end)

    Test:test("extract_address", function(env)
        local addr = XiYuanMboxParser.extract_address("From user@domain.com")
        env.assert_eq(addr, "user@domain.com", "提取地址失败")

        local addr2 = XiYuanMboxParser.extract_address("From <user@domain.com>")
        env.assert_eq(addr2, "user@domain.com", "提取带括号地址失败")
    end)

    Test:test("clean_body", function(env)
        local body = ">From test@email.com\nContent here"
        local cleaned = XiYuanMboxParser.clean_body(body)
        env.assert_true(cleaned:find("^From test@email.com") ~= nil, "应清理 UUCP From")
    end)

end)

Test:run()
return Test
