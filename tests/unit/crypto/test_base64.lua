--[[
test_base64.lua - XiYuanBase64 单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Base64 = require("xiyan.crypto.XiYuanBase64")

------------------------------------------------------------------------------
-- 测试数据
------------------------------------------------------------------------------

local TEST_CASES = {
    { input = "", expected = "" },
    { input = "f", expected = "Zg==" },
    { input = "fo", expected = "Zm8=" },
    { input = "foo", expected = "Zm9v" },
    { input = "foob", expected = "Zm9vYg==" },
    { input = "fooba", expected = "Zm9vYmE=" },
    { input = "foobar", expected = "Zm9vYmFy" },
    { input = "Hello, World!", expected = "SGVsbG8sIFdvcmxkIQ==" },
}

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanBase64", function()

    ------------------------------------------------------------------------------
    -- 标准 Base64 测试
    ------------------------------------------------------------------------------

    Test:test("encode standard", function(env)
        for _, tc in ipairs(TEST_CASES) do
            local encoded = Base64.encode(tc.input)
            env.assert_eq(encoded, tc.expected,
                string.format("encode '%s' failed", tc.input))
        end
    end)

    Test:test("decode standard", function(env)
        for _, tc in ipairs(TEST_CASES) do
            local decoded = Base64.decode(tc.expected)
            env.assert_eq(decoded, tc.input,
                string.format("decode '%s' failed", tc.expected))
        end
    end)

    Test:test("encode/decode roundtrip", function(env)
        local original = "Hello, XiYuan Mailbox! 汐源邮箱"
        local encoded = Base64.encode(original)
        local decoded = Base64.decode(encoded)
        env.assert_eq(decoded, original)
    end)

    Test:test("decode invalid input", function(env)
        -- 无效字符应被跳过
        local decoded = Base64.decode("SGVsbG8!")
        env.assert_true(decoded ~= nil)
    end)

    ------------------------------------------------------------------------------
    -- Base64URL 测试
    ------------------------------------------------------------------------------

    Test:test("url_encode", function(env)
        -- Base64URL 使用 - 和 _ 替代 + 和 /
        local encoded = Base64.url_encode("Hello+World/Base64")
        env.assert_true(encoded:find("+") == nil)
        env.assert_true(encoded:find("/") == nil)
    end)

    Test:test("url_decode", function(env)
        local original = "Hello+World/Base64"
        local encoded = Base64.url_encode(original)
        local decoded = Base64.url_decode(encoded)
        env.assert_eq(decoded, original)
    end)

    Test:test("url_encode/decode roundtrip", function(env)
        local original = "test/path+query=value"
        local encoded = Base64.url_encode(original)
        local decoded = Base64.url_decode(encoded)
        env.assert_eq(decoded, original)
    end)

    ------------------------------------------------------------------------------
    -- Base32 测试
    ------------------------------------------------------------------------------

    Test:test("encode32", function(env)
        local encoded = Base64.encode32("Hello")
        env.assert_true(encoded ~= nil)
        env.assert_true(#encoded > 0)
    end)

    Test:test("decode32", function(env)
        local original = "JBSWY3DPEDQ"
        local decoded = Base64.decode32(original)
        env.assert_true(decoded ~= nil)
    end)

    Test:test("encode32/decode32 roundtrip", function(env)
        local original = "Test"
        local encoded = Base64.encode32(original)
        local decoded = Base64.decode32(encoded)
        -- 移除可能的空字符
        decoded = decoded:gsub("%z+$", "")
        env.assert_eq(decoded, original)
    end)

    ------------------------------------------------------------------------------
    -- Base16 (Hex) 测试
    ------------------------------------------------------------------------------

    Test:test("encode16", function(env)
        env.assert_eq(Base64.encode16("Hello"), "48656c6c6f")
        env.assert_eq(Base64.encode16(""), "")
    end)

    Test:test("decode16", function(env)
        env.assert_eq(Base64.decode16("48656c6c6f"), "Hello")
        env.assert_eq(Base64.decode16(""), "")
    end)

    Test:test("encode16/decode16 roundtrip", function(env)
        local original = "foobar"
        local encoded = Base64.encode16(original)
        local decoded = Base64.decode16(encoded)
        env.assert_eq(decoded, original)
    end)

    Test:test("decode16 lowercase", function(env)
        env.assert_eq(Base64.decode16("68656c6c6f"), "hello")
    end)

    ------------------------------------------------------------------------------
    -- 工具方法测试
    ------------------------------------------------------------------------------

    Test:test("detect", function(env)
        -- 检测标准 Base64
        env.assert_eq(Base64.detect("SGVsbG8="), "base64")
        -- 检测 Base64URL (包含下划线 _)
        env.assert_eq(Base64.detect("SGVsbG8_"), "base64url")
        -- 检测 Base32
        env.assert_eq(Base64.detect("JBSWY3DPEDQ===="), "base32")
        -- 检测 Base16
        env.assert_eq(Base64.detect("48656c6c6f"), "base16")
    end)

    Test:test("is_valid_b64", function(env)
        env.assert_true(Base64.is_valid_b64("SGVsbG8="))
        env.assert_true(Base64.is_valid_b64("SGVsbG8"))
        env.assert_false(Base64.is_valid_b64("SGVsbG8!"))
    end)

    Test:test("encoded_size", function(env)
        -- 3 字节 -> 4 字符
        env.assert_eq(Base64.encoded_size(3), 4)
        -- 1 字节 -> 4 字符 (填充)
        env.assert_eq(Base64.encoded_size(1), 4)
        -- 0 字节 -> 0 字符
        env.assert_eq(Base64.encoded_size(0), 0)
    end)

    Test:test("decoded_size", function(env)
        -- 4 字符 -> 3 字节
        env.assert_eq(Base64.decoded_size(4), 3)
        -- 5 字符 -> 3 字节 (截断)
        env.assert_eq(Base64.decoded_size(5), 3)
        -- 2 字符 -> 1 字节 (截断)
        env.assert_eq(Base64.decoded_size(2), 1)
    end)

    ------------------------------------------------------------------------------
    -- 大数据测试
    ------------------------------------------------------------------------------

    Test:test("large data encoding", function(env)
        -- 生成大字符串
        local large = string.rep("A", 10000)
        local encoded = Base64.encode(large)
        local decoded = Base64.decode(encoded)
        env.assert_eq(decoded, large)
    end)

    ------------------------------------------------------------------------------
    -- 边界情况测试
    ------------------------------------------------------------------------------

    Test:test("empty string", function(env)
        env.assert_eq(Base64.encode(""), "")
        env.assert_eq(Base64.decode(""), "")
    end)

    Test:test("single character", function(env)
        env.assert_eq(Base64.encode("a"), "YQ==")
        env.assert_eq(Base64.decode("YQ=="), "a")
    end)

    Test:test("binary data", function(env)
        -- 包含 null 字节的二进制数据
        local binary = "a\0b\0c"
        local encoded = Base64.encode(binary)
        local decoded = Base64.decode(encoded)
        env.assert_eq(decoded, binary)
    end)

end)

Test:run()
return Test
