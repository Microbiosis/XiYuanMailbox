--[[
test_market.lua - XiYuan 插件市场测试

汐源邮箱 - 潮汐之源，连接无限

测试插件市场、商店和注册表功能。
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local XiYuanTest = require("xiyan.test.XiYuanTest")

local TestMarket = XiYuanTest.new("XiYuanPluginMarket")

------------------------------------------------------------------------------
-- 辅助函数
------------------------------------------------------------------------------

local function create_test_registry()
    local Registry = require("xiyan.market.XiYuanPluginRegistry")
    return Registry.new({
        plugins_dir = "/tmp/test_plugins",
        data_dir = "/tmp/test_data/plugins",
        auto_enable = false,
    })
end

------------------------------------------------------------------------------
-- 测试用例 - 插件注册表
------------------------------------------------------------------------------

TestMarket:suite("XiYuanPluginRegistry", function()

    -- 创建注册表
    TestMarket:test("create registry", function(env)
        local registry = create_test_registry()
        env.assert_not_nil(registry)
        env.assert_eq(registry:get_version(), "3.1.0")
    end)

    -- 初始状态为空
    TestMarket:test("initial empty", function(env)
        local registry = create_test_registry()
        env.assert_eq(registry:count(), 0)
    end)

    -- 注册新插件
    TestMarket:test("register plugin", function(env)
        local registry = create_test_registry()
        local ok, err = registry:register({
            id = "test-plugin",
            name = "Test Plugin",
            version = "1.0.0",
            description = "A test plugin",
            author = "Test Author",
            category = "filter",
        })
        env.assert_true(ok, "注册应该成功: " .. tostring(err))
        env.assert_eq(registry:count(), 1)
    end)

    -- 获取已注册的插件
    TestMarket:test("get registered plugin", function(env)
        local registry = create_test_registry()
        registry:register({
            id = "test-plugin",
            name = "Test Plugin",
            version = "1.0.0",
        })
        local plugin, err = registry:get("test-plugin")
        env.assert_not_nil(plugin, "插件应该存在")
        env.assert_eq(plugin.id, "test-plugin")
        env.assert_eq(plugin.name, "Test Plugin")
        env.assert_eq(plugin.version, "1.0.0")
    end)

    -- 检查插件是否存在
    TestMarket:test("has plugin", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "Test" })
        env.assert_true(registry:has("test-plugin"))
        env.assert_false(registry:has("non-existent"))
    end)

    -- 注册重复插件失败
    TestMarket:test("register duplicate fails", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "First" })
        local ok, err = registry:register({
            id = "test-plugin",
            name = "Another Plugin",
        })
        env.assert_false(ok, "重复注册应该失败")
    end)

    -- 注册缺少 ID 失败
    TestMarket:test("register without id fails", function(env)
        local registry = create_test_registry()
        local ok, err = registry:register({
            name = "No ID Plugin",
        })
        env.assert_false(ok, "缺少 ID 应该失败")
    end)

    -- 按类型获取插件
    TestMarket:test("get by type", function(env)
        local registry = create_test_registry()
        registry:register({
            id = "test-plugin",
            name = "Test Plugin",
            category = "filter",
        })
        registry:register({
            id = "ui-plugin",
            name = "UI Plugin",
            category = "ui",
        })

        local filter_plugins = registry:get_by_type("filter")
        env.assert_eq(#filter_plugins, 1)
        env.assert_eq(filter_plugins[1].id, "test-plugin")
    end)

    -- 默认禁用新插件
    TestMarket:test("default disabled", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "Test" })
        local plugin = registry:get("test-plugin")
        env.assert_false(plugin.enabled)
    end)

    -- 启用插件
    TestMarket:test("enable plugin", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "Test" })
        local ok, err = registry:enable("test-plugin")
        env.assert_true(ok, "启用应该成功: " .. tostring(err))

        local plugin = registry:get("test-plugin")
        env.assert_true(plugin.enabled)
    end)

    -- 禁用插件
    TestMarket:test("disable plugin", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "Test" })
        registry:enable("test-plugin")
        local ok, err = registry:disable("test-plugin")
        env.assert_true(ok, "禁用应该成功: " .. tostring(err))

        local plugin = registry:get("test-plugin")
        env.assert_false(plugin.enabled)
    end)

    -- set_enabled 方法
    TestMarket:test("set enabled", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "Test" })
        registry:set_enabled("test-plugin", true)
        local plugin = registry:get("test-plugin")
        env.assert_true(plugin.enabled)
    end)

    -- 注销插件
    TestMarket:test("unregister plugin", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "Test" })
        registry:register({ id = "ui-plugin", name = "UI" })
        local ok, err = registry:unregister("ui-plugin")
        env.assert_true(ok, "注销应该成功: " .. tostring(err))
        env.assert_false(registry:has("ui-plugin"))
    end)

    -- 搜索插件
    TestMarket:test("search plugin", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "Test Plugin" })
        registry:register({ id = "other-plugin", name = "Other" })
        local results = registry:search("test")
        env.assert_eq(#results, 1)
        env.assert_eq(results[1].id, "test-plugin")
    end)

    -- 清除搜索
    TestMarket:test("clear search", function(env)
        local registry = create_test_registry()
        registry:register({ id = "test-plugin", name = "Test Plugin" })
        registry:search("test")
        registry:clear_search()
        -- 验证搜索被清除
        env.assert_eq(registry:count(), 1)
    end)

end)

------------------------------------------------------------------------------
-- 测试用例 - 插件市场
------------------------------------------------------------------------------

TestMarket:suite("XiYuanPluginMarket", function()

    -- 创建市场
    TestMarket:test("create market", function(env)
        local Market = require("xiyan.market.XiYuanPluginMarket")
        local market = Market.new()
        env.assert_not_nil(market)
        env.assert_eq(market:get_version(), "3.1.0")
    end)

    -- 获取市场信息
    TestMarket:test("get market info", function(env)
        local Market = require("xiyan.market.XiYuanPluginMarket")
        local market = Market.new()
        local info = market:get_info()
        env.assert_not_nil(info)
        env.assert_eq(info.name, "XiYuan Plugin Market")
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
        env.assert_eq(stats.plugins_cached, 0)
    end)

end)

------------------------------------------------------------------------------
-- 测试用例 - 插件商店
------------------------------------------------------------------------------

TestMarket:suite("XiYuanPluginStore", function()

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
        env.assert_eq(store:get_view(), "browse")
        env.assert_eq(store:get_view_title(), "插件市场")
    end)

    -- 切换到已安装视图
    TestMarket:test("switch to installed view", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        store:set_view("installed")
        env.assert_eq(store:get_view(), "installed")
        env.assert_eq(store:get_view_title(), "已安装")
    end)

    -- 切换到搜索视图
    TestMarket:test("switch to search view", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        store:set_view("search")
        env.assert_eq(store:get_view(), "search")
    end)

    -- 切换回浏览视图
    TestMarket:test("switch back to browse view", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        store:set_view("installed")
        store:set_view("browse")
        env.assert_eq(store:get_view(), "browse")
    end)

    -- 获取状态
    TestMarket:test("get state", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        local state = store:get_state()
        env.assert_not_nil(state)
        env.assert_eq(state.sort_by, "rating")
        env.assert_eq(state.filter, "free")
        env.assert_eq(state.category, "all")
    end)

    -- 设置排序
    TestMarket:test("set sort", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        store:set_sort("downloads")
        local state = store:get_state()
        env.assert_eq(state.sort_by, "downloads")
    end)

    -- 设置过滤器
    TestMarket:test("set filter", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        store:set_filter("paid")
        local state = store:get_state()
        env.assert_eq(state.filter, "paid")
    end)

    -- 设置分类
    TestMarket:test("set category", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        store:set_category("filter")
        local state = store:get_state()
        env.assert_eq(state.category, "filter")
    end)

    -- 设置页面
    TestMarket:test("set page", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        store:set_page(2)
        local state = store:get_state()
        env.assert_eq(state.page, 2)
    end)

    -- 视图切换事件
    TestMarket:test("view change event", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        local old_view, new_view
        store:on_view_change(function(args)
            old_view, new_view = args.old_view, args.new_view
        end)
        store:set_view("installed")
        env.assert_eq(new_view, "installed")
    end)

    -- 移除事件处理器
    TestMarket:test("remove event handler", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        local call_count = 0
        local handler = function() call_count = call_count + 1 end
        store:on_view_change(handler)
        store:on_view_change_remove(handler)
        store:set_view("installed")
        env.assert_eq(call_count, 0)  -- 不应该增加
    end)

    -- 获取统计
    TestMarket:test("get stats", function(env)
        local Store = require("xiyan.market.XiYuanPluginStore")
        local store = Store.new()
        local stats = store:get_stats()
        env.assert_not_nil(stats)
        env.assert_number(stats.total_installed)
        env.assert_number(stats.total_updates)
    end)

end)

------------------------------------------------------------------------------
-- 运行测试
------------------------------------------------------------------------------

TestMarket:run()
return TestMarket
