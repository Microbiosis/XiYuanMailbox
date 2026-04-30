--[[
test_strings.lua - XiYuanStrings 单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Strings = require("xiyan.core.XiYuanStrings")

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanStrings", function()

   ------------------------------------------------------------------------------
    -- 基础操作测试
    ------------------------------------------------------------------------------

    Test:test("is_empty", function(env)
        env.assert_true(Strings.is_empty(""))
        env.assert_true(Strings.is_empty(nil))
        env.assert_false(Strings.is_empty("hello"))
        env.assert_false(Strings.is_empty(" "))
    end)

    Test:test("is_blank", function(env)
        env.assert_true(Strings.is_blank(""))
        env.assert_true(Strings.is_blank(nil))
        env.assert_true(Strings.is_blank("   "))
        env.assert_true(Strings.is_blank("\t\n"))
        env.assert_false(Strings.is_blank("hello"))
    end)

    Test:test("trim", function(env)
        env.assert_eq(Strings.trim("  hello  "), "hello")
        env.assert_eq(Strings.trim("\thello\n"), "hello")
        env.assert_eq(Strings.trim("hello"), "hello")
        env.assert_eq(Strings.trim(""), "")
    end)

    Test:test("ltrim", function(env)
        env.assert_eq(Strings.ltrim("  hello"), "hello")
        env.assert_eq(Strings.ltrim("\thello"), "hello")
    end)

    Test:test("rtrim", function(env)
        env.assert_eq(Strings.rtrim("hello  "), "hello")
        env.assert_eq(Strings.rtrim("hello\t\n"), "hello")
    end)

    ------------------------------------------------------------------------------
    -- 大小写转换测试
    ------------------------------------------------------------------------------

    Test:test("lower", function(env)
        env.assert_eq(Strings.lower("Hello World"), "hello world")
        env.assert_eq(Strings.lower("HELLO"), "hello")
        env.assert_eq(Strings.lower("123ABC"), "123abc")
    end)

    Test:test("upper", function(env)
        env.assert_eq(Strings.upper("Hello World"), "HELLO WORLD")
        env.assert_eq(Strings.upper("hello"), "HELLO")
        env.assert_eq(Strings.upper("123abc"), "123ABC")
    end)

    Test:test("capitalize", function(env)
        env.assert_eq(Strings.capitalize("hello world"), "Hello world")
        env.assert_eq(Strings.capitalize("HELLO"), "Hello")
        env.assert_eq(Strings.capitalize("123abc"), "123abc")
    end)

    Test:test("camel_case", function(env)
        env.assert_eq(Strings.camel_case("hello_world"), "helloWorld")
        env.assert_eq(Strings.camel_case("hello-world"), "helloWorld")
        env.assert_eq(Strings.camel_case("Hello World"), "helloWorld")
    end)

    Test:test("snake_case", function(env)
        env.assert_eq(Strings.snake_case("helloWorld"), "hello_world")
        env.assert_eq(Strings.snake_case("HelloWorld"), "hello_world")
        env.assert_eq(Strings.snake_case("hello-world"), "hello_world")
    end)

    Test:test("kebab_case", function(env)
        env.assert_eq(Strings.kebab_case("helloWorld"), "hello-world")
        env.assert_eq(Strings.kebab_case("hello_world"), "hello-world")
        env.assert_eq(Strings.kebab_case("HelloWorld"), "hello-world")
    end)

    ------------------------------------------------------------------------------
    -- 字符串分割测试
    ------------------------------------------------------------------------------

    Test:test("split", function(env)
        local result = Strings.split("a,b,c", ",")
        env.assert_eq(#result, 3)
        env.assert_eq(result[1], "a")
        env.assert_eq(result[2], "b")
        env.assert_eq(result[3], "c")
    end)

    Test:test("split with limit", function(env)
        local result = Strings.split("a,b,c,d", ",", 2)
        env.assert_eq(#result, 2)
        env.assert_eq(result[1], "a")
        env.assert_eq(result[2], "b,c,d")
    end)

    Test:test("join", function(env)
        env.assert_eq(Strings.join({ "a", "b", "c" }, ","), "a,b,c")
        env.assert_eq(Strings.join({ "a", "b", "c" }, "-"), "a-b-c")
        env.assert_eq(Strings.join({ "a" }, ","), "a")
    end)

    Test:test("repeat_str", function(env)
        env.assert_eq(Strings.repeat_str("a", 3), "aaa")
        env.assert_eq(Strings.repeat_str("ab", 2), "abab")
        env.assert_eq(Strings.repeat_str("a", 0), "")
        env.assert_eq(Strings.repeat_str("", 3), "")
    end)

    Test:test("reverse", function(env)
        env.assert_eq(Strings.reverse("hello"), "olleh")
        env.assert_eq(Strings.reverse("a"), "a")
        env.assert_eq(Strings.reverse(""), "")
    end)

    ------------------------------------------------------------------------------
    -- 子字符串操作测试
    ------------------------------------------------------------------------------

    Test:test("substr", function(env)
        env.assert_eq(Strings.substr("hello world", 1, 5), "hello")
        env.assert_eq(Strings.substr("hello world", 7, 5), "world")
        env.assert_eq(Strings.substr("hello", 3), "llo")
    end)

    Test:test("left", function(env)
        env.assert_eq(Strings.left("hello", 3), "hel")
        env.assert_eq(Strings.left("hello", 10), "hello")
    end)

    Test:test("right", function(env)
        env.assert_eq(Strings.right("hello", 3), "llo")
        env.assert_eq(Strings.right("hello", 10), "hello")
    end)

    Test:test("truncate", function(env)
        env.assert_eq(Strings.truncate("hello world", 8), "hello...")
        env.assert_eq(Strings.truncate("hello", 10), "hello")
        env.assert_eq(Strings.truncate("hello world", 5, "~~"), "hello~~")
    end)

    Test:test("pad_left", function(env)
        env.assert_eq(Strings.pad_left("hello", 10), "     hello")
        env.assert_eq(Strings.pad_left("hello", 10, "0"), "00000hello")
        env.assert_eq(Strings.pad_left("hello", 3), "hello")
    end)

    Test:test("pad_right", function(env)
        env.assert_eq(Strings.pad_right("hello", 10), "hello     ")
        env.assert_eq(Strings.pad_right("hello", 10, "0"), "hello00000")
        env.assert_eq(Strings.pad_right("hello", 3), "hello")
    end)

    ------------------------------------------------------------------------------
    -- 查找与替换测试
    ------------------------------------------------------------------------------

    Test:test("contains", function(env)
        env.assert_true(Strings.contains("hello world", "world"))
        env.assert_false(Strings.contains("hello world", "foo"))
        env.assert_true(Strings.contains("hello", ""))
    end)

    Test:test("starts_with", function(env)
        env.assert_true(Strings.starts_with("hello", "hel"))
        env.assert_false(Strings.starts_with("hello", "ello"))
        env.assert_true(Strings.starts_with("hello", ""))
    end)

    Test:test("ends_with", function(env)
        env.assert_true(Strings.ends_with("hello", "llo"))
        env.assert_false(Strings.ends_with("hello", "hel"))
        env.assert_true(Strings.ends_with("hello", ""))
    end)

    Test:test("index_of", function(env)
        env.assert_eq(Strings.index_of("hello world", "world"), 7)
        env.assert_eq(Strings.index_of("hello world", "foo"), -1)
    end)

    Test:test("last_index_of", function(env)
        env.assert_eq(Strings.last_index_of("hello world world", "world"), 13)
        env.assert_eq(Strings.last_index_of("hello", "x"), -1)
    end)

    Test:test("replace", function(env)
        env.assert_eq(Strings.replace("hello world", "world", "lua"), "hello lua")
        env.assert_eq(Strings.replace("hello", "x", "y"), "hello")
    end)

    Test:test("replace_all", function(env)
        env.assert_eq(Strings.replace_all("hello world world", "world", "lua"), "hello lua lua")
        env.assert_eq(Strings.replace_all("aaaa", "a", "b"), "bbbb")
    end)

    ------------------------------------------------------------------------------
    -- 格式化测试
    ------------------------------------------------------------------------------

    Test:test("format", function(env)
        env.assert_eq(Strings.format("hello %s", "world"), "hello world")
        env.assert_eq(Strings.format("%s %d %.2f", "test", 42, 3.14), "test 42 3.14")
    end)

    Test:test("template", function(env)
        local tmpl = "Hello ${name}, you have ${count} messages"
        local result = Strings.template(tmpl, { name = "Alice", count = 5 })
        env.assert_eq(result, "Hello Alice, you have 5 messages")
    end)

    Test:test("interpolate", function(env)
        local tmpl = "User: $name, Age: $age"
        local result = Strings.interpolate(tmpl, { name = "Bob", age = 30 })
        env.assert_eq(result, "User: Bob, Age: 30")
    end)

    ------------------------------------------------------------------------------
    -- 字符操作测试
    ------------------------------------------------------------------------------

    Test:test("char_count", function(env)
        env.assert_eq(Strings.char_count("hello"), 5)
        env.assert_eq(Strings.char_count("你好"), 2)
        env.assert_eq(Strings.char_count(""), 0)
    end)

    Test:test("count", function(env)
        env.assert_eq(Strings.count("hello world", "l"), 3)
        env.assert_eq(Strings.count("hello", "x"), 0)
    end)

    Test:test("char_type", function(env)
        env.assert_eq(Strings.char_type("a"), "lower")
        env.assert_eq(Strings.char_type("A"), "upper")
        env.assert_eq(Strings.char_type("1"), "digit")
        env.assert_eq(Strings.char_type(" "), "space")
    end)

    Test:test("escape_pattern", function(env)
        env.assert_eq(Strings.escape_pattern("hello.world*"), "hello%.world%*")
        env.assert_eq(Strings.escape_pattern("a+b?c"), "a%+b%?c")
    end)

    Test:test("escape_lua", function(env)
        env.assert_eq(Strings.escape_lua("hello"), "hello")
        env.assert_eq(Strings.escape_lua('"hello"'), '"\\"hello\\""')
    end)

    ------------------------------------------------------------------------------
    -- 网络相关测试
    ------------------------------------------------------------------------------

    Test:test("url_encode", function(env)
        env.assert_eq(Strings.url_encode("hello world"), "hello+world")
        env.assert_eq(Strings.url_encode("a=b&c=d"), "a%3Db%26c%3Dd")
    end)

    Test:test("url_decode", function(env)
        env.assert_eq(Strings.url_decode("hello+world"), "hello world")
        env.assert_eq(Strings.url_decode("a%3Db%26c%3Dd"), "a=b&c=d")
    end)

    Test:test("base64_encode", function(env)
        env.assert_eq(Strings.base64_encode("hello"), "aGVsbG8=")
        env.assert_eq(Strings.base64_encode(""), "")
    end)

    Test:test("base64_decode", function(env)
        env.assert_eq(Strings.base64_decode("aGVsbG8="), "hello")
        env.assert_eq(Strings.base64_decode(""), "")
    end)

    ------------------------------------------------------------------------------
    -- HTML/XML 处理测试
    ------------------------------------------------------------------------------

    Test:test("html_escape", function(env)
        env.assert_eq(Strings.html_escape("<div>"), "&lt;div&gt;")
        env.assert_eq(Strings.html_escape("a & b"), "a &amp; b")
        env.assert_eq(Strings.html_escape('"quoted"'), "&quot;quoted&quot;")
    end)

    Test:test("html_unescape", function(env)
        env.assert_eq(Strings.html_unescape("&lt;div&gt;"), "<div>")
        env.assert_eq(Strings.html_unescape("a &amp; b"), "a & b")
    end)

    Test:test("strip_tags", function(env)
        env.assert_eq(Strings.strip_tags("<p>hello</p>"), "hello")
        env.assert_eq(Strings.strip_tags("<b>bold</b> and <i>italic</i>"), "bold and italic")
    end)

    ------------------------------------------------------------------------------
    -- 邮件相关测试
    ------------------------------------------------------------------------------

    Test:test("is_valid_email", function(env)
        env.assert_true(Strings.is_valid_email("user@example.com"))
        env.assert_true(Strings.is_valid_email("user.name@example.com"))
        env.assert_true(Strings.is_valid_email("user+tag@example.com"))
        env.assert_false(Strings.is_valid_email("invalid"))
        env.assert_false(Strings.is_valid_email("user@"))
        env.assert_false(Strings.is_valid_email("@example.com"))
    end)

    Test:test("extract_email_domain", function(env)
        env.assert_eq(Strings.extract_email_domain("user@example.com"), "example.com")
        env.assert_eq(Strings.extract_email_domain("user@mail.example.com"), "mail.example.com")
    end)

    Test:test("mask_email", function(env)
        env.assert_eq(Strings.mask_email("user@example.com"), "u***r@example.com")
        env.assert_eq(Strings.mask_email("ab@example.com"), "a*****@example.com")
    end)

    Test:test("extract_display_name", function(env)
        env.assert_eq(Strings.extract_display_name('"John Doe" <john@example.com>'), "John Doe")
        env.assert_eq(Strings.extract_display_name("john@example.com"), "")
    end)

    ------------------------------------------------------------------------------
    -- 杂项测试
    ------------------------------------------------------------------------------

    Test:test("random", function(env)
        local s1 = Strings.random(10)
        local s2 = Strings.random(10)
        env.assert_eq(#s1, 10)
        env.assert_eq(#s2, 10)
        env.assert_true(s1 ~= s2)  -- 大概率不同
    end)

    Test:test("to_boolean", function(env)
        env.assert_true(Strings.to_boolean("true"))
        env.assert_true(Strings.to_boolean("yes"))
        env.assert_true(Strings.to_boolean("1"))
        env.assert_false(Strings.to_boolean("false"))
        env.assert_false(Strings.to_boolean("no"))
        env.assert_false(Strings.to_boolean("0"))
    end)

    Test:test("uuid", function(env)
        local uuid = Strings.uuid()
        env.assert_eq(#uuid, 36)
        -- 检查格式 xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
        env.assert_true(uuid:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil)
    end)

end)
