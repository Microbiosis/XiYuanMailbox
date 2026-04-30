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

    Test:test("path_normalize", function(env)
        env.assert_eq(Utils.path_normalize("a/../b"), "b")
        env.assert_eq(Utils.path_normalize("./a"), "a")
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

    Test:test("string_trim", function(env)
        env.assert_eq(Utils.string_trim("  hello  "), "hello")
    end)

    Test:test("string_split", function(env)
        local result = Utils.string_split("a,b,c", ",")
        env.assert_eq(#result, 3)
    end)

    Test:test("string_join", function(env)
        env.assert_eq(Utils.string_join({"a", "b"}, ","), "a,b")
    end)

    Test:test("string_template", function(env)
        local result = Utils.string_template("${name}", { name = "XiYuan" })
        env.assert_eq(result, "XiYuan")
    end)

    ------------------------------------------------------------------------------
    -- 表格工具测试
    ------------------------------------------------------------------------------

    Test:test("table_clone", function(env)
        local original = { a = 1, b = 2 }
        local cloned = Utils.table_clone(original)
        env.assert_eq(cloned.a, 1)
        env.assert_eq(cloned.b, 2)
        env.assert_true(cloned ~= original)
    end)

    Test:test("table_deep_clone", function(env)
        local original = { a = { b = 1 } }
        local cloned = Utils.table_deep_clone(original)
        env.assert_eq(cloned.a.b, 1)
        env.assert_true(cloned.a ~= original.a)
    end)

    Test:test("table_keys", function(env)
        local t = { a = 1, b = 2, c = 3 }
        local keys = Utils.table_keys(t)
        env.assert_eq(#keys, 3)
    end)

    Test:test("table_values", function(env)
        local t = { a = 1, b = 2 }
        local values = Utils.table_values(t)
        env.assert_eq(#values, 2)
    end)

    Test:test("table_merge", function(env)
        local t1 = { a = 1 }
        local t2 = { b = 2 }
        local merged = Utils.table_merge(t1, t2)
        env.assert_eq(merged.a, 1)
        env.assert_eq(merged.b, 2)
    end)

    Test:test("table_is_array", function(env)
        env.assert_true(Utils.table_is_array({ 1, 2, 3 }))
        env.assert_false(Utils.table_is_array({ a = 1 }))
        env.assert_false(Utils.table_is_array({}))
    end)

    Test:test("table_count", function(env)
        env.assert_eq(Utils.table_count({ a = 1, b = 2 }), 2)
        env.assert_eq(Utils.table_count({ 1, 2, 3 }), 3)
    end)

    Test:test("table_reverse", function(env)
        local t = { 1, 2, 3 }
        local reversed = Utils.table_reverse(t)
        env.assert_eq(reversed[1], 3)
        env.assert_eq(reversed[3], 1)
    end)

    ------------------------------------------------------------------------------
    -- 数值工具测试
    ------------------------------------------------------------------------------

    Test:test("number_clamp", function(env)
        env.assert_eq(Utils.number_clamp(5, 1, 10), 5)
        env.assert_eq(Utils.number_clamp(0, 1, 10), 1)
        env.assert_eq(Utils.number_clamp(15, 1, 10), 10)
    end)

    Test:test("number_round", function(env)
        env.assert_eq(Utils.number_round(3.5), 4)
        env.assert_eq(Utils.number_round(3.4), 3)
        env.assert_eq(Utils.number_round(3.14159, 2), 3.14)
    end)

    Test:test("number_floor", function(env)
        env.assert_eq(Utils.number_floor(3.9), 3)
        env.assert_eq(Utils.number_floor(-1.5), -2)
    end)

    Test:test("number_ceil", function(env)
        env.assert_eq(Utils.number_ceil(3.1), 4)
        env.assert_eq(Utils.number_ceil(-1.5), -1)
    end)

    Test:test("number_format_bytes", function(env)
        env.assert_eq(Utils.number_format_bytes(1024), "1.00 KB")
        env.assert_eq(Utils.number_format_bytes(1048576), "1.00 MB")
    end)

    Test:test("number_format_duration", function(env)
        env.assert_eq(Utils.number_format_duration(61), "1m 1s")
        env.assert_eq(Utils.number_format_duration(3600), "1h 0m 0s")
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
        local test_file = Utils.path_join(Utils.os_temp_dir(), "xiyuan_test.txt")
        local ok = Utils.file_write(test_file, "test content")
        env.assert_true(ok)
        local content = Utils.file_read(test_file)
        env.assert_eq(content, "test content")
        Utils.file_delete(test_file)
    end)

    Test:test("file_exists", function(env)
        env.assert_true(Utils.file_exists("README.md"))
        env.assert_false(Utils.file_exists("nonexistent_file_xyz"))
    end)

    Test:test("file_size", function(env)
        local size = Utils.file_size("README.md")
        env.assert_true(size > 0)
    end)

    Test:test("file_mkdir", function(env)
        local test_dir = Utils.path_join(Utils.os_temp_dir(), "xiyuan_test_dir")
        local ok = Utils.file_mkdir(test_dir)
        env.assert_true(ok)
        env.assert_true(Utils.file_exists(test_dir))
        Utils.file_delete(test_dir)
    end)

    ------------------------------------------------------------------------------
    -- 杂项工具测试
    ------------------------------------------------------------------------------

    Test:test("uuid", function(env)
        local id = Utils.uuid()
        env.assert_eq(#id, 36)
    end)

    Test:test("random_string", function(env)
        local s1 = Utils.random_string(10)
        local s2 = Utils.random_string(10)
        env.assert_eq(#s1, 10)
        env.assert_true(s1 ~= s2)
    end)

    Test:test("sleep", function(env)
        local start = os.time()
        Utils.sleep(0.1)
        local elapsed = os.time() - start
        env.assert_true(elapsed >= 0)
    end)

    Test:test("deep_compare", function(env)
        env.assert_true(Utils.deep_compare({ a = 1 }, { a = 1 }))
        env.assert_false(Utils.deep_compare({ a = 1 }, { a = 2 }))
    end)

    Test:test("escape_pattern", function(env)
        env.assert_eq(Utils.escape_pattern("hello.world*"), "hello%.world%*")
    end)

end)
