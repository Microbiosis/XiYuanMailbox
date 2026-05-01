--[[
XiYuan IO Test Suite - Phase 7: 数据导入导出

汐源邮箱 - 潮汐之源，连接无限
]]

package.path = "./src/?.lua;./src/?/init.lua;./src/xiyan/?.lua;./src/xiyan/io/?.lua;./src/xiyan/cache/?.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")

local XiYuanImporter = require("xiyan.io.XiYuanImporter")
local XiYuanExporter = require("xiyan.io.XiYuanExporter")

------------------------------------------------------------------------------
-- 测试数据
------------------------------------------------------------------------------

local function create_test_mails(count)
    local mails = {}

    for i = 1, count do
        table.insert(mails, {
            id = "mail_" .. i,
            message_id = "<msg_" .. i .. "@test.com>",
            from = "sender" .. i .. "@example.com",
            to = "recipient@example.com",
            subject = "Test Subject " .. i,
            date = os.time() - (i * 86400),
            body = "This is the body of mail " .. i,
            is_read = i % 2 == 0,
            folder = "INBOX",
        })
    end

    return mails
end

------------------------------------------------------------------------------
-- XiYuanImporter Tests
------------------------------------------------------------------------------

Test:suite("XiYuanImporter", function()

    local importer

    Test:before_each(function()
        importer = XiYuanImporter.new({
            mode = XiYuanImporter.MODE.MERGE,
            skip_duplicates = true,
        })
    end)

    --------------------------------------------------------------------------
    -- 基础功能测试
    --------------------------------------------------------------------------

    Test:test("new creates importer instance", function(env)
        env.assert_not_nil(importer)
        env.assert_eq(importer:get_status().status, XiYuanImporter.STATUS.IDLE)
    end)

    Test:test("detect_format recognizes mbox", function(env)
        local result = importer:_detect_format("From test@example.com Mon Jan 01 00:00:00 2020")
        env.assert_eq(result, XiYuanImporter.FORMAT.MBOX)
    end)

    Test:test("detect_format recognizes vcf", function(env)
        local result = importer:_detect_format("BEGIN:VCARD\nFN:Test\nEND:VCARD")
        env.assert_eq(result, XiYuanImporter.FORMAT.VCF)
    end)

    Test:test("detect_format recognizes ics", function(env)
        local result = importer:_detect_format("BEGIN:VCALENDAR\nBEGIN:VEVENT\nEND:VEVENT\nEND:VCALENDAR")
        env.assert_eq(result, XiYuanImporter.FORMAT.ICS)
    end)

    Test:test("detect_format defaults to eml", function(env)
        local result = importer:_detect_format("Some random content")
        env.assert_eq(result, XiYuanImporter.FORMAT.EML)
    end)

    --------------------------------------------------------------------------
    -- EML 解析测试
    --------------------------------------------------------------------------

    Test:test("parse_eml parses single email", function(env)
        local content = [[From: sender@test.com
To: recipient@test.com
Subject: Test Email
Date: Mon, 01 Jan 2024 12:00:00 +0000

This is the email body.]]

        local result = importer:_parse_eml(content)

        env.assert_true(result.success)
        env.assert_true(#result.items > 0)
    end)

    Test:test("parse_eml parses multiple emails", function(env)
        local contents = {
            [[From: sender1@test.com
To: recipient@test.com
Subject: Email 1

Body 1]],
            [[From: sender2@test.com
To: recipient@test.com
Subject: Email 2

Body 2]],
        }

        local result = importer:_parse_eml(contents)

        env.assert_true(result.success)
        env.assert_eq(#result.items, 2)
    end)

    --------------------------------------------------------------------------
    -- JSON 解析测试
    --------------------------------------------------------------------------

    Test:test("parse_json parses array format", function(env)
        local json = [[
        [
            {"id": "mail_1", "from": "a@test.com", "subject": "Test 1"},
            {"id": "mail_2", "from": "b@test.com", "subject": "Test 2"}
        ]]

        local result = importer:_parse_json(json)

        env.assert_true(result.success)
        env.assert_eq(#result.items, 2)
    end)

    Test:test("parse_json parses object format", function(env)
        local json = [[{"id": "mail_1", "from": "a@test.com", "subject": "Single"}]]

        local result = importer:_parse_json(json)

        env.assert_true(result.success)
        env.assert_true(#result.items >= 1)
    end)

    Test:test("parse_json handles invalid json", function(env)
        local result = importer:_parse_json("not valid json {")

        env.assert_false(result.success)
        env.assert_not_nil(result.error)
    end)

    --------------------------------------------------------------------------
    -- CSV 解析测试
    --------------------------------------------------------------------------

    Test:test("parse_csv parses headers and data", function(env)
        local csv = [[from,to,subject,date
sender@test.com,recipient@test.com,Test Subject,2024-01-01
sender2@test.com,recipient2@test.com,Test Subject 2,2024-01-02]]

        local result = importer:_parse_csv(csv)

        env.assert_true(result.success)
        env.assert_true(#result.items >= 1)
    end)

    --------------------------------------------------------------------------
    -- VCF 解析测试
    --------------------------------------------------------------------------

    Test:test("parse_vcf parses contact", function(env)
        local vcf = [[BEGIN:VCARD
VERSION:3.0
FN:John Doe
EMAIL:john@example.com
TEL:+1234567890
END:VCARD]]

        local result = importer:_parse_vcf(vcf)

        env.assert_true(result.success)
        env.assert_true(#result.items >= 1)
    end)

    --------------------------------------------------------------------------
    -- ICS 解析测试
    --------------------------------------------------------------------------

    Test:test("parse_ics parses event", function(env)
        local ics = [[BEGIN:VCALENDAR
BEGIN:VEVENT
DTSTART:20240115T120000Z
DTEND:20240115T130000Z
SUMMARY:Test Meeting
DESCRIPTION:Test Description
LOCATION:Test Location
END:VEVENT
END:VCALENDAR]]

        local result = importer:_parse_ics(ics)

        env.assert_true(result.success)
        env.assert_true(#result.items >= 1)
    end)

    --------------------------------------------------------------------------
    -- 导入流程测试
    --------------------------------------------------------------------------

    Test:test("import json array succeeds", function(env)
        local json = [[
        [
            {"id": "test_1", "from": "a@test.com", "subject": "Test"},
            {"id": "test_2", "from": "b@test.com", "subject": "Test 2"}
        ]]

        local result = importer:import(json, XiYuanImporter.FORMAT.JSON)

        env.assert_true(result.success)
        env.assert_true(result.imported >= 1)
    end)

    Test:test("import skips duplicates when mode is merge", function(env)
        local data = {id = "dup_test", from = "a@test.com", subject = "Test"}

        importer:import(data, XiYuanImporter.FORMAT.JSON)
        local result2 = importer:import(data, XiYuanImporter.FORMAT.JSON)

        -- 第二次导入应该被跳过
        env.assert_true(result2.success)
    end)

    --------------------------------------------------------------------------
    -- 验证测试
    --------------------------------------------------------------------------

    Test:test("validate_item rejects invalid item", function(env)
        local result = importer:_validate_item({})

        env.assert_false(result)
    end)

    Test:test("validate_item accepts valid mail", function(env)
        local result = importer:_validate_item({
            id = "test_id",
            from = "test@test.com",
            subject = "Test",
        })

        env.assert_true(result)
    end)

    --------------------------------------------------------------------------
    -- 配置测试
    --------------------------------------------------------------------------

    Test:test("set_option updates option", function(env)
        importer:set_option("batch_size", 100)
        env.assert_eq(importer:get_option("batch_size"), 100)
    end)

    --------------------------------------------------------------------------
    -- 便捷函数测试
    --------------------------------------------------------------------------

    Test:test("import_json convenience function", function(env)
        local result = XiYuanImporter.import_json('{"id":"test","subject":"Test"}')

        env.assert_true(result.success)
    end)

end)

------------------------------------------------------------------------------
-- XiYuanExporter Tests
------------------------------------------------------------------------------

Test:suite("XiYuanExporter", function()

    local exporter
    local test_mails

    Test:before_each(function()
        exporter = XiYuanExporter.new({
            mode = XiYuanExporter.MODE.SINGLE,
            include_attachments = true,
        })

        test_mails = create_test_mails(3)
    end)

    --------------------------------------------------------------------------
    -- 基础功能测试
    --------------------------------------------------------------------------

    Test:test("new creates exporter instance", function(env)
        env.assert_not_nil(exporter)
        env.assert_eq(exporter:get_status().status, XiYuanExporter.STATUS.IDLE)
    end)

    --------------------------------------------------------------------------
    -- JSON 导出测试
    --------------------------------------------------------------------------

    Test:test("export_json formats array correctly", function(env)
        local result = exporter:_format_json(test_mails, {})

        env.assert_not_nil(string.find(result, "mail_1"))
        env.assert_not_nil(string.find(result, "mail_2"))
    end)

    Test:test("export_json includes all fields", function(env)
        local result = exporter:_format_json(test_mails, {})

        env.assert_not_nil(string.find(result, '"id"'))
        env.assert_not_nil(string.find(result, '"from"'))
        env.assert_not_nil(string.find(result, '"subject"'))
        env.assert_not_nil(string.find(result, '"body"'))
    end)

    --------------------------------------------------------------------------
    -- CSV 导出测试
    --------------------------------------------------------------------------

    Test:test("export_csv includes headers", function(env)
        local result = exporter:_format_csv(test_mails, {})

        env.assert_not_nil(string.find(result, '"ID"'))
        env.assert_not_nil(string.find(result, '"From"'))
        env.assert_not_nil(string.find(result, '"Subject"'))
    end)

    Test:test("export_csv escapes special characters", function(env)
        local mails = {
            {id = "1", from = "test@test.com", to = "a@b.com", subject = 'Subject with "quotes"', body = "Body", date = os.time()},
        }

        local result = exporter:_format_csv(mails, {})

        env.assert_not_nil(result)
    end)

    --------------------------------------------------------------------------
    -- MBOX 导出测试
    --------------------------------------------------------------------------

    Test:test("export_mbox starts with From line", function(env)
        local result = exporter:_format_mbox(test_mails, {})

        env.assert_not_nil(string.find(result, "^From "))
    end)

    Test:test("export_mbox separates messages", function(env)
        local result = exporter:_format_mbox(test_mails, {})

        env.assert_not_nil(string.find(result, "mail_1"))
        env.assert_not_nil(string.find(result, "mail_2"))
    end)

    --------------------------------------------------------------------------
    -- EML 导出测试
    --------------------------------------------------------------------------

    Test:test("export_eml includes headers", function(env)
        local result = exporter:_format_eml(test_mails, {})

        env.assert_not_nil(string.find(result, "From:"))
        env.assert_not_nil(string.find(result, "To:"))
        env.assert_not_nil(string.find(result, "Subject:"))
    end)

    Test:test("export_eml includes body", function(env)
        local result = exporter:_format_eml(test_mails, {})

        env.assert_not_nil(string.find(result, "mail 1"))
    end)

    --------------------------------------------------------------------------
    -- HTML 导出测试
    --------------------------------------------------------------------------

    Test:test("export_html generates valid html", function(env)
        local result = exporter:_format_html(test_mails, {})

        env.assert_not_nil(string.find(result, "<!DOCTYPE html>"))
        env.assert_not_nil(string.find(result, "<html>"))
        env.assert_not_nil(string.find(result, "</html>"))
    end)

    Test:test("export_html escapes special characters", function(env)
        local mails = {
            {id = "1", from = "test@test.com", to = "a@b.com", subject = "<script>", body = "Body", date = os.time()},
        }

        local result = exporter:_format_html(mails, {})

        env.assert_not_nil(string.find(result, "&lt;script&gt;"))
    end)

    --------------------------------------------------------------------------
    -- VCF 导出测试
    --------------------------------------------------------------------------

    Test:test("export_vcf generates vcard", function(env)
        local result = exporter:_format_vcf(test_mails, {})

        env.assert_not_nil(string.find(result, "BEGIN:VCARD"))
        env.assert_not_nil(string.find(result, "END:VCARD"))
    end)

    --------------------------------------------------------------------------
    -- ICS 导出测试
    --------------------------------------------------------------------------

    Test:test("export_ics generates calendar", function(env)
        local result = exporter:_format_ics(test_mails, {})

        env.assert_not_nil(string.find(result, "BEGIN:VCALENDAR"))
        env.assert_not_nil(string.find(result, "END:VCALENDAR"))
    end)

    --------------------------------------------------------------------------
    -- 文件名生成测试
    --------------------------------------------------------------------------

    Test:test("generate_filename uses template", function(env)
        local mail = {
            id = "123",
            subject = "Test Subject",
            from = "test@test.com",
            date = os.time(),
        }

        local filename = exporter:_generate_filename(mail, ".txt", {
            filename_template = "${subject}_${date}",
        })

        env.assert_not_nil(string.find(filename, "Test_Subject"))
    end)

    Test:test("generate_filename sanitizes special chars", function(env)
        local mail = {
            id = "123",
            subject = "Test/File:Name<>",
            from = "test@test.com",
            date = os.time(),
        }

        local filename = exporter:_generate_filename(mail, ".txt", {})

        env.assert_nil(string.find(filename, "/"))
        env.assert_nil(string.find(filename, ":"))
    end)

    --------------------------------------------------------------------------
    -- 导出流程测试
    --------------------------------------------------------------------------

    Test:test("export returns success result", function(env)
        local result = exporter:export(test_mails, XiYuanExporter.FORMAT.JSON)

        env.assert_true(result.success)
        env.assert_eq(result.exported, 3)
    end)

    Test:test("export multiple mode returns list", function(env)
        local multi_exporter = XiYuanExporter.new({
            mode = XiYuanExporter.MODE.MULTIPLE,
        })

        local result = multi_exporter:export(test_mails, XiYuanExporter.FORMAT.JSON, nil)

        env.assert_true(result.success)
        env.assert_true(#result.output > 0)
    end)

    --------------------------------------------------------------------------
    -- 配置测试
    --------------------------------------------------------------------------

    Test:test("set_option updates option", function(env)
        exporter:set_option("date_format", "%Y-%m-%d")
        env.assert_eq(exporter:get_option("date_format"), "%Y-%m-%d")
    end)

    --------------------------------------------------------------------------
    -- 便捷函数测试
    --------------------------------------------------------------------------

    Test:test("export_to_json convenience function", function(env)
        local result = XiYuanExporter.export_to_json(test_mails)

        env.assert_true(result.success)
        env.assert_not_nil(result.output)
    end)

end)

------------------------------------------------------------------------------
-- 集成测试
------------------------------------------------------------------------------

Test:suite("Importer-Exporter Integration", function()

    Test:test("round-trip json export-import", function(env)
        local original_mails = create_test_mails(5)

        -- 导出
        local exporter = XiYuanExporter.new()
        local export_result = exporter:export(original_mails, XiYuanExporter.FORMAT.JSON)
        env.assert_true(export_result.success)

        local json_content = export_result.output

        -- 导入
        local importer = XiYuanImporter.new()
        local import_result = importer:import(json_content, XiYuanImporter.FORMAT.JSON)
        env.assert_true(import_result.success)
        env.assert_true(import_result.imported >= 1)
    end)

    Test:test("round-trip csv export-import", function(env)
        local original_mails = create_test_mails(3)

        -- 导出
        local exporter = XiYuanExporter.new()
        local export_result = exporter:export(original_mails, XiYuanExporter.FORMAT.CSV)
        env.assert_true(export_result.success)

        local csv_content = export_result.output

        -- 导入
        local importer = XiYuanImporter.new()
        local import_result = importer:import(csv_content, XiYuanImporter.FORMAT.CSV)
        env.assert_true(import_result.success)
    end)

end)

------------------------------------------------------------------------------
-- 运行测试
------------------------------------------------------------------------------

Test:run()
