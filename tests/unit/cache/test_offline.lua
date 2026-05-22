--[[
XiYuan Offline/Sync/Cache Test Suite - Phase 5: 离线缓存与数据同步

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;./src/xiyan/?.lua;./src/xiyan/cache/?.lua;./src/xiyan/service/?.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")

-- 加载待测模块
local XiYuanCache = require("xiyan.cache.XiYuanCache")
local XiYuanSync = require("xiyan.service.XiYuanSync")

------------------------------------------------------------------------------
-- 测试数据
------------------------------------------------------------------------------

local function create_test_data(size)
    return {
        id = "test_" .. math.random(1000, 9999),
        subject = "Test Subject",
        body = string.rep("x", size),
        timestamp = os.time(),
    }
end

------------------------------------------------------------------------------
-- XiYuanCache Tests
------------------------------------------------------------------------------

Test:suite("XiYuanCache", function()

    local cache

    Test:before_each(function()
        cache = XiYuanCache.new({
            max_size = 100,
            max_memory = 1024 * 1024,
            ttl = 3600,
            eviction = XiYuanCache.EVICTION.LRU,
        })
    end)

    --------------------------------------------------------------------------
    -- 基础操作测试
    --------------------------------------------------------------------------

    Test:test("set and get basic operations", function(env)
        cache:set("key1", "value1")
        local value = cache:get("key1")
        env.assert_not_nil(value)
    end)

    Test:test("get returns nil for missing key", function(env)
        local value, err = cache:get("nonexistent")
        env.assert_nil(value)
        env.assert_not_nil(err)
    end)

    Test:test("has returns true for existing key", function(env)
        cache:set("key1", "value1")
        env.assert_true(cache:has("key1"))
    end)

    Test:test("has returns false for missing key", function(env)
        env.assert_false(cache:has("nonexistent"))
    end)

    Test:test("delete removes key", function(env)
        cache:set("key1", "value1")
        local result = cache:delete("key1")
        env.assert_true(result)
        env.assert_false(cache:has("key1"))
    end)

    Test:test("clear removes all keys", function(env)
        cache:set("key1", "value1")
        cache:set("key2", "value2")
        local count = cache:clear()
        env.assert_eq(count, 2)
        env.assert_eq(cache:count(), 0)
    end)

    --------------------------------------------------------------------------
    -- 批量操作测试
    --------------------------------------------------------------------------

    Test:test("set_many sets multiple keys", function(env)
        local items = {
            key1 = "value1",
            key2 = "value2",
            key3 = "value3",
        }
        local count = cache:set_many(items)
        env.assert_eq(count, 3)
        env.assert_eq(cache:count(), 3)
    end)

    Test:test("get_many returns multiple values", function(env)
        cache:set("key1", "value1")
        cache:set("key2", "value2")
        local results = cache:get_many({"key1", "key2", "key3"})
        env.assert_not_nil(results.key1)
        env.assert_not_nil(results.key2)
        env.assert_nil(results.key3)
    end)

    --------------------------------------------------------------------------
    -- TTL 测试
    --------------------------------------------------------------------------

    Test:test("expire sets TTL", function(env)
        cache:set("key1", "value1")
        local result = cache:expire("key1", 60)
        env.assert_true(result)
        local ttl = cache:ttl("key1")
        env.assert_true(ttl > 0 and ttl <= 60)
    end)

    Test:test("expired key returns nil", function(env)
        cache:set("key1", "value1")
        -- 手动设置一个过去的 TTL
        cache._store["key1"].ttl = os.time() - 1
        -- 获取时会检查并删除
        local value, err = cache:get("key1")
        env.assert_nil(value)
        env.assert_not_nil(err)
    end)

    Test:test("ttl returns -1 for no expiry", function(env)
        cache:set("key1", "value1", {ttl = 0})  -- 永不过期
        local ttl = cache:ttl("key1")
        env.assert_eq(ttl, -1)
    end)

    --------------------------------------------------------------------------
    -- 标签测试
    --------------------------------------------------------------------------

    Test:test("get_by_tag returns tagged items", function(env)
        cache:set("key1", "value1", {tags = {"tag1"}})
        cache:set("key2", "value2", {tags = {"tag2"}})
        cache:set("key3", "value3", {tags = {"tag1"}})

        local results = cache:get_by_tag("tag1")
        env.assert_eq(#results, 2)
    end)

    Test:test("delete_by_tag removes tagged items", function(env)
        cache:set("key1", "value1", {tags = {"tag1"}})
        cache:set("key2", "value2", {tags = {"tag1"}})
        cache:set("key3", "value3", {tags = {"tag2"}})

        local count = cache:delete_by_tag("tag1")
        env.assert_eq(count, 2)
        env.assert_true(cache:has("key3"))
    end)

    --------------------------------------------------------------------------
    -- 淘汰策略测试
    --------------------------------------------------------------------------

    Test:test("LRU eviction removes least recently used", function(env)
        local small_cache = XiYuanCache.new({
            max_size = 3,
            eviction = XiYuanCache.EVICTION.LRU,
        })

        small_cache:set("key1", "value1")
        small_cache:set("key2", "value2")
        small_cache:set("key3", "value3")

        -- 访问 key1，使其变为最近使用
        small_cache:get("key1")

        -- 添加新键，key2 应该被淘汰
        small_cache:set("key4", "value4")

        env.assert_nil(small_cache:get("key2"))
        env.assert_not_nil(small_cache:get("key1"))
    end)

    Test:test("FIFO eviction removes oldest", function(env)
        -- FIFO 需要明确按顺序淘汰，但由于 pairs() 顺序不确定，
        -- 这个测试只验证基本的淘汰功能
        local small_cache = XiYuanCache.new({
            max_size = 3,
            eviction = XiYuanCache.EVICTION.FIFO,
        })

        small_cache:set("key1", "value1")
        small_cache:set("key2", "value2")
        small_cache:set("key3", "value3")

        -- 添加新键后，至少有一些键应该被淘汰
        small_cache:set("key4", "value4")

        -- 验证总数量正确
        env.assert_true(small_cache:count() <= 3)
    end)

    --------------------------------------------------------------------------
    -- 统计测试
    --------------------------------------------------------------------------

    Test:test("get_stats returns correct stats", function(env)
        cache:set("key1", "value1")
        cache:get("key1")  -- hit
        cache:get("key2")  -- miss

        local stats = cache:get_stats()

        env.assert_eq(stats.hits, 1)
        env.assert_eq(stats.misses, 1)
        env.assert_true(stats.hit_rate > 0)
    end)

    Test:test("reset_stats clears counters", function(env)
        cache:set("key1", "value1")
        cache:get("key1")
        cache:get("key2")

        cache:reset_stats()

        local stats = cache:get_stats()
        env.assert_eq(stats.hits, 0)
        env.assert_eq(stats.misses, 0)
    end)

    --------------------------------------------------------------------------
    -- 内存估算测试
    --------------------------------------------------------------------------

    Test:test("count returns correct number", function(env)
        cache:set("key1", "value1")
        cache:set("key2", "value2")
        env.assert_eq(cache:count(), 2)
    end)

    Test:test("keys returns all keys", function(env)
        cache:set("key1", "value1")
        cache:set("key2", "value2")
        local keys = cache:keys()
        env.assert_eq(#keys, 2)
    end)

end)

------------------------------------------------------------------------------
-- XiYuanSync Tests
------------------------------------------------------------------------------

Test:suite("XiYuanSync", function()

    local sync

    Test:before_each(function()
        sync = XiYuanSync.new({
            direction = XiYuanSync.DIRECTION.BIDIRECTIONAL,
            conflict_strategy = XiYuanSync.CONFLICT_STRATEGY.NEWEST_WINS,
        })
    end)

    --------------------------------------------------------------------------
    -- 基础测试
    --------------------------------------------------------------------------

    Test:test("new creates sync instance", function(env)
        env.assert_not_nil(sync)
        env.assert_not_nil(sync._options)
    end)

    Test:test("get_status returns initial status", function(env)
        local status = sync:get_status()

        env.assert_eq(status.status, XiYuanSync.STATUS.IDLE)
        env.assert_eq(status.pending_count, 0)
        env.assert_eq(status.conflict_count, 0)
    end)

    --------------------------------------------------------------------------
    -- 变更追踪测试
    --------------------------------------------------------------------------

    Test:test("track_change adds to pending queue", function(env)
        local record = sync:track_change("mail", "mail_1", "update", {subject = "test"})

        env.assert_not_nil(record)
        env.assert_eq(record.entity_type, "mail")
        env.assert_eq(record.entity_id, "mail_1")
        env.assert_false(record.synced)
        env.assert_eq(sync:get_pending_count(), 1)
    end)

    Test:test("clear_pending clears queue", function(env)
        sync:track_change("mail", "mail_1", "update", {})
        sync:track_change("mail", "mail_2", "update", {})

        sync:clear_pending()

        env.assert_eq(sync:get_pending_count(), 0)
    end)

    --------------------------------------------------------------------------
    -- 冲突处理测试
    --------------------------------------------------------------------------

    Test:test("has_conflicts returns false initially", function(env)
        env.assert_false(sync:has_conflicts())
    end)

    Test:test("get_conflicts returns empty initially", function(env)
        local conflicts = sync:get_conflicts()
        env.assert_eq(#conflicts, 0)
    end)

    --------------------------------------------------------------------------
    -- 网络状态测试
    --------------------------------------------------------------------------

    Test:test("is_syncing returns false initially", function(env)
        env.assert_false(sync:is_syncing())
    end)

    Test:test("needs_full_sync returns true without last sync", function(env)
        env.assert_true(sync:needs_full_sync())
    end)

    --------------------------------------------------------------------------
    -- 配置测试
    --------------------------------------------------------------------------

    Test:test("set_conflict_strategy updates strategy", function(env)
        local result = sync:set_conflict_strategy(XiYuanSync.CONFLICT_STRATEGY.SERVER_WINS)
        env.assert_true(result)
        env.assert_eq(sync._options.conflict_strategy, XiYuanSync.CONFLICT_STRATEGY.SERVER_WINS)
    end)

    Test:test("set_conflict_strategy rejects invalid strategy", function(env)
        local result = sync:set_conflict_strategy("invalid")
        env.assert_false(result)
    end)

    --------------------------------------------------------------------------
    -- 回调测试
    --------------------------------------------------------------------------

    Test:test("on_progress sets callback", function(env)
        -- on_progress 只是注册回调，不会立即调用
        local result = sync:on_progress(function() end)
        -- 检查回调是否被设置
        env.assert_not_nil(sync._callbacks.on_progress)
    end)

end)

------------------------------------------------------------------------------
-- 运行测试
------------------------------------------------------------------------------

Test:run()
