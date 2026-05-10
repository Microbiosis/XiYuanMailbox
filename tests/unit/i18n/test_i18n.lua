--[[
test_i18n.lua - 国际化模块测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanI18n = require("xiyan.i18n.XiYuanI18n")
local XiYuanLocale = require("xiyan.i18n.XiYuanLocale")

--=========================================================================
-- XiYuanI18n 测试
--=========================================================================

Test:suite("XiYuanI18n", function()

    ------------------------------------------------------------------------------
    -- 构造函数测试
    ------------------------------------------------------------------------------

    Test:test("new with default options", function(env)
        local i18n = XiYuanI18n.new()
        env.assert_not_nil(i18n)
        -- 默认语言取决于系统 locale，验证是否为已知支持的语言
        local lang = i18n:get_language()
        env.assert_true(
            lang == "zh_CN" or lang == "en_US",
            "expected zh_CN or en_US, got " .. lang
        )
    end)

    Test:test("new with custom options", function(env)
        local i18n = XiYuanI18n.new({
            default_lang = "en_US",
            auto_detect = false,
        })
        env.assert_not_nil(i18n)
        env.assert_eq(i18n:get_language(), "en_US")
    end)

    ------------------------------------------------------------------------------
    -- 翻译测试
    ------------------------------------------------------------------------------

    Test:test("translate zh_CN", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("zh_CN")
        local result = i18n:translate("app_name")
        env.assert_eq(result, "汐源邮箱")
    end)

    Test:test("translate en_US", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("en_US")
        local result = i18n:translate("app_name")
        env.assert_eq(result, "XiYuan Mailbox")
    end)

    Test:test("translate unknown key returns key", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("en_US")
        local result = i18n:translate("unknown_key_xyz")
        env.assert_eq(result, "unknown_key_xyz")
    end)

    Test:test("translate with parameters", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("zh_CN")
        local result = i18n:translate("time.minutes_ago.0", { n = 5 })
        env.assert_eq(result, "5 分钟前")
    end)

    Test:test("translate fallback to en_US", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false, fallback_lang = "en_US" })
        i18n:set_language("zh_CN")
        local result = i18n:translate("unknown_key_xyz")
        -- unknown key returns key itself
        env.assert_eq(result, "unknown_key_xyz")
    end)

    ------------------------------------------------------------------------------
    -- 复数翻译测试
    ------------------------------------------------------------------------------

    Test:test("translate_plural singular in en_US", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("en_US")
        local result = i18n:translate_plural("mail.count", 1)
        env.assert_eq(result, "1 mail")
    end)

    Test:test("translate_plural plural in en_US", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("en_US")
        local result = i18n:translate_plural("mail.count", 5)
        env.assert_eq(result, "5 mails")
    end)

    Test:test("translate_plural in zh_CN", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("zh_CN")
        local result = i18n:translate_plural("mail.count", 5)
        env.assert_eq(result, "5 封邮件")
    end)

    ------------------------------------------------------------------------------
    -- 数字格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_number default", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_number(1234567.89)
        env.assert_eq(result, "1,234,567.89")
    end)

    Test:test("format_number with decimals", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_number(1234.567, { decimals = 2 })
        env.assert_eq(result, "1,234.57")
    end)

    Test:test("format_number negative", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_number(-1234.56)
        env.assert_eq(result, "-1,234.56")
    end)

    Test:test("format_number zero", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_number(0)
        env.assert_eq(result, "0.00")
    end)

    ------------------------------------------------------------------------------
    -- 货币格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_currency CNY", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_currency(1234.56, "CNY")
        env.assert_eq(result, "¥1,234.56")
    end)

    Test:test("format_currency USD", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_currency(1234.56, "USD")
        env.assert_eq(result, "$1,234.56")
    end)

    Test:test("format_currency EUR", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_currency(1234.56, "EUR")
        env.assert_eq(result, "€1,234.56")
    end)

    ------------------------------------------------------------------------------
    -- 百分比格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_percent 0-1", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_percent(0.5)
        env.assert_eq(result, "50.0%")
    end)

    Test:test("format_percent custom decimals", function(env)
        local i18n = XiYuanI18n.new()
        local result = i18n:format_percent(0.333, { decimals = 2 })
        env.assert_eq(result, "33.30%")
    end)

    ------------------------------------------------------------------------------
    -- 日期格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_date zh_CN", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("zh_CN")
        local ts = os.time({ year = 2024, month = 3, day = 15, hour = 12, min = 30, sec = 0 })
        local result = i18n:format_date(ts, "%Y-%m-%d")
        env.assert_eq(result, "2024-03-15")
    end)

    Test:test("format_date en_US", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("en_US")
        local ts = os.time({ year = 2024, month = 3, day = 15 })
        local result = i18n:format_date(ts, "%b %d, %Y")
        env.assert_eq(result, "Mar 15, 2024")
    end)

    ------------------------------------------------------------------------------
    -- 自定义翻译测试
    ------------------------------------------------------------------------------

    Test:test("add_translations", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:add_translations("en_US", {
            custom_key = "Custom Translation",
        })
        local result = i18n:translate("custom_key", nil, "en_US")
        env.assert_eq(result, "Custom Translation")
    end)

    Test:test("merge_translations", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:add_translations("en_US", {
            key1 = "Value 1",
        })
        i18n:add_translations("en_US", {
            key2 = "Value 2",
        })
        local r1 = i18n:translate("key1", nil, "en_US")
        local r2 = i18n:translate("key2", nil, "en_US")
        env.assert_eq(r1, "Value 1")
        env.assert_eq(r2, "Value 2")
    end)

    ------------------------------------------------------------------------------
    -- 语言支持测试
    ------------------------------------------------------------------------------

    Test:test("is_language_supported true", function(env)
        local i18n = XiYuanI18n.new()
        env.assert_true(i18n:is_language_supported("zh_CN"))
        env.assert_true(i18n:is_language_supported("en_US"))
        env.assert_true(i18n:is_language_supported("ja_JP"))
    end)

    Test:test("is_language_supported false", function(env)
        local i18n = XiYuanI18n.new()
        env.assert_false(i18n:is_language_supported("xx_XX"))
        env.assert_false(i18n:is_language_supported("invalid"))
    end)

    Test:test("list_languages", function(env)
        local i18n = XiYuanI18n.new()
        local langs = i18n:list_languages()
        env.assert_true(#langs > 0)
    end)

    Test:test("get_language_name", function(env)
        local i18n = XiYuanI18n.new({ auto_detect = false })
        i18n:set_language("zh_CN")
        local name = i18n:get_language_name()
        env.assert_eq(name, "简体中文")
    end)

end)

--=========================================================================
-- XiYuanLocale 测试
--=========================================================================

Test:suite("XiYuanLocale", function()

    ------------------------------------------------------------------------------
    -- 构造函数测试
    ------------------------------------------------------------------------------

    Test:test("new default", function(env)
        local locale = XiYuanLocale.new()
        env.assert_not_nil(locale)
        env.assert_eq(locale:get_region(), "US")
    end)

    Test:test("from_lang zh_CN", function(env)
        local locale = XiYuanLocale.from_lang("zh_CN")
        env.assert_not_nil(locale)
        env.assert_eq(locale:get_region(), "CN")
    end)

    Test:test("from_region JP", function(env)
        local locale = XiYuanLocale.from_region("JP")
        env.assert_not_nil(locale)
        env.assert_eq(locale:get_region(), "JP")
    end)

    ------------------------------------------------------------------------------
    -- 数字格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_number US locale", function(env)
        local locale = XiYuanLocale.from_region("US")
        local result = locale:format_number(1234567.89)
        env.assert_eq(result, "1,234,567.89")
    end)

    Test:test("format_number DE locale", function(env)
        local locale = XiYuanLocale.from_region("DE")
        local result = locale:format_number(1234567.89)
        env.assert_eq(result, "1.234.567,89")
    end)

    Test:test("format_number FR locale", function(env)
        local locale = XiYuanLocale.from_region("FR")
        local result = locale:format_number(1234567.89)
        env.assert_eq(result, "1 234 567,89")
    end)

    Test:test("format_integer", function(env)
        local locale = XiYuanLocale.from_region("US")
        local result = locale:format_integer(1234567)
        env.assert_not_nil(result)
    end)

    ------------------------------------------------------------------------------
    -- 数字解析测试
    ------------------------------------------------------------------------------

    Test:test("parse_number US format", function(env)
        local locale = XiYuanLocale.from_region("US")
        local result = locale:parse_number("1,234,567.89")
        env.assert_eq(result, 1234567.89)
    end)

    Test:test("parse_number DE format", function(env)
        local locale = XiYuanLocale.from_region("DE")
        local result = locale:parse_number("1.234.567,89")
        env.assert_eq(result, 1234567.89)
    end)

    Test:test("parse_number invalid", function(env)
        local locale = XiYuanLocale.from_region("US")
        local result = locale:parse_number("invalid")
        env.assert_nil(result)
    end)

    ------------------------------------------------------------------------------
    -- 货币格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_currency CNY", function(env)
        local locale = XiYuanLocale.from_region("CN")
        local result = locale:format_currency(1234.56)
        env.assert_eq(result, "¥1,234.56")
    end)

    Test:test("format_currency USD", function(env)
        local locale = XiYuanLocale.from_region("US")
        local result = locale:format_currency(1234.56)
        env.assert_eq(result, "$1,234.56")
    end)

    Test:test("format_currency EUR (DE)", function(env)
        local locale = XiYuanLocale.from_region("DE")
        local result = locale:format_currency(1234.56)
        env.assert_eq(result, "1.234,56 €")
    end)

    Test:test("format_currency with code", function(env)
        local locale = XiYuanLocale.from_region("CN")
        local result = locale:format_currency(1234.56, { show_code = true })
        env.assert_eq(result, "¥1,234.56 CNY")
    end)

    ------------------------------------------------------------------------------
    -- 日期格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_date US", function(env)
        local locale = XiYuanLocale.from_region("US")
        local ts = os.time({ year = 2024, month = 3, day = 15 })
        local result = locale:format_date(ts)
        env.assert_eq(result, "03/15/2024")
    end)

    Test:test("format_date CN", function(env)
        local locale = XiYuanLocale.from_region("CN")
        local ts = os.time({ year = 2024, month = 3, day = 15 })
        local result = locale:format_date(ts)
        env.assert_eq(result, "2024年03月15日")
    end)

    Test:test("format_date DE", function(env)
        local locale = XiYuanLocale.from_region("DE")
        local ts = os.time({ year = 2024, month = 3, day = 15 })
        local result = locale:format_date(ts)
        env.assert_eq(result, "15.03.2024")
    end)

    Test:test("format_date custom format", function(env)
        local locale = XiYuanLocale.from_region("US")
        local ts = os.time({ year = 2024, month = 3, day = 15 })
        local result = locale:format_date(ts, "%B %d, %Y")
        env.assert_eq(result, "March 15, 2024")
    end)

    ------------------------------------------------------------------------------
    -- 时间格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_time 24h", function(env)
        local locale = XiYuanLocale.from_region("CN")
        local ts = os.time({ year = 2024, month = 3, day = 15, hour = 14, min = 30, sec = 45 })
        local result = locale:format_time(ts)
        env.assert_eq(result, "14:30:45")
    end)

    Test:test("format_time 12h", function(env)
        local locale = XiYuanLocale.from_region("US")
        local ts = os.time({ year = 2024, month = 3, day = 15, hour = 14, min = 30, sec = 45 })
        local result = locale:format_time(ts)
        env.assert_eq(result, "02:30 PM")
    end)

    ------------------------------------------------------------------------------
    -- 字节格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_bytes IEC", function(env)
        local locale = XiYuanLocale.new()
        local result = locale:format_bytes(1024)
        env.assert_eq(result, "1.00 KiB")
    end)

    Test:test("format_bytes MB", function(env)
        local locale = XiYuanLocale.new()
        local result = locale:format_bytes(1024 * 1024)
        env.assert_eq(result, "1.00 MiB")
    end)

    Test:test("format_bytes GB", function(env)
        local locale = XiYuanLocale.new()
        local result = locale:format_bytes(1024 * 1024 * 1024)
        env.assert_eq(result, "1.00 GiB")
    end)

    Test:test("format_bytes SI", function(env)
        local locale = XiYuanLocale.new()
        local result = locale:format_bytes(1000, "si")
        env.assert_eq(result, "1.00 KB")
    end)

    Test:test("format_bytes B", function(env)
        local locale = XiYuanLocale.new()
        local result = locale:format_bytes(500)
        env.assert_eq(result, "500 B")
    end)

    ------------------------------------------------------------------------------
    -- 电话号码格式化测试
    ------------------------------------------------------------------------------

    Test:test("format_phone US", function(env)
        local locale = XiYuanLocale.from_region("US")
        local result = locale:format_phone("5551234567")
        env.assert_eq(result, "(555) 123-4567")
    end)

    Test:test("format_phone CN", function(env)
        local locale = XiYuanLocale.from_region("CN")
        local result = locale:format_phone("13812345678")
        env.assert_eq(result, "138 1234 5678")
    end)

    ------------------------------------------------------------------------------
    -- 姓名格式化测试
    ------------------------------------------------------------------------------

    Test:test("parse_name full", function(env)
        local locale = XiYuanLocale.new()
        local result = locale:parse_name("John Smith")
        env.assert_eq(result.family_name, "Smith")
        env.assert_eq(result.given_name, "John")
    end)

    Test:test("parse_name single", function(env)
        local locale = XiYuanLocale.new()
        local result = locale:parse_name("John")
        env.assert_eq(result.given_name, "John")
    end)

    Test:test("parse_name empty", function(env)
        local locale = XiYuanLocale.new()
        local result = locale:parse_name("")
        env.assert_eq(result.given_name, "")
        env.assert_eq(result.family_name, "")
    end)

end)

-- 运行测试
Test:run()

return Test
