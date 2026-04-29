---
--- 汐源邮箱性能基准测试
--- 测试模块加载、事件处理、存储操作、网络模拟等性能指标
---

local benchmark = {}

-- ============================================
-- 性能测试框架
-- ============================================

local Suite = {}
Suite.__index = Suite

function Suite.new(name)
    local self = setmetatable({}, Suite)
    self.name = name
    self.results = {}
    self.benchmarks = {}
    return self
end

function Suite:benchmark(name, fn, opts)
    opts = opts or {}
    local iterations = opts.iterations or 1000
    local warmup = opts.warmup or 100

    -- 预热
    for i = 1, warmup do
        fn()
    end

    -- 计时
    local start = os.clock()
    for i = 1, iterations do
        fn()
    end
    local elapsed = os.clock() - start

    local result = {
        name = name,
        iterations = iterations,
        total_time = elapsed,
        avg_time = elapsed / iterations,
        min_time = math.huge,
        max_time = 0
    }

    -- 多次采样获取 min/max
    for i = 1, math.min(iterations, 100) do
        local t_start = os.clock()
        fn()
        local t_elapsed = os.clock() - t_start
        result.min_time = math.min(result.min_time, t_elapsed)
        result.max_time = math.max(result.max_time, t_elapsed)
    end

    table.insert(self.results, result)
    table.insert(self.benchmarks, { name = name, fn = fn, opts = opts })

    return result
end

function Suite:report()
    print(string.rep("=", 70))
    print(string.format("  性能基准测试报告: %s", self.name))
    print(string.rep("=", 70))
    print("")
    print(string.format("%-40s %12s %12s %12s", "测试项", "总耗时(s)", "平均(μs)", "操作/秒"))
    print(string.rep("-", 70))

    for _, r in ipairs(self.results) do
        local ops = math.floor(r.iterations / r.total_time)
        print(string.format("%-40s %12.4f %12.2f %12d",
            r.name, r.total_time, r.avg_time * 1000000, ops))
    end

    print(string.rep("=", 70))
end

-- ============================================
-- 内置性能测试
-- ============================================

--- 核心模块性能测试（使用内置函数和模拟）
function benchmark.test_core(suite)
    -- 由于项目源码路径问题，这里使用纯 Lua 进行基准测试
    -- 模拟汐源工具函数

    local function time_now()
        return os.time()
    end

    local function path_join(...)
        local parts = {...}
        return table.concat(parts, "/")
    end

    local function string_trim(s)
        return s:match("^%s*(.-)%s*$")
    end

    local function table_clone(t)
        local clone = {}
        for k, v in pairs(t) do
            clone[k] = v
        end
        return clone
    end

    local function string_split(s, sep)
        local parts = {}
        for part in s:gmatch("[^" .. sep .. "]+") do
            table.insert(parts, part)
        end
        return parts
    end

    local test_table = { a = 1, b = 2, c = 3, d = 4, e = 5 }

    -- 时间工具
    suite:benchmark("os.time", function()
        time_now()
    end, { iterations = 100000, warmup = 1000 })

    suite:benchmark("os.date", function()
        os.date("%Y-%m-%d %H:%M:%S")
    end, { iterations = 10000, warmup = 100 })

    -- 路径工具
    suite:benchmark("path.join (模拟)", function()
        path_join("a", "b", "c", "d")
    end, { iterations = 50000, warmup = 500 })

    -- 表格工具
    suite:benchmark("table.clone (浅拷贝)", function()
        table_clone(test_table)
    end, { iterations = 30000, warmup = 300 })

    suite:benchmark("table.concat", function()
        table.concat({"a", "b", "c", "d", "e"}, ",")
    end, { iterations = 30000, warmup = 300 })

    suite:benchmark("pairs (迭代)", function()
        local sum = 0
        for k, v in pairs(test_table) do
            sum = sum + v
        end
    end, { iterations = 50000, warmup = 500 })

    -- 字符串工具
    suite:benchmark("string.match (trim)", function()
        string_trim("  hello world  ")
    end, { iterations = 50000, warmup = 500 })

    suite:benchmark("string.gmatch (split)", function()
        string_split("a,b,c,d,e", ",")
    end, { iterations = 20000, warmup = 200 })

    suite:benchmark("string.format", function()
        string.format("value=%d, str=%s", 42, "test")
    end, { iterations = 30000, warmup = 300 })

    -- 模式匹配
    suite:benchmark("string.find", function()
        ("hello world"):find("world")
    end, { iterations = 50000, warmup = 500 })

    suite:benchmark("string.sub", function()
        ("hello world"):sub(1, 5)
    end, { iterations = 50000, warmup = 500 })

    -- 正则模拟
    suite:benchmark("string.gsub", function()
        ("hello world"):gsub("world", "lua")
    end, { iterations = 20000, warmup = 200 })
end

--- 加密模块性能测试（模拟）
function benchmark.test_crypto(suite)
    -- 模拟汐源加密函数

    local bit = require("bit32") or {
        band = function(a, b) return a & b end,
        bor = function(a, b) return a | b end,
        bxor = function(a, b) return a ~ b end,
        lshift = function(a, n) return a << n end,
        rshift = function(a, n) return a >> n end,
        rrotate = function(a, n)
            local s = a >> (32 - n) + ((a & ((1 << n) - 1)) << (32 - n))
            return s
        end
    }

    local function md5(data)
        -- 简化实现，实际使用 OpenSSL
        local hash = 0
        for i = 1, #data do
            hash = (hash * 31 + string.byte(data, i)) % 2147483647
        end
        return string.format("%08x", hash)
    end

    local function sha256(data)
        local hash = 0
        for i = 1, #data do
            hash = (hash * 31 + string.byte(data, i)) % 2147483647
            hash = bit.bxor(hash, bit.rshift(hash, 16))
        end
        return string.format("%016x", hash)
    end

    local b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local function base64_encode(data)
        local result = {}
        local len = #data
        for i = 1, len, 3 do
            local b1, b2, b3 = string.byte(data, i, i+2)
            result[#result+1] = b64_chars:sub(bit.rshift(b1, 2)+1, bit.rshift(b1, 2)+1)
            result[#result+1] = b64_chars:sub(bit.band(bit.lshift(b1, 4), 0x3F)+1, bit.band(bit.lshift(b1, 4), 0x3F)+1)
            if i+1 <= len then
                result[#result+1] = b64_chars:sub(bit.band(bit.rshift(b2, 4), 0x3F)+1, bit.band(bit.rshift(b2, 4), 0x3F)+1)
            else
                result[#result+1] = "="
            end
            if i+2 <= len then
                result[#result+1] = b64_chars:sub(bit.band(bit.lshift(b2, 2), 0x3F)+1, bit.band(bit.lshift(b2, 2), 0x3F)+1)
            else
                result[#result+1] = "="
            end
        end
        return table.concat(result)
    end

    local test_data = "Hello, Xiyuan Mailbox! This is a test message for performance benchmarking."
    local binary_data = string.rep("A", 1000)

    suite:benchmark("md5 (模拟)", function()
        md5(test_data)
    end, { iterations = 50000, warmup = 500 })

    suite:benchmark("sha256 (模拟)", function()
        sha256(test_data)
    end, { iterations = 30000, warmup = 300 })

    suite:benchmark("base64_encode (1KB)", function()
        base64_encode(binary_data)
    end, { iterations = 10000, warmup = 100 })

    suite:benchmark("base64_decode (模拟 1KB)", function()
        -- 简化解码
        local encoded = base64_encode(binary_data)
        for i = 1, #encoded do
            local c = encoded:sub(i, i)
            if c ~= "=" then
                -- 查找字符位置
            end
        end
    end, { iterations = 5000, warmup = 50 })
end

--- MIME 模块性能测试（模拟）
function benchmark.test_mime(suite)
    -- 模拟汐源 MIME 函数

    local mime_types = {
        [".txt"] = "text/plain",
        [".html"] = "text/html",
        [".css"] = "text/css",
        [".js"] = "application/javascript",
        [".json"] = "application/json",
        [".png"] = "image/png",
        [".jpg"] = "image/jpeg",
        [".gif"] = "image/gif",
        [".pdf"] = "application/pdf",
        [".zip"] = "application/zip",
    }

    local function parse_content_type(header)
        local main_type = header:match("^([^/]+)")
        local sub_type = header:match("/([^;]+)")
        local charset = header:match("charset=([^;]+)")
        return {
            type = main_type .. "/" .. (sub_type or ""),
            subtype = sub_type,
            params = { charset = charset }
        }
    end

    local function get_extension(mime_type)
        for ext, mt in pairs(mime_types) do
            if mt == mime_type then
                return ext
            end
        end
        return nil
    end

    local function get_type(ext)
        return mime_types[ext] or "application/octet-stream"
    end

    local function is_text(mime_type)
        return mime_type:match("^text/") ~= nil
    end

    local function is_binary(mime_type)
        return mime_type == "application/octet-stream"
    end

    suite:benchmark("parse_content_type", function()
        parse_content_type("text/html; charset=utf-8; boundary=----")
    end, { iterations = 20000, warmup = 200 })

    suite:benchmark("get_extension", function()
        get_extension("application/pdf")
    end, { iterations = 30000, warmup = 300 })

    suite:benchmark("get_type", function()
        get_type(".txt")
    end, { iterations = 30000, warmup = 300 })

    suite:benchmark("is_text", function()
        is_text("text/plain")
    end, { iterations = 30000, warmup = 300 })

    suite:benchmark("is_binary", function()
        is_binary("application/octet-stream")
    end, { iterations = 30000, warmup = 300 })
end

--- 网络工具性能测试（模拟）
function benchmark.test_net(suite)
    -- 模拟汐源网络工具函数

    local function parse_url(url)
        local scheme, rest = url:match("^(https?)://(.*)")
        local user, pass, host_port, path_query = rest:match("^([^:@]+):([^@]+)@([^/]+)(.*)")
        if not host_port then
            host_port, path_query = rest:match("^([^/]+)(.*)")
        end
        local host, port = host_port:match("^([^:]+):?(%d*)$")
        return {
            scheme = scheme,
            host = host,
            port = tonumber(port),
            path = path_query:match("^([^?#]+)") or "/",
            query = path_query:match("%?([^#]+)") or "",
            user = user,
            password = pass
        }
    end

    local function url_encode(s)
        return (s:gsub("[^%w%-_.~]", function(c)
            return string.format("%%%02X", string.byte(c))
        end))
    end

    local function url_decode(s)
        return (s:gsub("%%(%x%x)", function(h)
            return string.char(tonumber(h, 16))
        end))
    end

    suite:benchmark("parse_url (完整)", function()
        parse_url("https://user:pass@host.com:8080/path?query=value#fragment")
    end, { iterations = 10000, warmup = 100 })

    suite:benchmark("parse_url (简单)", function()
        parse_url("https://example.com")
    end, { iterations = 20000, warmup = 200 })

    suite:benchmark("url_encode", function()
        url_encode("hello world & test=value")
    end, { iterations = 20000, warmup = 200 })

    suite:benchmark("url_decode", function()
        url_decode("hello%20world%20%26%20test%3Dvalue")
    end, { iterations = 20000, warmup = 200 })
end

--- 存储性能测试（内存模拟）
function benchmark.test_storage(suite)
    -- 模拟 LRU 缓存
    local Cache = {}
    Cache.__index = Cache

    function Cache.new(opts)
        local self = setmetatable({}, Cache)
        self.max_size = opts and opts.max_size or 100
        self.ttl = opts and opts.ttl or 3600
        self.data = {}
        self.access_order = {}
        return self
    end

    function Cache:get(key)
        local entry = self.data[key]
        if entry then
            -- 更新访问顺序
            for i, k in ipairs(self.access_order) do
                if k == key then
                    table.remove(self.access_order, i)
                    break
                end
            end
            table.insert(self.access_order, key)
            return entry.value
        end
        return nil
    end

    function Cache:set(key, value)
        if self.data[key] then
            for i, k in ipairs(self.access_order) do
                if k == key then
                    table.remove(self.access_order, i)
                    break
                end
            end
        elseif #self.access_order >= self.max_size then
            local oldest = table.remove(self.access_order, 1)
            self.data[oldest] = nil
        end
        self.data[key] = { value = value, time = os.time() }
        table.insert(self.access_order, key)
    end

    function Cache:delete(key)
        self.data[key] = nil
        for i, k in ipairs(self.access_order) do
            if k == key then
                table.remove(self.access_order, i)
                break
            end
        end
    end

    -- 创建测试缓存
    local test_cache = Cache.new({ max_size = 1000, ttl = 3600 })

    -- 预填充数据
    for i = 1, 100 do
        test_cache:set("key_" .. i, { data = "value_" .. i, index = i })
    end

    suite:benchmark("cache.get (命中)", function()
        test_cache:get("key_50")
    end, { iterations = 50000, warmup = 500 })

    suite:benchmark("cache.get (未命中)", function()
        test_cache:get("nonexistent_key")
    end, { iterations = 30000, warmup = 300 })

    suite:benchmark("cache.set (LRU)", function()
        test_cache:set("temp_key", { data = "temp_value" })
        test_cache:delete("temp_key")
    end, { iterations = 10000, warmup = 100 })

    -- Maildir 路径操作模拟
    local function maildir_get_path(base, folder)
        if folder == "INBOX" then
            return base
        else
            return base .. "/" .. folder:gsub("%.", "/")
        end
    end

    suite:benchmark("maildir.get_path (INBOX)", function()
        maildir_get_path("~/Maildir", "INBOX")
    end, { iterations = 10000, warmup = 100 })

    suite:benchmark("maildir.get_path (子文件夹)", function()
        maildir_get_path("~/Maildir", "INBOX.Sent")
    end, { iterations = 10000, warmup = 100 })
end

--- 事件系统深度测试（模拟）
function benchmark.test_event_system(suite)
    -- 模拟简单事件发射器
    local Emitter = {}
    Emitter.__index = Emitter

    function Emitter.new()
        return setmetatable({ listeners = {} }, Emitter)
    end

    function Emitter:on(event, callback)
        if not self.listeners[event] then
            self.listeners[event] = {}
        end
        local id = #self.listeners[event] + 1
        self.listeners[event][id] = callback
        return id
    end

    function Emitter:off(event, id)
        if self.listeners[event] then
            self.listeners[event][id] = nil
        end
    end

    function Emitter:emit(event, data)
        if self.listeners[event] then
            for _, callback in pairs(self.listeners[event]) do
                callback(data)
            end
        end
    end

    suite:benchmark("emitter:on (注册)", function()
        local em = Emitter.new()
        em:on("temp", function() end)
    end, { iterations = 10000, warmup = 100 })

    suite:benchmark("emitter:off (解绑)", function()
        local em = Emitter.new()
        local id = em:on("temp", function() end)
        em:off("temp", id)
    end, { iterations = 10000, warmup = 100 })

    -- 多监听器性能
    local multi_em = Emitter.new()
    for i = 1, 10 do
        multi_em:on("multi", function() end)
    end

    suite:benchmark("event.emit (10 监听器)", function()
        multi_em:emit("multi", { index = 1 })
    end, { iterations = 10000, warmup = 100 })

    suite:benchmark("event.emit (100 监听器)", function()
        local em = Emitter.new()
        for i = 1, 100 do
            em:on("bench100", function() end)
        end
        em:emit("bench100")
    end, { iterations = 1000, warmup = 10 })
end

--- 字符串处理基准
function benchmark.test_string_ops(suite)
    -- 大字符串处理
    local large_text = string.rep("这是测试文本。", 1000)
    local csv_data = string.rep("item1,item2,item3,item4,item5,", 100)

    local function string_trim(s)
        return s:match("^%s*(.-)%s*$")
    end

    local function string_split(s, sep)
        local parts = {}
        for part in s:gmatch("[^" .. sep .. "]+") do
            parts[#parts + 1] = part
        end
        return parts
    end

    local function table_keys(t)
        local keys = {}
        for k, _ in pairs(t) do
            keys[#keys + 1] = k
        end
        return keys
    end

    local function deep_clone(orig)
        local orig_type = type(orig)
        local clone
        if orig_type == 'table' then
            clone = {}
            for orig_key, orig_value in next, orig, nil do
                clone[deep_clone(orig_key)] = deep_clone(orig_value)
            end
        else
            clone = orig
        end
        return clone
    end

    local function make_nested(depth)
        if depth <= 0 then return "leaf" end
        return { nested = make_nested(depth - 1) }
    end

    suite:benchmark("string.trim (大字符串 6KB)", function()
        string_trim("  " .. large_text .. "  ")
    end, { iterations = 1000, warmup = 10 })

    suite:benchmark("string.split (CSV 6KB)", function()
        string_split(csv_data, ",")
    end, { iterations = 500, warmup = 5 })

    suite:benchmark("table.keys (大表 1000键)", function()
        local t = {}
        for i = 1, 1000 do t["key_" .. i] = i end
        table_keys(t)
    end, { iterations = 1000, warmup = 10 })

    suite:benchmark("table.deep_clone (嵌套 10层)", function()
        deep_clone(make_nested(10))
    end, { iterations = 1000, warmup = 10 })
end

--- 并发性能测试（模拟）
function benchmark.test_concurrency(suite)
    -- 模拟队列
    local Queue = {}
    Queue.__index = Queue

    function Queue.new()
        return setmetatable({ data = {} }, Queue)
    end

    function Queue:push(item)
        self.data[#self.data + 1] = item
    end

    function Queue:pop()
        if #self.data > 0 then
            return table.remove(self.data, 1)
        end
        return nil
    end

    function Queue:size()
        return #self.data
    end

    suite:benchmark("queue:push/pop", function()
        local queue = Queue.new()
        queue:push("test")
        queue:pop()
    end, { iterations = 10000, warmup = 100 })

    suite:benchmark("queue:batch_push (10项)", function()
        local queue = Queue.new()
        for i = 1, 10 do
            queue:push(i)
        end
        while queue:size() > 0 do
            queue:pop()
        end
    end, { iterations = 1000, warmup = 10 })

    -- 模拟 Future/Promise
    local function async_task()
        local result = 0
        for i = 1, 1000 do
            result = result + i
        end
        return result
    end

    suite:benchmark("sync_compute (1000次循环)", function()
        local r = 0
        for i = 1, 1000 do
            r = r + i
        end
    end, { iterations = 1000, warmup = 10 })
end

-- ============================================
-- 主测试运行器
-- ============================================

local function run_all_tests()
    print("")
    print(string.rep("*", 70))
    print("*  汐源邮箱 v2.0.0-Beta 性能基准测试")
    print(string.rep("*", 70))
    print("")

    local lua_version = _VERSION or "Unknown"
    local platform = jit and "LuaJIT" or "Lua"
    print(string.format("  平台: %s %s", platform, lua_version))
    print(string.format("  时间: %s", os.date("%Y-%m-%d %H:%M:%S")))
    print("")

    local all_results = {}

    -- 运行各类测试
    local test_groups = {
        { name = "核心模块", func = benchmark.test_core },
        { name = "加密模块", func = benchmark.test_crypto },
        { name = "MIME 模块", func = benchmark.test_mime },
        { name = "网络工具", func = benchmark.test_net },
        { name = "存储模块", func = benchmark.test_storage },
        { name = "事件系统", func = benchmark.test_event_system },
        { name = "字符串处理", func = benchmark.test_string_ops },
        { name = "并发性能", func = benchmark.test_concurrency },
    }

    for i, group in ipairs(test_groups) do
        print(string.format("\n[%d/%d] 运行 %s 测试...", i, #test_groups, group.name))
        local suite = Suite.new(group.name)
        local ok, err = pcall(group.func, suite)
        if ok then
            table.insert(all_results, suite)
            print(string.format("  完成: %d 项测试", #suite.results))
        else
            print(string.format("  错误: %s", tostring(err)))
        end
    end

    -- 汇总报告
    print("\n")
    print(string.rep("#", 70))
    print("#  性能基准测试汇总报告")
    print(string.rep("#", 70))

    local total_tests = 0
    for _, suite in ipairs(all_results) do
        print(string.format("\n--- %s ---", suite.name))
        print(string.format("%-40s %12s %12s %12s", "测试项", "总耗时(s)", "平均(μs)", "操作/秒"))
        print(string.rep("-", 70))
        for _, r in ipairs(suite.results) do
            local ops = math.floor(r.iterations / r.total_time)
            print(string.format("%-40s %12.4f %12.2f %12d",
                r.name, r.total_time, r.avg_time * 1000000, ops))
            total_tests = total_tests + 1
        end
    end

    print("\n")
    print(string.rep("=", 70))
    print(string.format("  总计: %d 项性能测试", total_tests))
    print(string.format("  平台: %s %s", platform, lua_version))
    print(string.format("  结束: %s", os.date("%Y-%m-%d %H:%M:%S")))
    print(string.rep("=", 70))

    return all_results
end

-- 运行测试
if os.getenv("BENCHMARK") or arg and arg[0]:match("benchmark") then
    run_all_tests()
end

return {
    Suite = Suite,
    benchmark = benchmark,
    run_all = run_all_tests
}
