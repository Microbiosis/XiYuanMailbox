--[[
test_market.lua - XiYuan 插件市场测试

汐源邮箱 - 潮汐之源，连接无限

测试插件市场、商店和注册表功能。
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local XiYuanTest = require("xiyan.test.XiYuanTest")

local TestMarket = XiYuanTest.new("XiYuanPluginMarket")

------------------------------------------------------------------------------
-- 测试用例 - 插件注册表
------------------------------------------------------------------------------

-- 创建测试注册表
local test_registry = nil

TestMarket:before_all(function(env)
    local Registry = require("xiyan.market.XiYuanPluginRegistry")
    test_registry = Registry.new({
        plugins_dir = "/tmp/test_plugins",
        data_dir = "/tmp/test_data/plugins",
        auto_enable = false,
    })
end)

TestMarket:after_all(function(env)
    test_registry = nil
end)

-- 创建注册表
TestMarket:test("create registry", function(env)
    local Registry = require("xiyan.market.XiYuanPluginRegistry")
    local registry = Registry.new()
    env.assert_not_nil(registry)
    env.assert_equal(registry:get_version(), "3.1.0")
end)

-- 初始状态为空
TestMarket:test("initial empty", function(env)
    env.assert_equal(test_registry:count(), 0)
end)

-- 注册新插件
TestMarket:test("register plugin", function(env)
    local ok, err = test_registry:register({
        id = "test-plugin",
        name = "Test Plugin",
        version = "1.0.0",
        description = "A test plugin",
        author = "Test Author",
        category = "filter",
    })
    env.assert_true(ok, "注册应该成功: " .. tostring(err))
    env.assert_equal(test_registry:count(), 1)
end)

-- 获取已注册的插件
TestMarket:test("get registered plugin", function(env)
    local plugin, err = test_registry:get("test-plugin")
    env.assert_not_nil(plugin, "插件应该存在")
    env.assert_equal(plugin.id, "test-plugin")
    env.assert_equal(plugin.name, "Test Plugin")
    env.assert_equal(plugin.version, "1.0.0")
end)

-- 检查插件是否存在
TestMarket:test("has plugin", function(env)
    env.assert_true(test_registry:has("test-plugin"))
    env.assert_false(test_registry:has("non-existent"))
end)

-- 注册重复插件失败
TestMarket:test("register duplicate fails", function(env)
    local ok, err = test_registry:register({
        id = "test-plugin",
        name = "Another Plugin",
    })
    env.assert_false(ok, "重复注册应该失败")
end)

-- 注册缺少 ID 失败
TestMarket:test("register without id fails", function(env)
    local ok, err = test_registry:register({
        name = "No ID Plugin",
    })
    env.assert_false(ok, "缺少 ID 应该失败")
end)

-- 按类型获取插件
TestMarket:test("get by type", function(env)
    -- 注册其他类型的插件
    test_registry:register({
        id = "ui-plugin",
        name = "UI Plugin",
        category = "ui",
    })

    local filter_plugins = test_registry:get_by_type("filter")
    env.assert_equal(#filter_plugins, 1)
    env.assert_equal(filter_plugins[1].id, "test-plugin")
end)

-- 默认禁用新插件
TestMarket:test("default disabled", function(env)
    local plugin = test_registry:get("test-plugin")
    env.assert_false(plugin.enabled)
end)

-- 启用插件
TestMarket:test("enable plugin", function(env)
    local ok, err = test_registry:enable("test-plugin")
    env.assert_true(ok, "启用应该成功: " .. tostring(err))

    local plugin = test_registry:get("test-plugin")
    env.assert_true(plugin.enabled)
end)

-- 禁用插件
TestMarket:test("disable plugin", function(env)
    local ok, err = test_registry:disable("test-plugin")
    env.assert_true(ok, "禁用应该成功: " .. tostring(err))

    local plugin = test_registry:get("test-plugin")
    env.assert_false(plugin.enabled)
end)

-- set_enabled 方法
TestMarket:test("set enabled", function(env)
    test_registry:set_enabled("test-plugin", true)
    local plugin = test_registry:get("test-plugin")
    env.assert_true(plugin.enabled)
end)

-- 注销插件
TestMarket:test("unregister plugin", function(env)
    local ok, err = test_registry:unregister("ui-plugin")
    env.assert_true(ok, "注销应该成功: " .. tostring(err))
    env.assert_false(test_registry:has("ui-plugin"))
end)

-- 搜索插件
TestMarket:test("search plugin", function(env)
    local results = test_registry:search("test")
    env.assert_equal(#results, 1)
    env.assert_equal(results[1].id, "test-plugin")
end)

------------------------------------------------------------------------------
-- 测试用例 - 插件市场
------------------------------------------------------------------------------

-- 创建市场
TestMarket:test("create market", function(env)
    local Market = require("xiyan.market.XiYuanPluginMarket")
    local market = Market.new()
    env.assert_not_nil(market)
    env.assert_equal(market:get_version(), "3.1.0")
end)

-- 获取市场信息
TestMarket:test("get market info", function(env)
    local Market = require("xiyan.market.XiYuanPluginMarket")
    local market = Market.new()
    local info = market:get_info()
    env.assert_not_nil(info)
    env.assert_equal(info.name, "XiYuan Plugin Market")
end)

-- 离线模式
TestMarket:test("offline mode", function(env)
    local Market = require("xiyan.market.XiYuanPluginMarket")
    local market = Market.new()
    env.assert_false(market:is_connected())
end)

-- 获取插件列表（离线）
TestMarket:test("get plugins offline", function(env)
    local Market = require("xiyan.market.XiYuanPluginMarket")
    local market = Market.new()
    local plugins, err = market:get_plugins()
    env.assert_not_nil(plugins)
end)

-- 获取分类列表
TestMarket:test("get categories", function(env)
    local Market = require("xiyan.market.XiYuanPluginMarket")
    local market = Market.new()
    local categories, err = market:get_categories()
    env.assert_not_nil(categories)
    env.assert_true(#categories > 0)
end)

-- 获取缓存统计
TestMarket:test("get cache stats", function(env)
    local Market = require("xiyan.market.XiYuanPluginMarket")
    local market = Market.new()
    local stats = market:get_cache_stats()
    env.assert_not_nil(stats)
    env.assert_number(stats.plugins_cached)
end)

-- 清除缓存
TestMarket:test("clear cache", function(env)
    local Market = require("xiyan.market.XiYuanPluginMarket")
    local market = Market.new()
    market:clear_cache()
    local stats = market:get_cache_stats()
    env.assert_equal(stats.plugins_cached, 0)
end)

------------------------------------------------------------------------------
-- 测试用例 - 插件商店
------------------------------------------------------------------------------

-- 创建商店
TestMarket:test("create store", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    env.assert_not_nil(store)
end)

-- 默认视图
TestMarket:test("default view", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    env.assert_equal(store:get_view(), "browse")
    env.assert_equal(store:get_view_title(), "插件市场")
end)

-- 切换视图
TestMarket:test("switch view", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    store:set_view("installed")
    env.assert_equal(store:get_view(), "installed")
    env.assert_equal(store:get_view_title(), "已安装")
end)

-- 分页信息
TestMarket:test("pagination info", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    local pagination = store:get_pagination()
    env.assert_not_nil(pagination)
    env.assert_equal(pagination.current, 1)
end)

-- 搜索
TestMarket:test("search", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    store:search("test")
    env.assert_equal(store:get_view(), "search")
end)

-- 清除搜索
TestMarket:test("clear search", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    store:search("test")
    store:clear_search()
    env.assert_equal(store:get_view(), "browse")
end)

-- 设置排序
TestMarket:test("set sort", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    store:set_sort("rating")
    local state = store:get_state()
    env.assert_equal(state.sort_by, "rating")
end)

-- 设置过滤器
TestMarket:test("set filter", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    store:set_filter("free")
    local state = store:get_state()
    env.assert_equal(state.filter, "free")
end)

-- 设置分类
TestMarket:test("set category", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    store:set_category("filter")
    local state = store:get_state()
    env.assert_equal(state.category, "filter")
end)

-- 获取统计信息
TestMarket:test("get stats", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    local stats = store:get_stats()
    env.assert_not_nil(stats)
    env.assert_number(stats.total_installed)
    env.assert_number(stats.total_updates)
end)

-- 视图变化事件
TestMarket:test("view changed event", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    local event_fired = false
    local new_view, old_view = nil, nil

    store:on("view_changed", function(new, old)
        event_fired = true
        new_view = new
        old_view = old
    end)

    store:set_view("installed")
    env.assert_true(event_fired)
    env.assert_equal(new_view, "installed")
    env.assert_equal(old_view, "browse")
end)

-- 移除事件处理器
TestMarket:test("remove event handler", function(env)
    local Store = require("xiyan.market.XiYuanPluginStore")
    local store = Store.new()
    local call_count = 0
    local handler = function()
        call_count = call_count + 1
    end

    store:on("view_changed", handler)
    store:set_view("updates")
    env.assert_equal(call_count, 1)

    store:off("view_changed", handler)
    store:set_view("browse")
    env.assert_equal(call_count, 1)  -- 不应该增加
end)

------------------------------------------------------------------------------
-- 运行测试
------------------------------------------------------------------------------

TestMarket:run()
return TestMarket
