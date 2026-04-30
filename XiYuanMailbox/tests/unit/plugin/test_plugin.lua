--[[
test_plugin.lua - XiYuan Plugin Tests

汐源邮箱 - 潮汐之源，连接无限

测试插件系统核心功能。
]]

local XiYuanTest = require("xiyan.test")
local XiYuanPlugin = require("xiyan.plugin.XiYuanPlugin")

local TestPlugin = XiYuanTest.new("XiYuanPlugin")

------------------------------------------------------------------------------
-- 辅助函数
------------------------------------------------------------------------------

local function create_manifest(overrides)
    return {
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
        unpack(overrides or {})
    }
end

local function create_context(overrides)
    return {
        api = {},
        config_dir = "./test-config",
        data_dir = "./test-data",
        plugin_path = "./plugins/test-plugin",
        locale = "en_US",
        unpack(overrides or {})
    }
end

------------------------------------------------------------------------------
-- 测试用例
------------------------------------------------------------------------------

-- 测试插件创建
TestPlugin:test("new", function(t)
    local manifest = create_manifest()
    local context = create_context()
    local plugin = XiYuanPlugin.new(manifest, context)

    t:assert_not_nil(plugin)
    t:assert_equal(plugin:get_id(), "test-plugin")
    t:assert_equal(plugin:get_name(), "Test Plugin")
    t:assert_equal(plugin:get_version(), "1.0.0")
    t:assert_equal(plugin:get_author(), "Test Author")
    t:assert_equal(plugin:get_type(), XiYuanPlugin.TYPE.INTEGRATION)
    t:assert_equal(plugin:get_status(), XiYuanPlugin.STATUS.DISABLED)
    t:assert_false(plugin:is_enabled())
end)

-- 测试默认值
TestPlugin:test("default values", function(t)
    local plugin = XiYuanPlugin.new()
    t:assert_equal(plugin:get_id(), "unknown")
    t:assert_equal(plugin:get_name(), "Unknown Plugin")
    t:assert_equal(plugin:get_version(), "1.0.0")
    t:assert_equal(plugin:get_status(), XiYuanPlugin.STATUS.DISABLED)
end)

-- 测试生命周期 - 加载
TestPlugin:test("load", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local loaded = false

    plugin:on_load(function(self)
        loaded = true
    end)

    local ok, err = plugin:load()
    t:assert_true(ok)
    t:assert_nil(err)
    t:assert_true(loaded)
    t:assert_equal(plugin:get_status(), XiYuanPlugin.STATUS.DISABLED)
end)

-- 测试生命周期 - 启用
TestPlugin:test("enable", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local enabled = false

    plugin:on_enable(function(self)
        enabled = true
    end)

    local ok, err = plugin:enable()
    t:assert_true(ok)
    t:assert_nil(err)
    t:assert_true(enabled)
    t:assert_true(plugin:is_enabled())
    t:assert_equal(plugin:get_status(), XiYuanPlugin.STATUS.ENABLED)
end)

-- 测试生命周期 - 禁用
TestPlugin:test("disable", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local disabled = false

    plugin:on_enable(function() end)
    plugin:on_disable(function(self)
        disabled = true
    end)

    plugin:enable()
    local ok, err = plugin:disable()
    t:assert_true(ok)
    t:assert_nil(err)
    t:assert_true(disabled)
    t:assert_false(plugin:is_enabled())
    t:assert_equal(plugin:get_status(), XiYuanPlugin.STATUS.DISABLED)
end)

-- 测试生命周期 - 卸载
TestPlugin:test("uninstall", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local uninstalled = false

    plugin:on_uninstall(function(self)
        uninstalled = true
    end)

    local ok, err = plugin:uninstall()
    t:assert_true(ok)
    t:assert_nil(err)
    t:assert_true(uninstalled)
    t:assert_equal(plugin:get_status(), XiYuanPlugin.STATUS.UNINSTALLED)
end)

-- 测试重复启用
TestPlugin:test("double enable", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    plugin:on_enable(function() end)

    plugin:enable()
    local ok = plugin:enable() -- 应该返回 true
    t:assert_true(ok)
end)

-- 测试错误处理
TestPlugin:test("load error", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())

    plugin:on_load(function(self)
        error("Load error")
    end)

    local ok, err = plugin:load()
    t:assert_false(ok)
    t:assert_not_nil(err)
    t:assert_equal(plugin:get_status(), XiYuanPlugin.STATUS.ERROR)
    t:assert_not_nil(plugin:get_error())
end)

-- 测试事件处理
TestPlugin:test("event handling", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local event_handled = false
    local received_data = nil

    plugin:on("test_event", function(data)
        event_handled = true
        received_data = data
    end)

    plugin:emit("test_event", "test_data")

    t:assert_true(event_handled)
    t:assert_equal(received_data, "test_data")
end)

-- 测试优先级
TestPlugin:test("event priority", function(t)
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
    t:assert_equal(results[1], 3)
    t:assert_equal(results[2], 2)
    t:assert_equal(results[3], 1)
end)

-- 测试移除事件处理器
TestPlugin:test("remove handler", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local call_count = 0

    local handler = function()
        call_count = call_count + 1
    end

    plugin:on("remove_test", handler)
    plugin:emit("remove_test")
    plugin:remove_handler("remove_test", handler)
    plugin:emit("remove_test")

    t:assert_equal(call_count, 1)
end)

-- 测试配置管理
TestPlugin:test("config get/set", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())

    plugin:set_config("key1", "value1")
    plugin:set_config("key2", { nested = true })

    t:assert_equal(plugin:get_config("key1"), "value1")
    t:assert_equal(plugin:get_config("key2").nested, true)
    t:assert_nil(plugin:get_config("nonexistent"))
end)

-- 测试日志方法
TestPlugin:test("logging", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())

    -- 不应抛出异常
    plugin:debug("debug message")
    plugin:info("info message")
    plugin:warn("warn message")
    plugin:error("error message")

    t:assert_true(true)
end)

-- 测试字符串表示
TestPlugin:test("tostring", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())
    local str = tostring(plugin)

    t:assert_string_contains(str, "XiYuanPlugin")
    t:assert_string_contains(str, "test-plugin")
    t:assert_string_contains(str, "1.0.0")
end)

-- 测试清单获取
TestPlugin:test("get manifest", function(t)
    local manifest = create_manifest()
    manifest.custom_field = "custom_value"
    local plugin = XiYuanPlugin.new(manifest, create_context())

    local retrieved = plugin:get_manifest()
    t:assert_equal(retrieved.custom_field, "custom_value")
end)

-- 测试插件类型
TestPlugin:test("plugin types", function(t)
    t:assert_equal(XiYuanPlugin.TYPE.FILTER, "filter")
    t:assert_equal(XiYuanPlugin.TYPE.AUTH, "auth")
    t:assert_equal(XiYuanPlugin.TYPE.STORAGE, "storage")
    t:assert_equal(XiYuanPlugin.TYPE.UI, "ui")
    t:assert_equal(XiYuanPlugin.TYPE.PROTOCOL, "protocol")
    t:assert_equal(XiYuanPlugin.TYPE.INTEGRATION, "integration")
end)

-- 测试插件状态
TestPlugin:test("plugin status", function(t)
    t:assert_equal(XiYuanPlugin.STATUS.DISABLED, "disabled")
    t:assert_equal(XiYuanPlugin.STATUS.ENABLED, "enabled")
    t:assert_equal(XiYuanPlugin.STATUS.LOADING, "loading")
    t:assert_equal(XiYuanPlugin.STATUS.ERROR, "error")
    t:assert_equal(XiYuanPlugin.STATUS.UNINSTALLED, "uninstalled")
end)

-- 测试禁用错误状态的插件
TestPlugin:test("enable error plugin", function(t)
    local plugin = XiYuanPlugin.new(create_manifest(), create_context())

    plugin:on_load(function()
        error("Error")
    end)
    plugin:load()

    local ok, err = plugin:enable()
    t:assert_false(ok)
    t:assert_string_contains(err, "Cannot enable")
end)

return TestPlugin
