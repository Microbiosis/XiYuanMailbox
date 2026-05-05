--[[
test_config.lua - XiYuanConfig 单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Config = require("xiyan.core.XiYuanConfig")

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanConfig", function()

    local config

    Test:before_each(function()
        config = Config.new()
    end)

    ------------------------------------------------------------------------------
    -- 基础操作测试
    ------------------------------------------------------------------------------

    Test:test("new", function(env)
        env.assert_not_nil(config)
        env.assert_type(config, "table")
    end)

    Test:test("get and set", function(env)
        config:set("app.name", "XiYuan Mailbox")
        env.assert_eq(config:get("app.name"), "XiYuan Mailbox")
    end)

    Test:test("get with default", function(env)
        env.assert_eq(config:get("nonexistent", "default"), "default")
    end)

    Test:test("has", function(env)
        config:set("app.name", "Test")
        env.assert_true(config:has("app.name"))
        env.assert_false(config:has("nonexistent"))
    end)

    Test:test("delete", function(env)
        config:set("app.name", "Test")
        config:delete("app.name")
        env.assert_false(config:has("app.name"))
    end)

    ------------------------------------------------------------------------------
    -- 嵌套操作测试
    ------------------------------------------------------------------------------

    Test:test("nested set and get", function(env)
        config:set("app.ui.theme.name", "moonlight")
        env.assert_eq(config:get("app.ui.theme.name"), "moonlight")
        local theme = config:get("app.ui.theme")
        env.assert_true(type(theme) == "table")
        env.assert_eq(theme.name, "moonlight")
    end)

    Test:test("nested delete", function(env)
        config:set("app.ui.theme.name", "moonlight")
        config:set("app.ui.theme.color", "dark")
        config:delete("app.ui.theme.name")
        env.assert_false(config:has("app.ui.theme.name"))
        env.assert_true(config:has("app.ui.theme.color"))
    end)

    ------------------------------------------------------------------------------
    -- 批量操作测试
    ------------------------------------------------------------------------------

    Test:test("set_many", function(env)
        config:set_many({
            { "app.name", "XiYuan" },
            { "app.version", "3.0" },
        })
        env.assert_eq(config:get("app.name"), "XiYuan")
        env.assert_eq(config:get("app.version"), "3.0")
    end)

    Test:test("get_many", function(env)
        config:set_many({
            { "a.b.c", 1 },
            { "a.b.d", 2 },
            { "a.e", 3 },
        })
        local result = config:get_many({ "a.b.c", "a.b.d", "a.e" })
        env.assert_eq(result["a.b.c"], 1)
        env.assert_eq(result["a.b.d"], 2)
        env.assert_eq(result["a.e"], 3)
    end)

    ------------------------------------------------------------------------------
    -- 序列化测试
    ------------------------------------------------------------------------------

    Test:test("to_string", function(env)
        local str = config:to_string()
        env.assert_true(type(str) == "string")
        env.assert_true(#str > 0)
    end)

    ------------------------------------------------------------------------------
    -- 合并测试
    ------------------------------------------------------------------------------

    Test:test("merge", function(env)
        local cfg1 = Config.new()
        cfg1:set("key1", "value1")
        local cfg2 = Config.new()
        cfg2:set("key2", "value2")
        cfg1:merge(cfg2)
        env.assert_eq(cfg1:get("key1"), "value1")
        env.assert_eq(cfg1:get("key2"), "value2")
    end)

end)

Test:run()
return Test
