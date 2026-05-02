--[[
test_eml_parser.lua - XiYuanEMLParser 单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanEMLParser = require("xiyan.io.XiYuanEMLParser")

------------------------------------------------------------------------------
-- 测试数据
------------------------------------------------------------------------------

local TEST_EML_SIMPLE = [[From: Sender <sender@example.com>
To: Recipient <recipient@example.com>
Subject: Test Email
Date: Wed, 15 May 2024 10:30:00 +0800
Message-ID: <test123@example.com>
Content-Type: text/plain

This is the email body.
]]

local TEST_EML_BASE64 = [[From: Sender <sender@example.com>
To: Recipient <recipient@example.com>
Subject: Encoded Email
Date: Wed, 15 May 2024 10:30:00 +0800
Content-Transfer-Encoding: base64

SGVsbG8gV29ybGQhIFRoaXMgaXMgYSB0ZXN0IGVtYWlsLg==
]]

local TEST_EML_QP = [[From: Sender <sender@example.com>
To: Recipient <recipient@example.com>
Subject: Quoted-Printable Email
Date: Wed, 15 May 2024 10:30:00 +0800
Content-Transfer-Encoding: quoted-printable

Hello=20World!
]]

local TEST_EML_FOLDED = [[From: Sender <sender@example.com>
To: Recipient <recipient@example.com>
Subject: Long Subject Line That
    Continues On Next Line
Date: Wed, 15 May 2024 10:30:00 +0800

Folded header test.
]]

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanEMLParser", function()

    Test:test("parse_simple", function(env)
        local parser = XiYuanEMLParser.new()
        local ok, err = parser:parse_string(TEST_EML_SIMPLE)
        env.assert_true(ok, "解析应成功: " .. tostring(err))

        local result = parser:get_result()
        env.assert_not_nil(result.headers["from"], "应有 from 头")
        env.assert_not_nil(result.headers["to"], "应有 to 头")
        env.assert_eq(result.headers["subject"], "Test Email", "主题应正确")
    end)

    Test:test("get_subject", function(env)
        local parser = XiYuanEMLParser.new()
        parser:parse_string(TEST_EML_SIMPLE)

        local subject = parser:get_subject()
        env.assert_eq(subject, "Test Email", "主题应正确")
    end)

    Test:test("get_from", function(env)
        local parser = XiYuanEMLParser.new()
        parser:parse_string(TEST_EML_SIMPLE)

        local from = parser:get_from()
        env.assert_not_nil(from[1], "应有发件人")
        env.assert_eq(from[1].email, "sender@example.com", "发件人地址应正确")
        env.assert_eq(from[1].display_name, "Sender", "发件人显示名应正确")
    end)

    Test:test("get_to", function(env)
        local parser = XiYuanEMLParser.new()
        parser:parse_string(TEST_EML_SIMPLE)

        local to = parser:get_to()
        env.assert_not_nil(to[1], "应有收件人")
        env.assert_eq(to[1].email, "recipient@example.com", "收件人地址应正确")
    end)

    Test:test("get_date", function(env)
        local parser = XiYuanEMLParser.new()
        parser:parse_string(TEST_EML_SIMPLE)

        local date = parser:get_date()
        env.assert_not_nil(date, "应有日期")
        env.assert_true(date:find("2024") ~= nil, "日期应包含年份")
    end)

    Test:test("get_message_id", function(env)
        local parser = XiYuanEMLParser.new()
        parser:parse_string(TEST_EML_SIMPLE)

        local msgid = parser:get_message_id()
        env.assert_not_nil(msgid, "应有消息 ID")
        env.assert_true(msgid:find("test123") ~= nil, "消息 ID 应包含预期内容")
    end)

    Test:test("body_parsing", function(env)
        local parser = XiYuanEMLParser.new()
        parser:parse_string(TEST_EML_SIMPLE)

        local result = parser:get_result()
        env.assert_not_nil(result.body, "应有正文")
        env.assert_true(result.body.raw:find("email body") ~= nil, "正文应包含预期内容")
    end)

    Test:test("base64_decode", function(env)
        local parser = XiYuanEMLParser.new({ decode_content = true })
        parser:parse_string(TEST_EML_BASE64)

        local result = parser:get_result()
        env.assert_not_nil(result.body.decoded, "应有解码正文")
        env.assert_true(result.body.decoded:find("Hello World") ~= nil, "Base64 应正确解码")
    end)

    Test:test("quoted_printable_decode", function(env)
        local parser = XiYuanEMLParser.new({ decode_content = true })
        parser:parse_string(TEST_EML_QP)

        local result = parser:get_result()
        env.assert_not_nil(result.body.decoded, "应有解码正文")
        env.assert_true(result.body.decoded:find("Hello World") ~= nil, "Quoted-Printable 应正确解码")
    end)

    Test:test("folded_headers", function(env)
        local parser = XiYuanEMLParser.new()
        parser:parse_string(TEST_EML_FOLDED)

        local subject = parser:get_subject()
        env.assert_true(subject:find("Continues On Next Line") ~= nil, "折叠头应合并")
    end)

    Test:test("address_parsing", function(env)
        local parser = XiYuanEMLParser.new()

        local addr = parser:_parse_address("user@example.com")
        env.assert_eq(addr[1].email, "user@example.com", "简单地址解析失败")

        local addr2 = parser:_parse_address("Display Name <user@example.com>")
        env.assert_eq(addr2[1].email, "user@example.com", "带显示名地址解析失败")
        env.assert_eq(addr2[1].display_name, "Display Name", "显示名解析失败")

        parser:close()
    end)

    Test:test("summarize", function(env)
        local parser = XiYuanEMLParser.new()
        parser:parse_string(TEST_EML_SIMPLE)

        local result = parser:get_result()
        local summary = XiYuanEMLParser.summarize(result)

        env.assert_eq(summary.subject, "Test Email", "摘要主题应正确")
        env.assert_eq(summary.from, "sender@example.com", "摘要发件人应正确")

        parser:close()
    end)

    Test:test("no_decode", function(env)
        local parser = XiYuanEMLParser.new({ decode_content = false })
        parser:parse_string(TEST_EML_BASE64)

        local result = parser:get_result()
        -- 不解码时，decoded 应等于 raw
        env.assert_eq(result.body.decoded, result.body.raw, "不解码时应保留原始内容")

        parser:close()
    end)

    Test:test("error_handling", function(env)
        local parser = XiYuanEMLParser.new()

        -- 无分隔符的无效内容
        local ok, err = parser:parse_string("No header separator here")
        env.assert_false(ok, "无效格式应返回错误")
        env.assert_not_nil(err, "应有错误信息")
    end)

end)

return Test
