--[[
test_compare_values.lua - compare_values 单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanFilter = require("xiyan.service.XiYuanFilter")

local cv = XiYuanFilter.compare_values

--=========================================================================
-- XiYuanFilter.compare_values 测试
--=========================================================================

Test:suite("XiYuanFilter.compare_values", function()

    --------------------------------------------------------------------------
    -- equals
    --------------------------------------------------------------------------

    Test:test("equals: exact match", function(env)
        env.assert_true(cv("hello", "equals", "hello"))
    end)

    Test:test("equals: case insensitive", function(env)
        env.assert_true(cv("Hello", "equals", "hello"))
    end)

    Test:test("equals: no match", function(env)
        env.assert_false(cv("hello", "equals", "world"))
    end)

    Test:test("equals: non-string types use ==", function(env)
        env.assert_true(cv(42, "equals", 42))
        env.assert_false(cv(42, "equals", 43))
        env.assert_true(cv(nil, "equals", nil))
        env.assert_false(cv(nil, "equals", 0))
    end)

    Test:test("equals: email angle bracket match", function(env)
        env.assert_true(cv("张三 <boss@company.com>", "equals", "boss@company.com"))
    end)

    Test:test("equals: email domain match", function(env)
        env.assert_true(cv("user@company.com", "equals", "company.com"))
    end)

    Test:test("equals: email subdomain does not fuzzy match", function(env)
        env.assert_false(cv("user@sub.company.com", "equals", "company.com"))
    end)

    --------------------------------------------------------------------------
    -- not_equals
    --------------------------------------------------------------------------

    Test:test("not_equals: exact match returns false", function(env)
        env.assert_false(cv("hello", "not_equals", "hello"))
    end)

    Test:test("not_equals: no match returns true", function(env)
        env.assert_true(cv("hello", "not_equals", "world"))
    end)

    Test:test("not_equals: email angle bracket", function(env)
        env.assert_false(cv("张三 <boss@company.com>", "not_equals", "boss@company.com"))
    end)

    Test:test("not_equals: non-string types", function(env)
        env.assert_true(cv(42, "not_equals", 43))
        env.assert_false(cv(42, "not_equals", 42))
    end)

    --------------------------------------------------------------------------
    -- contains
    --------------------------------------------------------------------------

    Test:test("contains: substring found", function(env)
        env.assert_true(cv("hello world", "contains", "world"))
    end)

    Test:test("contains: case insensitive", function(env)
        env.assert_true(cv("Hello World", "contains", "world"))
    end)

    Test:test("contains: substring not found", function(env)
        env.assert_false(cv("hello", "contains", "world"))
    end)

    Test:test("contains: non-string value returns false", function(env)
        env.assert_false(cv(123, "contains", "1"))
    end)

    --------------------------------------------------------------------------
    -- not_contains
    --------------------------------------------------------------------------

    Test:test("not_contains: substring found returns false", function(env)
        env.assert_false(cv("hello world", "not_contains", "world"))
    end)

    Test:test("not_contains: substring not found returns true", function(env)
        env.assert_true(cv("hello", "not_contains", "world"))
    end)

    Test:test("not_contains: non-string value returns true", function(env)
        env.assert_true(cv(123, "not_contains", "1"))
    end)

    --------------------------------------------------------------------------
    -- starts_with
    --------------------------------------------------------------------------

    Test:test("starts_with: matching prefix", function(env)
        env.assert_true(cv("hello world", "starts_with", "hello"))
    end)

    Test:test("starts_with: case insensitive", function(env)
        env.assert_true(cv("Hello World", "starts_with", "hello"))
    end)

    Test:test("starts_with: non-matching prefix", function(env)
        env.assert_false(cv("hello", "starts_with", "world"))
    end)

    Test:test("starts_with: non-string returns false", function(env)
        env.assert_false(cv(123, "starts_with", "1"))
    end)

    --------------------------------------------------------------------------
    -- ends_with
    --------------------------------------------------------------------------

    Test:test("ends_with: matching suffix", function(env)
        env.assert_true(cv("hello world", "ends_with", "world"))
    end)

    Test:test("ends_with: case insensitive", function(env)
        env.assert_true(cv("Hello World", "ends_with", "world"))
    end)

    Test:test("ends_with: non-matching suffix", function(env)
        env.assert_false(cv("hello", "ends_with", "world"))
    end)

    --------------------------------------------------------------------------
    -- matches_regex
    --------------------------------------------------------------------------

    Test:test("matches_regex: pattern matches", function(env)
        env.assert_true(cv("hello123", "matches_regex", "%d+"))
    end)

    Test:test("matches_regex: pattern does not match", function(env)
        env.assert_false(cv("hello", "matches_regex", "%d+"))
    end)

    Test:test("matches_regex: invalid pattern returns false (pcall safety)", function(env)
        env.assert_false(cv("hello", "matches_regex", "[invalid"))
    end)

    --------------------------------------------------------------------------
    -- greater_than
    --------------------------------------------------------------------------

    Test:test("greater_than: true when greater", function(env)
        env.assert_true(cv("200", "greater_than", "100"))
    end)

    Test:test("greater_than: false when equal", function(env)
        env.assert_false(cv("100", "greater_than", "100"))
    end)

    Test:test("greater_than: false when less", function(env)
        env.assert_false(cv("50", "greater_than", "100"))
    end)

    Test:test("greater_than: nil when non-numeric", function(env)
        env.assert_false(cv("abc", "greater_than", "100"))
        env.assert_false(cv("100", "greater_than", "abc"))
    end)

    --------------------------------------------------------------------------
    -- less_than
    --------------------------------------------------------------------------

    Test:test("less_than: true when less", function(env)
        env.assert_true(cv("50", "less_than", "100"))
    end)

    Test:test("less_than: false when equal", function(env)
        env.assert_false(cv("100", "less_than", "100"))
    end)

    Test:test("less_than: false when greater", function(env)
        env.assert_false(cv("200", "less_than", "100"))
    end)

    --------------------------------------------------------------------------
    -- greater_equal
    --------------------------------------------------------------------------

    Test:test("greater_equal: true when greater", function(env)
        env.assert_true(cv("200", "greater_equal", "100"))
    end)

    Test:test("greater_equal: true when equal", function(env)
        env.assert_true(cv("100", "greater_equal", "100"))
    end)

    Test:test("greater_equal: false when less", function(env)
        env.assert_false(cv("50", "greater_equal", "100"))
    end)

    --------------------------------------------------------------------------
    -- less_equal
    --------------------------------------------------------------------------

    Test:test("less_equal: true when less", function(env)
        env.assert_true(cv("50", "less_equal", "100"))
    end)

    Test:test("less_equal: true when equal", function(env)
        env.assert_true(cv("100", "less_equal", "100"))
    end)

    Test:test("less_equal: false when greater", function(env)
        env.assert_false(cv("200", "less_equal", "100"))
    end)

    --------------------------------------------------------------------------
    -- between (inclusive)
    --------------------------------------------------------------------------

    Test:test("between: value within range", function(env)
        env.assert_true(cv("50", "between", {"10", "100"}))
    end)

    Test:test("between: value at lower bound (inclusive)", function(env)
        env.assert_true(cv("10", "between", {"10", "100"}))
    end)

    Test:test("between: value at upper bound (inclusive)", function(env)
        env.assert_true(cv("100", "between", {"10", "100"}))
    end)

    Test:test("between: value below range", function(env)
        env.assert_false(cv("5", "between", {"10", "100"}))
    end)

    Test:test("between: value above range", function(env)
        env.assert_false(cv("200", "between", {"10", "100"}))
    end)

    Test:test("between: non-numeric returns false", function(env)
        env.assert_false(cv("abc", "between", {"10", "100"}))
    end)

    Test:test("between: insufficient values returns false", function(env)
        env.assert_false(cv("50", "between", {"10"}))
        env.assert_false(cv("50", "between", {}))
    end)

    --------------------------------------------------------------------------
    -- in_list
    --------------------------------------------------------------------------

    Test:test("in_list: exact match", function(env)
        env.assert_true(cv("apple", "in_list", {"apple", "banana", "cherry"}))
    end)

    Test:test("in_list: case insensitive", function(env)
        env.assert_true(cv("Apple", "in_list", {"apple", "banana"}))
    end)

    Test:test("in_list: no match", function(env)
        env.assert_false(cv("grape", "in_list", {"apple", "banana"}))
    end)

    Test:test("in_list: email angle bracket match", function(env)
        env.assert_true(cv("张三 <vip@example.com>", "in_list", {"vip@example.com", "other.com"}))
    end)

    Test:test("in_list: email domain match", function(env)
        env.assert_true(cv("user@example.com", "in_list", {"example.com"}))
    end)

    Test:test("in_list: non-string types", function(env)
        env.assert_true(cv(42, "in_list", {1, 2, 42, 99}))
        env.assert_false(cv(42, "in_list", {1, 2, 3}))
    end)

    Test:test("in_list: nil compare returns false", function(env)
        env.assert_false(cv("a", "in_list", nil))
    end)

    --------------------------------------------------------------------------
    -- not_in_list
    --------------------------------------------------------------------------

    Test:test("not_in_list: not in list returns true", function(env)
        env.assert_true(cv("grape", "not_in_list", {"apple", "banana"}))
    end)

    Test:test("not_in_list: in list returns false", function(env)
        env.assert_false(cv("apple", "not_in_list", {"apple", "banana"}))
    end)

    Test:test("not_in_list: email angle bracket", function(env)
        env.assert_false(cv("张三 <vip@example.com>", "not_in_list", {"vip@example.com"}))
    end)

    --------------------------------------------------------------------------
    -- unknown operator
    --------------------------------------------------------------------------

    Test:test("unknown operator returns false", function(env)
        env.assert_false(cv("value", "bogus_op", "compare"))
    end)
end)
