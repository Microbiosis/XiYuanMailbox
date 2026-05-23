--[[
benchmark.lua - XiYuan Mailbox 性能基准测试

汐源邮箱 - 潮汐之源，连接无限

测量核心模块的性能指标。
]]

package.path = package.path .. ";./src/?.lua;./src/?/init.lua"

local XiYuanTest = require("xiyan.test.XiYuanTest")
local Test = XiYuanTest.new({ verbose = true })

-- 加载被测试模块
local Strings = require("xiyan.core.XiYuanStrings")
local Base64 = require("xiyan.crypto.XiYuanBase64")
local MIME = require("xiyan.protocol.XiYuanMIME")

------------------------------------------------------------------------------
-- 基准测试工具
------------------------------------------------------------------------------

local Benchmark = {}

function Benchmark.run(name, fn, iterations)
    iterations = iterations or 1000

    -- 预热
    for i = 1, 100 do
        fn()
    end

    -- 计时
    local start = os.clock()
    for i = 1, iterations do
        fn()
    end
    local duration = os.clock() - start

    local ops_per_sec = iterations / duration
    local avg_time = (duration / iterations) * 1000000  -- 微秒

    return {
        name = name,
        iterations = iterations,
        duration = duration,
        ops_per_sec = ops_per_sec,
        avg_time_us = avg_time,
    }
end

function Benchmark.report(result)
    print(string.format("  %-40s %12.2f ops/s  %8.2f us/op",
        result.name, result.ops_per_sec, result.avg_time_us))
end

------------------------------------------------------------------------------
-- 基准测试套件
------------------------------------------------------------------------------

Test:suite("性能基准测试", function()

    ------------------------------------------------------------------------------
    -- 字符串操作基准测试
    ------------------------------------------------------------------------------

    Test:test("字符串操作", function(env)
        local Strings = require("xiyan.core").Strings

        print("\n>>> 字符串操作基准测试")

        local results = {}

        table.insert(results, Benchmark.run("is_valid_email (有效)", function()
            Strings.is_valid_email("user@example.com")
        end, 10000))

        table.insert(results, Benchmark.run("is_valid_email (无效)", function()
            Strings.is_valid_email("invalid-email")
        end, 10000))

        table.insert(results, Benchmark.run("trim (短字符串)", function()
            Strings.trim("  hello  ")
        end, 50000))

        table.insert(results, Benchmark.run("trim (长字符串)", function()
            Strings.trim("  " .. string.rep("a", 1000) .. "  ")
        end, 10000))

        table.insert(results, Benchmark.run("split (逗号分隔)", function()
            Strings.split("a,b,c,d,e,f,g,h,i,j", ",")
        end, 20000))

        table.insert(results, Benchmark.run("base64_encode (1KB)", function()
            Strings.base64_encode(string.rep("a", 1024))
        end, 5000))

        table.insert(results, Benchmark.run("base64_decode (1KB)", function()
            Strings.base64_decode(string.rep("YQ==", 256))
        end, 5000))

        table.insert(results, Benchmark.run("md5 (1KB)", function()
            Strings.md5(string.rep("a", 1024))
        end, 2000))

        table.insert(results, Benchmark.run("url_encode (特殊字符)", function()
            Strings.url_encode("hello world&foo=bar!@#$%")
        end, 10000))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 路径操作基准测试
    ------------------------------------------------------------------------------

    Test:test("路径操作", function(env)
        local Paths = require("xiyan.core").Paths

        print("\n>>> 路径操作基准测试")

        local results = {}

        table.insert(results, Benchmark.run("normalize (简单路径)", function()
            Paths.normalize("a/b/c")
        end, 50000))

        table.insert(results, Benchmark.run("normalize (复杂路径)", function()
            Paths.normalize("./a/../b/./c/../d")
        end, 20000))

        table.insert(results, Benchmark.run("basename", function()
            Paths.basename("/home/user/file.lua")
        end, 50000))

        table.insert(results, Benchmark.run("dirname", function()
            Paths.dirname("/home/user/file.lua")
        end, 50000))

        table.insert(results, Benchmark.run("extname", function()
            Paths.extname("file.tar.gz")
        end, 50000))

        table.insert(results, Benchmark.run("join (3 路径)", function()
            Paths.join("a", "b", "c")
        end, 50000))

        table.insert(results, Benchmark.run("is_absolute", function()
            Paths.is_absolute("/home/user/file")
        end, 100000))

        table.insert(results, Benchmark.run("expand_user", function()
            Paths.expand_user("~/.bashrc")
        end, 10000))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 表格操作基准测试
    ------------------------------------------------------------------------------

    Test:test("表格操作", function(env)
        local Utils = require("xiyan.core").Utils

        print("\n>>> 表格操作基准测试")

        local results = {}

        local test_table = { a = 1, b = 2, c = 3, d = 4, e = 5 }

        table.insert(results, Benchmark.run("table_clone (5 键)", function()
            Utils.table_clone(test_table)
        end, 10000))

        table.insert(results, Benchmark.run("table_deep_clone (嵌套)", function()
            Utils.table_deep_clone({ a = { b = { c = 1 } } })
        end, 5000))

        table.insert(results, Benchmark.run("table_keys (5 键)", function()
            Utils.table_keys(test_table)
        end, 10000))

        table.insert(results, Benchmark.run("table_merge", function()
            Utils.table_merge(test_table, { f = 6, g = 7 })
        end, 10000))

        table.insert(results, Benchmark.run("deep_compare (相同)", function()
            Utils.deep_compare(test_table, test_table)
        end, 10000))

        local array_table = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }
        table.insert(results, Benchmark.run("table_reverse (10 元素)", function()
            Utils.table_reverse(array_table)
        end, 10000))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- Base64 基准测试
    ------------------------------------------------------------------------------

    Test:test("Base64 编解码", function(env)
        local Base64 = require("xiyan.crypto").Base64

        print("\n>>> Base64 编解码基准测试")

        local results = {}

        -- 不同大小数据
        local sizes = { 64, 256, 1024, 4096, 16384 }

        for _, size in ipairs(sizes) do
            local data = string.rep("a", size)

            table.insert(results, Benchmark.run(string.format("encode (%dB)", size), function()
                Base64.encode(data)
            end, 1000))

            table.insert(results, Benchmark.run(string.format("decode (%dB)", size), function()
                Base64.decode(Base64.encode(data))
            end, 1000))
        end

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 缓存性能基准测试
    ------------------------------------------------------------------------------

    Test:test("缓存性能", function(env)
        local Cache = require("xiyan.storage").Cache

        print("\n>>> 缓存性能基准测试")

        local cache = Cache.new({
            max_size = 1000,
            ttl = 60,
        })

        -- 预填充
        for i = 1, 100 do
            cache:set("key" .. i, "value" .. i)
        end

        local results = {}

        table.insert(results, Benchmark.run("cache.get (命中)", function()
            cache:get("key50")
        end, 50000))

        table.insert(results, Benchmark.run("cache.get (未命中)", function()
            cache:get("nonexistent_key")
        end, 50000))

        table.insert(results, Benchmark.run("cache.set", function()
            cache:set("temp_key", "temp_value")
        end, 20000))

        table.insert(results, Benchmark.run("cache.has", function()
            cache:has("key50")
        end, 50000))

        table.insert(results, Benchmark.run("cache.delete", function()
            cache:delete("key50")
        end, 20000))

        -- 重新填充
        for i = 1, 100 do
            cache:set("key" .. i, "value" .. i)
        end

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- JSON 基准测试
    ------------------------------------------------------------------------------

    Test:test("JSON 序列化", function(env)
        local JSON = require("xiyan.core").JSON

        print("\n>>> JSON 序列化基准测试")

        local results = {}

        -- 小对象
        local small_obj = {
            name = "XiYuan",
            version = "3.0",
            active = true,
        }

        table.insert(results, Benchmark.run("JSON.encode (小对象)", function()
            JSON.encode(small_obj)
        end, 5000))

        table.insert(results, Benchmark.run("JSON.decode (小对象)", function()
            JSON.decode('{"name":"XiYuan","version":"3.0"}')
        end, 5000))

        -- 中等对象
        local medium_obj = {}
        for i = 1, 100 do
            medium_obj["key" .. i] = "value" .. i
        end

        table.insert(results, Benchmark.run("JSON.encode (100 键)", function()
            JSON.encode(medium_obj)
        end, 1000))

        -- 大数组
        local large_array = {}
        for i = 1, 1000 do
            table.insert(large_array, {
                id = i,
                name = "item" .. i,
                value = i * 10,
            })
        end

        table.insert(results, Benchmark.run("JSON.encode (1000 元素数组)", function()
            JSON.encode(large_array)
        end, 500))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 过滤器基准测试
    ------------------------------------------------------------------------------

    Test:test("邮件过滤器", function(env)
        local Filter = require("xiyan.service").Filter

        print("\n>>> 邮件过滤器基准测试")

        local filter = Filter.new()

        -- 创建规则
        for i = 1, 10 do
            filter:create_rule({
                name = "规则" .. i,
                conditions = {
                    { field = "subject", op = "contains", value = "test" },
                    { field = "from", op = "contains", value = "@example.com" },
                },
                actions = {
                    { type = "move", folder = "Test" },
                },
                enabled = true,
            })
        end

        local test_email = {
            uid = 1,
            from = "user@example.com",
            to = "me@xiyuan.com",
            subject = "Test email subject",
            body = "This is a test email body",
            date = os.time(),
            flags = "\\Seen",
            size = 1024,
        }

        local results = {}

        table.insert(results, Benchmark.run("filter.process (10 规则)", function()
            filter:process(test_email)
        end, 1000))

        table.insert(results, Benchmark.run("filter.match_rule (单规则)", function()
            local rule = filter:get_rule(1)
            if rule then
                filter:_match_conditions(rule, test_email)
            end
        end, 5000))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 线程视图基准测试
    ------------------------------------------------------------------------------

    Test:test("线程视图构建", function(env)
        local Thread = require("xiyan.service").Thread

        print("\n>>> 线程视图基准测试")

        -- 生成测试邮件
        local messages = {}
        for i = 1, 100 do
            table.insert(messages, {
                uid = i,
                subject = "Test Thread",
                from = "user@example.com",
                date = os.time() - (100 - i) * 3600,
                flags = "\\Seen",
                message_id = "<msg" .. i .. "@example.com>",
                headers = {
                    ["In-Reply-To"] = i > 1 and "<msg" .. (i - 1) .. "@example.com>" or nil,
                },
            })
        end

        local results = {}

        table.insert(results, Benchmark.run("thread.build (100 邮件)", function()
            local thread = Thread.new()
            thread:build(messages)
        end, 100))

        table.insert(results, Benchmark.run("thread.list_threads", function()
            local thread = Thread.new()
            thread:build(messages)
            thread:list_threads({ sort_by = "date" })
        end, 100))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 配置模块基准测试 (Lua → Rust 薄封装)
    ------------------------------------------------------------------------------

    Test:test("配置模块 (ext.config 委托)", function(env)
        print("\n>>> 配置模块基准测试 (Rust 委托)")

        local Config = require("xiyan.core.XiYuanConfig")
        local config = Config.new()

        local results = {}

        table.insert(results, Benchmark.run("config:set (简单键值)", function()
            config:set("test.key", "value")
        end, 10000))

        table.insert(results, Benchmark.run("config:get (命中)", function()
            config:get("test.key")
        end, 50000))

        table.insert(results, Benchmark.run("config:get (未命中)", function()
            config:get("nonexistent.key")
        end, 50000))

        table.insert(results, Benchmark.run("config:has", function()
            config:has("test.key")
        end, 50000))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 模板引擎基准测试 (已迁移到 Flutter, Lua 侧保留兼容)
    ------------------------------------------------------------------------------

    Test:test("模板引擎渲染", function(env)
        print("\n>>> 模板引擎基准测试")

        local TemplateEngine = require("xiyan.template.XiYuanTemplateEngine")
        local engine = TemplateEngine.new()

        local results = {}

        -- 简单变量替换
        table.insert(results, Benchmark.run("render (简单变量)", function()
            engine:render("Hello {{name}}, welcome to {{app}}!", {
                name = "User", app = "XiYuan"
            })
        end, 10000))

        -- 条件渲染
        table.insert(results, Benchmark.run("render (if 条件)", function()
            engine:render("{{#if show}}visible{{/if}}", { show = true })
        end, 10000))

        -- 循环渲染
        local items = {}
        for i = 1, 10 do items[i] = { name = "item" .. i } end
        table.insert(results, Benchmark.run("render (each 10 项)", function()
            engine:render("{{#each items as item}}{{item.name}},{{/each}}", { items = items })
        end, 1000))

        -- 嵌套路径
        table.insert(results, Benchmark.run("render (嵌套路径)", function()
            engine:render("{{user.profile.name}} ({{user.profile.email}})", {
                user = { profile = { name = "Test", email = "test@example.com" } }
            })
        end, 10000))

        -- HTML 转义
        table.insert(results, Benchmark.run("render (HTML 转义)", function()
            engine:render("{{content}}", {
                content = '<script>alert("xss")</script>'
            })
        end, 10000))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 日志模块基准测试 (Lua → Rust 薄封装)
    ------------------------------------------------------------------------------

    Test:test("日志模块 (ext.log 委托)", function(env)
        print("\n>>> 日志模块基准测试 (Rust 委托)")

        local Log = require("xiyan.core.XiYuanLog")
        local log = Log.new({ level = Log.LEVEL.WARN })

        local results = {}

        -- 被过滤的低级别日志（不应产生 I/O）
        table.insert(results, Benchmark.run("log:debug (被过滤)", function()
            log:debug("debug message")
        end, 50000))

        table.insert(results, Benchmark.run("log:info (被过滤)", function()
            log:info("info message")
        end, 50000))

        -- 格式化日志
        table.insert(results, Benchmark.run("log:warn (格式化)", function()
            log:warn("user %s logged in from %s", "admin", "192.168.1.1")
        end, 10000))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

    ------------------------------------------------------------------------------
    -- 加密工具基准测试 (Lua → Rust 薄封装)
    ------------------------------------------------------------------------------

    Test:test("加密工具 (ext.crypto 委托)", function(env)
        print("\n>>> 加密工具基准测试 (Rust 委托)")

        local CryptoUtils = require("xiyan.tools.XiYuanCryptoUtils")

        local results = {}

        table.insert(results, Benchmark.run("sha256 (短字符串)", function()
            CryptoUtils.sha256("hello world")
        end, 10000))

        table.insert(results, Benchmark.run("sha256 (1KB)", function()
            CryptoUtils.sha256(string.rep("a", 1024))
        end, 2000))

        table.insert(results, Benchmark.run("hmac_sha256", function()
            CryptoUtils.hmac_sha256("secret_key", "message")
        end, 5000))

        table.insert(results, Benchmark.run("base64_encode", function()
            CryptoUtils.base64_encode("hello world test data")
        end, 20000))

        table.insert(results, Benchmark.run("base64_decode", function()
            CryptoUtils.base64_decode("aGVsbG8gd29ybGQ=")
        end, 20000))

        table.insert(results, Benchmark.run("bytes_to_hex (32B)", function()
            CryptoUtils.bytes_to_hex(string.rep("\x41", 32))
        end, 20000))

        table.insert(results, Benchmark.run("hex_to_bytes (64 字符)", function()
            CryptoUtils.hex_to_bytes(string.rep("41", 32))
        end, 20000))

        print("\n结果:")
        for _, r in ipairs(results) do
            Benchmark.report(r)
        end
    end)

end)

------------------------------------------------------------------------------
-- 主函数
------------------------------------------------------------------------------

local function main()
    print("========================================")
    print("  XiYuan Mailbox 性能基准测试")
    print("========================================")
    print()
    print("Lua 版本: " .. _VERSION)
    print("时间: " .. os.date("%Y-%m-%d %H:%M:%S"))
    print()

    Test:run()

    print()
    print("========================================")
    print("  基准测试完成")
    print("========================================")
end

main()
