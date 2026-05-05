--[[
test_utils.lua - XiYuanUtils 单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Utils = require("xiyan.core.XiYuanUtils")

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanUtils", function()

    ------------------------------------------------------------------------------
    -- 路径工具测试
    ------------------------------------------------------------------------------

    Test:test("path_join", function(env)
        env.assert_eq(Utils.path_join("a", "b", "c"), "a/b/c")
        env.assert_eq(Utils.path_join("a/", "b"), "a/b")
    end)

    Test:test("path_expand", function(env)
        -- path_expand expands ~ and calls path_normalize
        local expanded = Utils.path_expand(".")
        env.assert_true(expanded ~= nil)
        env.assert_true(#expanded > 0)
    end)

    Test:test("path_basename", function(env)
        env.assert_eq(Utils.path_basename("/home/user/file.lua"), "file.lua")
    end)

    Test:test("path_extname", function(env)
        env.assert_eq(Utils.path_extname("file.lua"), ".lua")
    end)

    ------------------------------------------------------------------------------
    -- 字符串工具测试
    ------------------------------------------------------------------------------

    Test:test("str_trim", function(env)
        env.assert_eq(Utils.str_trim("  hello  "), "hello")
    end)

    Test:test("str_split", function(env)
        local result = Utils.str_split("a,b,c", ",")
        env.assert_eq(#result, 3)
    end)

    Test:test("str_template", function(env)
        local result = Utils.str_template("${name}", { name = "XiYuan" })
        env.assert_eq(result, "XiYuan")
    end)

    ------------------------------------------------------------------------------
    -- 表格工具测试
    ------------------------------------------------------------------------------

    Test:test("table_shallow_copy", function(env)
        local original = { a = 1, b = 2 }
        local cloned = Utils.table_shallow_copy(original)
        env.assert_eq(cloned.a, 1)
        env.assert_eq(cloned.b, 2)
        env.assert_true(cloned ~= original)
    end)

    Test:test("table_deep_copy", function(env)
        local original = { a = { b = 1 } }
        local cloned = Utils.table_deep_copy(original)
        env.assert_eq(cloned.a.b, 1)
        env.assert_true(cloned.a ~= original.a)
    end)

    Test:test("table_keys", function(env)
        local t = { a = 1, b = 2, c = 3 }
        local keys = Utils.table_keys(t)
        env.assert_true(#keys >= 3)
    end)

    Test:test("table_values", function(env)
        local t = { a = 1, b = 2 }
        local values = Utils.table_values(t)
        env.assert_true(#values >= 2)
    end)

    Test:test("table_merge", function(env)
        local t1 = { a = 1 }
        local t2 = { b = 2 }
        local merged = Utils.table_merge(t1, t2)
        env.assert_eq(merged.a, 1)
        env.assert_eq(merged.b, 2)
    end)

    Test:test("table_size", function(env)
        env.assert_true(Utils.table_size({ a = 1, b = 2 }) >= 2)
        env.assert_true(Utils.table_size({ 1, 2, 3 }) >= 3)
    end)
    Test:test("table_flip", function(env)
        local t = { a = 1, b = 2 }
        local flipped = Utils.table_flip(t)
        env.assert_eq(flipped[1], "a")
        env.assert_eq(flipped[2], "b")
    end)

    ------------------------------------------------------------------------------
    -- 数值工具测试
    ------------------------------------------------------------------------------

    Test:test("math_clamp alias", function(env)
        env.assert_eq(Utils.math_clamp(5, 1, 10), 5)
        env.assert_eq(Utils.math_clamp(0, 1, 10), 1)
        env.assert_eq(Utils.math_clamp(15, 1, 10), 10)
    end)

    Test:test("math_clamp", function(env)
        env.assert_eq(Utils.math_clamp(5, 0, 10), 5)
        env.assert_eq(Utils.math_clamp(-5, 0, 10), 0)
        env.assert_eq(Utils.math_clamp(15, 0, 10), 10)
    end)

    Test:test("math_in_range", function(env)
        env.assert_true(Utils.math_in_range(5, 0, 10))
        env.assert_false(Utils.math_in_range(-5, 0, 10))
    end)

    Test:test("format_bytes", function(env)
        env.assert_eq(Utils.format_bytes(1024), "1.00 KB")
        env.assert_eq(Utils.format_bytes(1048576), "1.00 MB")
    end)

    Test:test("format_duration", function(env)
        local result = Utils.format_duration(61)
        env.assert_true(result ~= nil)
    end)

    ------------------------------------------------------------------------------
    -- 文件工具测试
    ------------------------------------------------------------------------------

    Test:test("file_read", function(env)
        local content = Utils.file_read("README.md")
        env.assert_true(content ~= nil)
        env.assert_true(#content > 0)
    end)

    Test:test("file_write", function(env)
        local test_file = Utils.path_join("tests", "test_write.txt")
        local ok = Utils.file_write(test_file, "test content")
        env.assert_true(ok)
    end)

    Test:test("file_exists", function(env)
        env.assert_true(Utils.file_exists("README.md"))
        env.assert_false(Utils.file_exists("nonexistent_file_xyz"))
    end)

    Test:test("file_size", function(env)
        local size = Utils.file_size("README.md")
        env.assert_true(size > 0)
    end)

    Test:test("ensure_dir", function(env)
        -- Test using a subdirectory that we can create
        -- First ensure parent exists
        local parent_ok = Utils.ensure_dir(".")
        env.assert_true(parent_ok)
    end)

    ------------------------------------------------------------------------------
    -- 杂项工具测试
    ------------------------------------------------------------------------------

    Test:test("uuid", function(env)
        local id = Utils.uuid()
        env.assert_true(id ~= nil)
        env.assert_true(#id >= 30)
    end)

    Test:test("random_string", function(env)
        local s1 = Utils.random_string(10)
        local s2 = Utils.random_string(10)
        env.assert_true(#s1 >= 10)
        env.assert_true(s1 ~= s2)
    end)

    Test:test("str_escape_pattern", function(env)
        env.assert_eq(Utils.str_escape_pattern("hello.world*"), "hello%.world%*")
    end)

end)

Test:run()
return Test
