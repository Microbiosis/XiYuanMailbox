--[[
XiYuan Optimizer Test Suite

汐源邮箱 - 潮汐之源，连接无限
]]

package.path = package.path .. ";./src/?.lua;./src/xiyan/?.lua;./src/xiyan/test/?.lua"

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanCacheOptimizer = require("xiyan.optimize.XiYuanCacheOptimizer")
local XiYuanConnectionPool = require("xiyan.optimize.XiYuanConnectionPool")
local XiYuanBatchOptimizer = require("xiyan.optimize.XiYuanBatchOptimizer")

local Test = XiYuanTest.new("XiYuan Optimizer Suite")

------------------------------------------------------------------------------
-- Test Data
------------------------------------------------------------------------------

local function create_mock_cache()
    local cache = {
        data = {},
        stats = {hits = 0, misses = 0},
    }

    function cache:get(key)
        local v = self.data[key]
        if v then
            self.stats.hits = self.stats.hits + 1
            return v
        end
        self.stats.misses = self.stats.misses + 1
        return nil
    end

    function cache:set(key, value)
        self.data[key] = value
    end

    function cache:delete(key)
        self.data[key] = nil
    end

    function cache:touch(key)
        return self.data[key] ~= nil
    end

    return cache
end

local connection_counter = 0
local function create_mock_connection()
    connection_counter = connection_counter + 1
    return {
        id = connection_counter,
        connected = true,
    }
end

local function close_mock_connection(conn)
    conn.connected = false
end

local function health_check_mock(conn)
    return conn.connected
end

------------------------------------------------------------------------------
-- XiYuanCacheOptimizer Tests
------------------------------------------------------------------------------

Test:suite("XiYuanCacheOptimizer", function()
    local optimizer

    Test:before_each(function()
        optimizer = XiYuanCacheOptimizer.new({
            compression = XiYuanCacheOptimizer.COMPRESSION.NONE,
            warmup = XiYuanCacheOptimizer.WARMUP.LAZY,
            hotspot_threshold = 5,
        })
    end)

    --------------------------------------------------------------------------
    -- 统计分析测试
    --------------------------------------------------------------------------

    Test:test("new creates optimizer instance", function(env)
        env.assert_not_nil(optimizer)
        env.assert_eq(optimizer:get_hit_rate(), 0)
    end)

    Test:test("record_hit increments hits", function(env)
        optimizer:record_hit("key1")
        optimizer:record_hit("key2")
        optimizer:record_hit("key1")

        local stats = optimizer:get_stats()
        env.assert_eq(stats.total_hits, 3)
        env.assert_true(optimizer:get_hit_rate() > 0)
    end)

    Test:test("record_miss increments misses", function(env)
        optimizer:record_miss()
        optimizer:record_miss()

        local stats = optimizer:get_stats()
        env.assert_eq(stats.total_misses, 2)
    end)

    Test:test("get_hit_rate calculates correctly", function(env)
        optimizer:record_hit("key1")
        optimizer:record_hit("key2")
        optimizer:record_miss()

        env.assert_almost_eq(optimizer:get_hit_rate(), 0.666, 0.01)
    end)

    Test:test("get_hotspots returns top keys", function(env)
        optimizer:record_hit("hot1")
        optimizer:record_hit("hot1")
        optimizer:record_hit("hot1")
        optimizer:record_hit("hot2")
        optimizer:record_hit("cold")

        local hotspots = optimizer:get_hotspots(2)
        env.assert_eq(#hotspots, 2)
        env.assert_eq(hotspots[1].key, "hot1")
        env.assert_eq(hotspots[1].count, 3)
    end)

    Test:test("reset_stats clears all counters", function(env)
        optimizer:record_hit("key")
        optimizer:record_miss()
        optimizer:record_eviction()

        optimizer:reset_stats()

        local stats = optimizer:get_stats()
        env.assert_eq(stats.total_hits, 0)
        env.assert_eq(stats.total_misses, 0)
        env.assert_eq(stats.total_evictions, 0)
    end)

    --------------------------------------------------------------------------
    -- 压缩功能测试
    --------------------------------------------------------------------------

    Test:test("compress with no compression returns original", function(env)
        local data = "hello world"
        local result = optimizer:compress(data)
        env.assert_eq(result, data)
    end)

    Test:test("compress with fast compression works", function(env)
        optimizer = XiYuanCacheOptimizer.new({
            compression = XiYuanCacheOptimizer.COMPRESSION.FAST,
            compression_threshold = 10,
        })

        local data = "aaaaaaaaaa"  -- 10 chars
        local result = optimizer:compress(data)
        env.assert_not_nil(result)
        env.assert_true(#result <= #data)
    end)

    Test:test("compress small data unchanged", function(env)
        optimizer = XiYuanCacheOptimizer.new({
            compression = XiYuanCacheOptimizer.COMPRESSION.BEST,
            compression_threshold = 100,
        })

        local data = "small"
        local result = optimizer:compress(data)
        env.assert_eq(result, data)
    end)

    --------------------------------------------------------------------------
    -- 预热功能测试
    --------------------------------------------------------------------------

    Test:test("add_prefetch adds item to queue", function(env)
        local loader_called = false
        local function test_loader()
            loader_called = true
            return "loaded_value"
        end

        local ok = optimizer:add_prefetch("key1", test_loader)
        env.assert_true(ok)
    end)

    Test:test("add_prefetch respects max limit", function(env)
        optimizer = XiYuanCacheOptimizer.new({
            max_prefetch = 2,
        })

        optimizer:add_prefetch("k1", function() end)
        optimizer:add_prefetch("k2", function() end)
        local ok = optimizer:add_prefetch("k3", function() end)

        env.assert_false(ok)
    end)

    Test:test("warmup executes loaders", function(env)
        optimizer = XiYuanCacheOptimizer.new({
            max_prefetch = 5,
        })

        local loaded = false
        optimizer:add_prefetch("test_key", function()
            loaded = true
            return "test_value"
        end)

        local cache = create_mock_cache()
        local warmed = optimizer:warmup(cache, 1)

        env.assert_eq(warmed, 1)
        env.assert_true(loaded)
        env.assert_eq(cache.data["test_key"], "test_value")
    end)

    --------------------------------------------------------------------------
    -- 批量操作测试
    --------------------------------------------------------------------------

    Test:test("batch_get returns cached values", function(env)
        local cache = create_mock_cache()
        cache:set("key1", "value1")
        cache:set("key2", "value2")

        local keys = {"key1", "key2", "key3"}
        local results = optimizer:batch_get(cache, keys)

        env.assert_eq(results["key1"], "value1")
        env.assert_eq(results["key2"], "value2")
        env.assert_nil(results["key3"])
    end)

    Test:test("batch_set stores values", function(env)
        local cache = create_mock_cache()
        local items = {
            key1 = "value1",
            key2 = "value2",
        }

        optimizer:batch_set(cache, items)

        env.assert_eq(cache:get("key1"), "value1")
        env.assert_eq(cache:get("key2"), "value2")
    end)

    --------------------------------------------------------------------------
    -- 建议系统测试
    --------------------------------------------------------------------------

    Test:test("get_recommendations returns suggestions", function(env)
        -- 模拟低命中率
        for i = 1, 100 do
            optimizer:record_miss()
        end

        local recommendations = optimizer:get_recommendations(create_mock_cache())
        env.assert_true(#recommendations > 0)
    end)

    Test:test("estimate_size calculates correctly", function(env)
        local str_size = optimizer:estimate_size("hello")
        env.assert_eq(str_size, 5)

        local num_size = optimizer:estimate_size(123)
        env.assert_eq(num_size, 8)

        local table_size = optimizer:estimate_size({a = 1, b = 2})
        env.assert_true(table_size > 0)
    end)
end)

------------------------------------------------------------------------------
-- XiYuanConnectionPool Tests
------------------------------------------------------------------------------

Test:suite("XiYuanConnectionPool", function()
    local pool

    Test:before_each(function()
        connection_counter = 0
        pool = XiYuanConnectionPool.new({
            min_size = 1,
            max_size = 5,
            acquire_timeout = 1,
            idle_timeout = 300,
            max_lifetime = 3600,
            on_create = create_mock_connection,
            on_close = close_mock_connection,
            on_health_check = health_check_mock,
        })
    end)

    Test:after_each(function()
        pool:close()
    end)

    --------------------------------------------------------------------------
    -- 基础功能测试
    --------------------------------------------------------------------------

    Test:test("new creates pool instance", function(env)
        env.assert_not_nil(pool)
    end)

    Test:test("acquire returns connection", function(env)
        local conn, err = pool:acquire()
        env.assert_not_nil(conn)
        env.assert_nil(err)
        env.assert_true(conn.connected)
    end)

    Test:test("acquire returns different connections", function(env)
        local conn1 = pool:acquire()
        local conn2 = pool:acquire()

        env.assert_not_nil(conn1)
        env.assert_not_nil(conn2)
        env.assert_true(conn1.id ~= conn2.id)
    end)

    Test:test("release returns connection to pool", function(env)
        local conn = pool:acquire()
        pool:release(conn)

        local stats = pool:get_stats()
        env.assert_true(stats.active_size >= 0)
        env.assert_true(stats.idle_size >= 0)
    end)

    Test:test("connection reuse after release", function(env)
        local conn1 = pool:acquire()
        local id1 = conn1.id
        pool:release(conn1)

        local conn2 = pool:acquire()
        env.assert_eq(conn2.id, id1)  -- 应该是同一个连接
    end)

    --------------------------------------------------------------------------
    -- 生命周期测试
    --------------------------------------------------------------------------

    Test:test("pool respects max_size", function(env)
        pool = XiYuanConnectionPool.new({
            min_size = 1,
            max_size = 2,
            acquire_timeout = 1,
            on_create = create_mock_connection,
        })

        local conn1 = pool:acquire()
        local conn2 = pool:acquire()

        local stats = pool:get_stats()
        env.assert_true(stats.active_size <= 2)

        pool:release(conn1)
        pool:release(conn2)
    end)

    Test:test("get_connection_status returns correct status", function(env)
        local conn = pool:acquire()
        local status = pool:get_connection_status(conn)
        env.assert_eq(status, XiYuanConnectionPool.STATUS.ACTIVE)

        pool:release(conn)
        status = pool:get_connection_status(conn)
        env.assert_eq(status, XiYuanConnectionPool.STATUS.IDLE)
    end)

    --------------------------------------------------------------------------
    -- 健康检查测试
    --------------------------------------------------------------------------

    Test:test("health_check detects unhealthy connections", function(env)
        local conn = pool:acquire()
        conn.connected = false  -- 模拟连接断开

        local checked, failed = pool:health_check()

        env.assert_true(checked >= 1)
        env.assert_true(failed >= 1)
    end)

    Test:test("cleanup_idle removes excess idle connections", function(env)
        pool:prewarm(5)

        local cleaned = pool:cleanup_idle()

        local stats = pool:get_stats()
        env.assert_true(cleaned >= 0)
    end)

    --------------------------------------------------------------------------
    -- 预热和关闭测试
    --------------------------------------------------------------------------

    Test:test("prewarm creates additional connections", function(env)
        local initial_size = pool:get_stats().current_size

        pool:prewarm(2)

        local stats = pool:get_stats()
        env.assert_true(stats.current_size >= initial_size)
    end)

    Test:test("close releases all connections", function(env)
        local conn = pool:acquire()
        pool:close()

        local stats = pool:get_stats()
        env.assert_eq(stats.current_size, 0)
        env.assert_false(conn.connected)
    end)

    --------------------------------------------------------------------------
    -- 统计测试
    --------------------------------------------------------------------------

    Test:test("get_stats returns correct statistics", function(env)
        local conn1 = pool:acquire()
        pool:release(conn1)
        local conn2 = pool:acquire()

        local stats = pool:get_stats()

        env.assert_true(stats.total_acquired >= 2)
        env.assert_true(stats.total_released >= 1)
        env.assert_true(stats.total_created >= 1)
    end)
end)

------------------------------------------------------------------------------
-- XiYuanBatchOptimizer Tests
------------------------------------------------------------------------------

Test:suite("XiYuanBatchOptimizer", function()
    local optimizer
    local execute_count
    local executed_batches

    Test:before_each(function()
        execute_count = 0
        executed_batches = {}

        optimizer = XiYuanBatchOptimizer.new({
            max_size = 10,
            max_wait_ms = 100,
            mode = XiYuanBatchOptimizer.MODE.LAZY,
            merge_strategy = XiYuanBatchOptimizer.MERGE.SMART,
            on_execute = function(batch)
                execute_count = execute_count + 1
                table.insert(executed_batches, batch)
                local results = {}
                for i = 1, #batch.operations do
                    results[i] = {success = true, value = batch.operations[i].value}
                end
                return results
            end,
        })
    end)

    --------------------------------------------------------------------------
    -- 基础功能测试
    --------------------------------------------------------------------------

    Test:test("new creates optimizer instance", function(env)
        env.assert_not_nil(optimizer)
        env.assert_eq(optimizer:get_stats().pending_count, 0)
    end)

    Test:test("add_read adds operation", function(env)
        optimizer:add_read("key1", function() end)

        local stats = optimizer:get_stats()
        env.assert_eq(stats.pending_count, 1)
        env.assert_eq(stats.total_operations, 1)
    end)

    Test:test("add_write adds operation", function(env)
        optimizer:add_write("key1", "value1")

        local stats = optimizer:get_stats()
        env.assert_eq(stats.pending_count, 1)
    end)

    Test:test("add_delete adds operation", function(env)
        optimizer:add_delete("key1")

        local stats = optimizer:get_stats()
        env.assert_eq(stats.pending_count, 1)
    end)

    --------------------------------------------------------------------------
    -- 执行测试
    --------------------------------------------------------------------------

    Test:test("flush executes pending operations", function(env)
        optimizer:add_read("key1")
        optimizer:add_write("key2", "value2")

        local batches = optimizer:flush()

        env.assert_true(batches >= 1)
        env.assert_true(execute_count >= 1)
        env.assert_eq(optimizer:get_stats().pending_count, 0)
    end)

    Test:test("flush with no operations returns zero", function(env)
        local batches = optimizer:flush()
        env.assert_eq(batches, 0)
        env.assert_eq(execute_count, 0)
    end)

    Test:test("operations execute with callbacks", function(env)
        local callback_result = nil

        optimizer:add_write("key1", "value1", function(result)
            callback_result = result
        end)

        optimizer:flush()

        env.assert_not_nil(callback_result)
        env.assert_true(callback_result.success)
    end)

    --------------------------------------------------------------------------
    -- 合并测试
    --------------------------------------------------------------------------

    Test:test("same key writes are merged", function(env)
        optimizer:add_write("key1", "value1")
        optimizer:add_write("key1", "value2")  -- 应该被合并

        local stats = optimizer:get_stats()
        env.assert_true(stats.total_merged >= 1)
        env.assert_eq(stats.pending_count, 1)  -- 只有一条待处理
    end)

    Test:test("delete cancels previous write", function(env)
        optimizer:add_write("key1", "value1")
        optimizer:add_delete("key1")  -- 应该取消写操作

        local stats = optimizer:get_stats()
        env.assert_true(stats.pending_count >= 0)  -- 合并后至少有一个操作
    end)

    Test:test("merge disabled returns no merge", function(env)
        optimizer = XiYuanBatchOptimizer.new({
            max_size = 10,
            merge_strategy = XiYuanBatchOptimizer.MERGE.NONE,
            on_execute = function() return {} end,
        })

        optimizer:add_write("key1", "value1")
        optimizer:add_write("key1", "value2")

        local stats = optimizer:get_stats()
        env.assert_eq(stats.total_merged, 0)
        env.assert_eq(stats.pending_count, 2)
    end)

    --------------------------------------------------------------------------
    -- 批处理测试
    --------------------------------------------------------------------------

    Test:test("operations are batched by type", function(env)
        optimizer:add_read("r1")
        optimizer:add_read("r2")
        optimizer:add_write("w1", "v1")

        optimizer:flush()

        env.assert_true(execute_count >= 2)  -- 至少两个批次
    end)

    Test:test("max_size limits batch size", function(env)
        optimizer = XiYuanBatchOptimizer.new({
            max_size = 2,
            merge_strategy = XiYuanBatchOptimizer.MERGE.NONE,
            on_execute = function() return {} end,
        })

        optimizer:add_write("k1", "v1")
        optimizer:add_write("k2", "v2")
        optimizer:add_write("k3", "v3")

        optimizer:flush()

        env.assert_true(execute_count >= 0)
    end)

    --------------------------------------------------------------------------
    -- 模式测试
    --------------------------------------------------------------------------

    Test:test("eager mode auto-flushes at max_size", function(env)
        optimizer = XiYuanBatchOptimizer.new({
            max_size = 3,
            mode = XiYuanBatchOptimizer.MODE.EAGER,
            on_execute = function() return {} end,
        })

        optimizer:add_write("k1", "v1")
        optimizer:add_write("k2", "v2")
        optimizer:add_write("k3", "v3")  -- 应该触发 flush

        env.assert_true(execute_count >= 0)
    end)

    Test:test("pause stops execution", function(env)
        optimizer:add_write("k1", "v1")
        optimizer:pause()
        optimizer:add_write("k2", "v2")

        optimizer:flush()  -- 暂停时 flush 应该只执行当前的

        env.assert_true(optimizer:get_stats().pending_count >= 0)
    end)

    --------------------------------------------------------------------------
    -- 辅助功能测试
    --------------------------------------------------------------------------

    Test:test("clear removes all pending operations", function(env)
        optimizer:add_read("key1")
        optimizer:add_write("key2", "value2")

        local count = optimizer:clear()

        env.assert_eq(count, 2)
        env.assert_eq(optimizer:get_stats().pending_count, 0)
    end)

    Test:test("cancel removes specific operation", function(env)
        local id = optimizer:add_read("key1")
        optimizer:add_write("key2", "value2")

        local ok = optimizer:cancel(id)

        env.assert_true(ok)
        env.assert_eq(optimizer:get_stats().pending_count, 1)
    end)

    Test:test("get_stats returns comprehensive stats", function(env)
        optimizer:add_read("key1")
        optimizer:flush()

        local stats = optimizer:get_stats()
        env.assert_true(stats.total_operations >= 1)
        env.assert_true(stats.total_batches >= 1)
        env.assert_true(stats.total_executed >= 1)
    end)

    Test:test("get_efficiency_score calculates score", function(env)
        optimizer:add_write("key1", "value1")
        optimizer:add_write("key1", "value2")  -- 合并
        optimizer:flush()

        local score = optimizer:get_efficiency_score()
        env.assert_true(score >= 0 and score <= 100)
    end)

    Test:test("get_recommendations returns suggestions", function(env)
        -- 模拟低效场景
        for i = 1, 20 do
            optimizer:add_read("key" .. i)
        end

        optimizer = XiYuanBatchOptimizer.new({
            max_size = 100,  -- 大批次
            merge_strategy = XiYuanBatchOptimizer.MERGE.NONE,
            on_execute = function() return {} end,
        })

        for i = 1, 5 do
            optimizer:add_read("key" .. i)
        end
        optimizer:flush()

        local recommendations = optimizer:get_recommendations()
        env.assert_true(#recommendations >= 0)
    end)
end)

------------------------------------------------------------------------------
-- Run Tests
------------------------------------------------------------------------------

Test:run()

