--[[
test_plugin.lua - XiYuan Plugin Tests

汐源邮箱 - 潮汐之源，连接无限

测试插件系统核心功能。
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanPlugin = require("xiyan.plugin.XiYuanPlugin")

local TestPlugin = XiYuanTest.new("XiYuanPlugin")

------------------------------------------------------------------------------
-- 辅助函数
------------------------------------------------------------------------------

local function create_manifest(overrides)
    return setmetatable({
        id = "test-plugin",
        name = "Test Plugin",
        version = "1.0.0",
        author = "Test Author",
        description = "A test plugin",
        type = XiYuanPlugin.TYPE.INTEGRATION,
        dependencies = {},
        allow_network = false,
        allow_file_write = false,
        allowed_modules = { "xiyan.core" },
        default_config = { enabled = true },
    }, { __index = overrides or {} })
end

local function create_context(overrides)
    return setmetatable({
        api = {},
        config_dir = "./test-config",
        data_dir = "./test-data",
        plugin_path = "./plugins/test-plugin",
        locale = "en_US",
    }, { __index = overrides or {} })
end

------------------------------------------------------------------------------
-- 测试用例
------------------------------------------------------------------------------

-- 测试插件创建
TestPlugin:test("new", function(env)
    local manifest = create_manifest()
    local context = create_context()
    local plugin = XiYuanPlugin.new(manifest, context)

    env.assert_not_nil(plugin)
    env.assert_eq(plugin:get_id(), "test-plugin")
    env.assert_eq(plugin:get_name(), "Test Plugin")
    env.assert_eq(plugin:get_version(), "1.0.0")
    env.assert_eq(plugin:get_author(), "Test Author")
    env.assert_eq(plugin:get_type(), XiYuanPlugin.TYPE.INTEGRATION)
    env.assert_eq(plugin:get_status(), XiYuanPlugin.STATUS.DISABLED)
    env.assert_false(plugin:is_enabled())
end)

-- 测试默认值
TestPlugin:test("default values", function(env)
    local plugin = XiYuanPlugin.new()
    env.assert_eq(plugin:get_id(), "unknown")
    env.assert_eq(plugin:get_name(), "Unknown Plugin")
    env.assert_eq(plugin:get_version(), "1.0.0")
    env.assert_eq(plugin:get_status(), XiYuanPlugin.STATUS.DISABLED)
end)

-- 测试生命周期 - 加载
TestPlugin:test("load", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local loaded = false

    plugin:on_load(function(self)
        loaded = true
    end)

    local ok, err = plugin:load()
    env.assert_true(ok)
    env.assert_nil(err)
    env.assert_true(loaded)
    env.assert_eq(plugin:get_status(), XiYuanPlugin.STATUS.DISABLED)
end)

-- 测试生命周期 - 启用
TestPlugin:test("enable", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local enabled = false

    plugin:on_enable(function(self)
        enabled = true
    end)

    local ok, err = plugin:enable()
    env.assert_true(ok)
    env.assert_nil(err)
    env.assert_true(enabled)
    env.assert_true(plugin:is_enabled())
    env.assert_eq(plugin:get_status(), XiYuanPlugin.STATUS.ENABLED)
end)

-- 测试生命周期 - 禁用
TestPlugin:test("disable", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local disabled = false

    plugin:on_enable(function() end)
    plugin:on_disable(function(self)
        disabled = true
    end)

    plugin:enable()
    local ok, err = plugin:disable()
    env.assert_true(ok)
    env.assert_nil(err)
    env.assert_true(disabled)
    env.assert_false(plugin:is_enabled())
    env.assert_eq(plugin:get_status(), XiYuanPlugin.STATUS.DISABLED)
end)

-- 测试生命周期 - 卸载
TestPlugin:test("uninstall", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local uninstalled = false

    plugin:on_uninstall(function(self)
        uninstalled = true
    end)

    local ok, err = plugin:uninstall()
    env.assert_true(ok)
    env.assert_nil(err)
    env.assert_true(uninstalled)
    env.assert_eq(plugin:get_status(), XiYuanPlugin.STATUS.UNINSTALLED)
end)

-- 测试重复启用
TestPlugin:test("double enable", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    plugin:on_enable(function() end)

    plugin:enable()
    local ok = plugin:enable() -- 应该返回 true
    env.assert_true(ok)
end)

-- 测试错误处理
TestPlugin:test("load error", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())

    plugin:on_load(function(self)
        error("Load error")
    end)

    local ok, err = plugin:load()
    env.assert_false(ok)
    env.assert_not_nil(err)
    env.assert_eq(plugin:get_status(), XiYuanPlugin.STATUS.ERROR)
    env.assert_not_nil(plugin:get_error())
end)

-- 测试事件处理
TestPlugin:test("event handling", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local event_handled = false
    local received_data = nil

    plugin:on("test_event", function(data)
        event_handled = true
        received_data = data
    end)

    plugin:emit("test_event", "test_data")

    env.assert_true(event_handled)
    env.assert_eq(received_data, "test_data")
end)

-- 测试优先级
TestPlugin:test("event priority", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local results = {}

    plugin:on("priority_test", function()
        table.insert(results, 3)
    end, 3)

    plugin:on("priority_test", function()
        table.insert(results, 1)
    end, 1)

    plugin:on("priority_test", function()
        table.insert(results, 2)
    end, 2)

    plugin:emit("priority_test")

    -- 高优先级先执行
    env.assert_eq(results[1], 3)
    env.assert_eq(results[2], 2)
    env.assert_eq(results[3], 1)
end)

-- 测试移除事件处理器
TestPlugin:test("remove handler", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local call_count = 0

    local handler = function()
        call_count = call_count + 1
    end

    plugin:on("remove_test", handler)
    plugin:emit("remove_test")
    plugin:remove_handler("remove_test", handler)
    plugin:emit("remove_test")

    env.assert_eq(call_count, 1)
end)

-- 测试配置管理
TestPlugin:test("config get/set", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())

    plugin:set_config("key1", "value1")
    plugin:set_config("key2", { nested = true })

    env.assert_eq(plugin:get_config("key1"), "value1")
    env.assert_eq(plugin:get_config("key2").nested, true)
    env.assert_nil(plugin:get_config("nonexistent"))
end)

-- 测试日志方法
TestPlugin:test("logging", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())

    -- 不应抛出异常
    plugin:debug("debug message")
    plugin:info("info message")
    plugin:warn("warn message")
    plugin:error("error message")

    env.assert_true(true)
end)

-- 测试字符串表示
TestPlugin:test("tostring", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local str = tostring(plugin)

    env.assert_true(str:match("XiYuanPlugin") ~= nil)
    env.assert_true(str:match("test%-plugin") ~= nil)
    env.assert_true(str:match("1.0.0") ~= nil)
end)

-- 测试清单获取
TestPlugin:test("get manifest", function(env)
    local manifest = create_manifest()
    manifest.custom_field = "custom_value"
    local plugin = XiYuanPlugin.new(manifest, create_context())

    local retrieved = plugin:get_manifest()
    env.assert_eq(retrieved.custom_field, "custom_value")
end)

-- 测试插件类型
TestPlugin:test("plugin types", function(env)
    env.assert_eq(XiYuanPlugin.TYPE.FILTER, "filter")
    env.assert_eq(XiYuanPlugin.TYPE.AUTH, "auth")
    env.assert_eq(XiYuanPlugin.TYPE.STORAGE, "storage")
    env.assert_eq(XiYuanPlugin.TYPE.UI, "ui")
    env.assert_eq(XiYuanPlugin.TYPE.PROTOCOL, "protocol")
    env.assert_eq(XiYuanPlugin.TYPE.INTEGRATION, "integration")
end)

-- 测试插件状态
TestPlugin:test("plugin status", function(env)
    env.assert_eq(XiYuanPlugin.STATUS.DISABLED, "disabled")
    env.assert_eq(XiYuanPlugin.STATUS.ENABLED, "enabled")
    env.assert_eq(XiYuanPlugin.STATUS.LOADING, "loading")
    env.assert_eq(XiYuanPlugin.STATUS.ERROR, "error")
    env.assert_eq(XiYuanPlugin.STATUS.UNINSTALLED, "uninstalled")
end)

-- 测试禁用错误状态的插件
TestPlugin:test("enable error plugin", function(env)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())

    plugin:on_load(function()
        error("Error")
    end)
    plugin:load()

    local ok, err = plugin:enable()
    env.assert_false(ok)
    env.assert_true(err:match("Cannot enable") ~= nil)
end)

TestPlugin:run()
return TestPlugin
