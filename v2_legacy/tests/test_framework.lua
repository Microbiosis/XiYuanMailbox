---
--- 汐源邮箱测试框架
---

local xiyuan_test = {}
local _M = xiyuan_test

_M._VERSION = "2.0.0"

-- ============================================
-- 测试统计
-- ============================================

_M.stats = {
    total = 0,      -- 总测试数
    passed = 0,     -- 通过数
    failed = 0,     -- 失败数
    skipped = 0,    -- 跳过数
    errors = 0,     -- 错误数
    start_time = 0, -- 开始时间
    end_time = 0,   -- 结束时间
}

-- ============================================
-- 测试套件
-- ============================================

_M.suites = {}

-- ============================================
-- 测试结果
-- ============================================

_M.results = {}

-- ============================================
-- 配置
-- ============================================

_M.config = {
    verbose = false,           -- 详细输出
    color = true,              -- 彩色输出
    stop_on_fail = false,      -- 失败时停止
    random_order = false,      -- 随机顺序
    filter = nil,              -- 过滤模式
    coverage = false,          -- 覆盖率
    timeout = 30,              -- 超时秒数
}

-- ============================================
-- 颜色定义
-- ============================================

_M.colors = {
    reset = "\27[0m",
    red = "\27[31m",
    green = "\27[32m",
    yellow = "\27[33m",
    blue = "\27[34m",
    magenta = "\27[35m",
    cyan = "\27[36m",
    white = "\27[37m",
    bold = "\27[1m",
    dim = "\27[2m",
}

-- ============================================
-- 工具函数
-- ============================================

function _M.color(name)
    if not _M.config.color then
        return ""
    end
    return _M.colors[name] or ""
end

function _M.printf(fmt, ...)
    print(string.format(fmt, ...))
end

function _M.get_time()
    local ok, socket = pcall(require, "socket")
    if ok then
        return socket.gettime()
    end
    -- fallback to os.time
    return os.time()
end

-- ============================================
-- 断言
-- ============================================

local Assert = {}

function Assert.equals(expected, actual, msg)
    if expected ~= actual then
        error(string.format(
            "%sExpected: %s\n%sActual:   %s",
            _M.color("red"),
            tostring(expected),
            _M.color("yellow"),
            tostring(actual)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.not_equals(unexpected, actual, msg)
    if unexpected == actual then
        error(string.format(
            "%sExpected: not %s\n%sActual:   %s",
            _M.color("red"),
            tostring(unexpected),
            _M.color("yellow"),
            tostring(actual)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.is_true(value, msg)
    if value ~= true then
        error(string.format(
            "%sExpected: true\n%sActual:   %s",
            _M.color("red"),
            _M.color("yellow"),
            tostring(value)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.is_false(value, msg)
    if value ~= false then
        error(string.format(
            "%sExpected: false\n%sActual:   %s",
            _M.color("red"),
            _M.color("yellow"),
            tostring(value)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.is_nil(value, msg)
    if value ~= nil then
        error(string.format(
            "%sExpected: nil\n%sActual:   %s",
            _M.color("red"),
            _M.color("yellow"),
            tostring(value)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.not_nil(value, msg)
    if value == nil then
        error(_M.color("red") .. "Expected: not nil" .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.is_number(value, msg)
    if type(value) ~= "number" then
        error(string.format(
            "%sExpected: number\n%sActual:   %s",
            _M.color("red"),
            _M.color("yellow"),
            type(value)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.is_string(value, msg)
    if type(value) ~= "string" then
        error(string.format(
            "%sExpected: string\n%sActual:   %s",
            _M.color("red"),
            _M.color("yellow"),
            type(value)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.is_table(value, msg)
    if type(value) ~= "table" then
        error(string.format(
            "%sExpected: table\n%sActual:   %s",
            _M.color("red"),
            _M.color("yellow"),
            type(value)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.is_function(value, msg)
    if type(value) ~= "function" then
        error(string.format(
            "%sExpected: function\n%sActual:   %s",
            _M.color("red"),
            _M.color("yellow"),
            type(value)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.contains(haystack, needle, msg)
    if type(haystack) == "string" then
        if not string.find(haystack, needle, 1, true) then
            error(string.format(
                "%sString does not contain: %s\n%sHaystack: %s",
                _M.color("red"),
                tostring(needle),
                _M.color("yellow"),
                tostring(haystack)
            ) .. (msg and ("\n" .. msg) or ""))
        end
    elseif type(haystack) == "table" then
        local found = false
        for _, v in ipairs(haystack) do
            if v == needle then
                found = true
                break
            end
        end
        if not found then
            error(string.format(
                "%sTable does not contain: %s",
                _M.color("red"),
                tostring(needle)
            ) .. (msg and ("\n" .. msg) or ""))
        end
    else
        error(_M.color("red") .. "contains() requires string or table")
    end
end

function Assert.not_contains(haystack, needle, msg)
    if type(haystack) == "string" then
        if string.find(haystack, needle, 1, true) then
            error(string.format(
                "%sString should not contain: %s\n%sHaystack: %s",
                _M.color("red"),
                tostring(needle),
                _M.color("yellow"),
                tostring(haystack)
            ) .. (msg and ("\n" .. msg) or ""))
        end
    elseif type(haystack) == "table" then
        for _, v in ipairs(haystack) do
            if v == needle then
                error(string.format(
                    "%sTable should not contain: %s",
                    _M.color("red"),
                    tostring(needle)
                ) .. (msg and ("\n" .. msg) or ""))
            end
        end
    end
end

function Assert.matches(pattern, value, msg)
    if type(pattern) ~= "string" or type(value) ~= "string" then
        error(_M.color("red") .. "matches() requires two strings")
    end
    if not string.match(value, pattern) then
        error(string.format(
            "%sPattern does not match: %s\n%sValue: %s",
            _M.color("red"),
            tostring(pattern),
            _M.color("yellow"),
            tostring(value)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.error(fn, msg)
    local ok, err = pcall(fn)
    if ok then
        error(_M.color("red") .. "Expected function to error, but it succeeded")
    end
    if msg and not string.find(err, msg, 1, true) then
        error(string.format(
            "%sError message does not match:\n%sExpected: %s\n%sActual:   %s",
            _M.color("red"),
            _M.color("green"),
            msg,
            _M.color("yellow"),
            err
        ))
    end
end

function Assert.near(expected, actual, tolerance, msg)
    tolerance = tolerance or 1e-10
    if type(expected) ~= "number" or type(actual) ~= "number" then
        error(_M.color("red") .. "near() requires two numbers")
    end
    if math.abs(expected - actual) > tolerance then
        error(string.format(
            "%sExpected: %s (±%s)\n%sActual:   %s",
            _M.color("red"),
            tostring(expected),
            tostring(tolerance),
            _M.color("yellow"),
            tostring(actual)
        ) .. (msg and ("\n" .. msg) or ""))
    end
end

function Assert.has_keys(table, keys, msg)
    Assert.is_table(table, msg)
    for _, key in ipairs(keys) do
        if table[key] == nil then
            error(string.format(
                "%sTable missing key: %s",
                _M.color("red"),
                tostring(key)
            ) .. (msg and ("\n" .. msg) or ""))
        end
    end
end

function Assert.same(expected, actual, msg)
    if type(expected) ~= "table" or type(actual) ~= "table" then
        error(_M.color("red") .. "same() requires two tables")
    end

    -- 比较键
    for k, v in pairs(expected) do
        if actual[k] == nil then
            error(string.format(
                "%sMissing key in actual: %s",
                _M.color("red"),
                tostring(k)
            ) .. (msg and ("\n" .. msg) or ""))
        end
        if type(v) == "table" and type(actual[k]) == "table" then
            -- 递归比较（简化版）
            local function deep_equal(t1, t2)
                if t1 == t2 then return true end
                if type(t1) ~= type(t2) then return false end
                for k1, v1 in pairs(t1) do
                    local v2 = t2[k1]
                    if v2 == nil then return false end
                    if type(v1) == "table" then
                        if not deep_equal(v1, v2) then return false end
                    elseif v1 ~= v2 then return false end
                end
                return true
            end
            if not deep_equal(v, actual[k]) then
                error(string.format(
                    "%sValue mismatch for key: %s",
                    _M.color("red"),
                    tostring(k)
                ) .. (msg and ("\n" .. msg) or ""))
            end
        elseif v ~= actual[k] then
            error(string.format(
                "%sValue mismatch for key: %s\n%sExpected: %s\n%sActual: %s",
                _M.color("red"),
                tostring(k),
                _M.color("green"),
                tostring(v),
                _M.color("yellow"),
                tostring(actual[k])
            ) .. (msg and ("\n" .. msg) or ""))
        end
    end
end

-- 导出断言
_M.assert = Assert

-- ============================================
-- 测试套件操作
-- ============================================

function _M.describe(name, fn)
    local suite = {
        name = name,
        fn = fn,
        tests = {},
        before_all = nil,
        after_all = nil,
        before_each = nil,
        after_each = nil,
    }
    table.insert(_M.suites, suite)
    -- Execute the suite function to register tests
    if fn then
        fn()
    end
    return suite
end

function _M.before_all(fn)
    local suite = _M.suites[#_M.suites]
    if suite then
        suite.before_all = fn
    end
end

function _M.after_all(fn)
    local suite = _M.suites[#_M.suites]
    if suite then
        suite.after_all = fn
    end
end

function _M.before_each(fn)
    local suite = _M.suites[#_M.suites]
    if suite then
        suite.before_each = fn
    end
end

function _M.after_each(fn)
    local suite = _M.suites[#_M.suites]
    if suite then
        suite.after_each = fn
    end
end

-- ============================================
-- 测试用例
-- ============================================

function _M.it(name, fn, skip)
    local suite = _M.suites[#_M.suites]
    if suite then
        table.insert(suite.tests, {
            name = name,
            fn = fn,
            skip = skip or false,
        })
    end
end

function _M.test(name, fn)
    _M.it(name, fn)
end

function _M.skip(name, fn)
    _M.it(name, fn or function() end, true)
end

function _M.pending(name)
    _M.it(name, function()
        error("PENDING: " .. name .. " not implemented")
    end, true)
end

-- ============================================
-- 钩子
-- ============================================

function _M.setup(fn)
    _M.before_all(fn)
end

function _M.teardown(fn)
    _M.after_all(fn)
end

-- ============================================
-- 运行测试
-- ============================================

function _M.run(options)
    options = options or {}
    for k, v in pairs(_M.config) do
        if options[k] ~= nil then
            _M.config[k] = options[k]
        end
    end

    -- 重置统计
    _M.stats = {
        total = 0,
        passed = 0,
        failed = 0,
        skipped = 0,
        errors = 0,
        start_time = _M.get_time(),
        end_time = 0,
    }

    -- 显示标题
    print("")
    print(_M.color("bold") .. "========================================" .. _M.color("reset"))
    print(_M.color("cyan") .. "  汐源邮箱测试套件" .. _M.color("reset"))
    print(_M.color("dim") .. "  XiYuan Mailbox Test Suite" .. _M.color("reset"))
    print(_M.color("bold") .. "========================================" .. _M.color("reset"))
    print("")

    -- 运行套件
    for _, suite in ipairs(_M.suites) do
        _M.run_suite(suite)
    end

    -- 显示总结
    _M.show_summary()
end

function _M.run_suite(suite)
    print(_M.color("bold") .. "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" .. _M.color("reset"))
    print(_M.color("blue") .. "  " .. suite.name .. _M.color("reset"))
    print(_M.color("dim") .. "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" .. _M.color("reset"))
    print("")

    -- 初始化环境
    local env = {}
    if suite.before_all then
        local ok, err = pcall(suite.before_all)
        if not ok then
            print(_M.color("red") .. "  ✗ before_all failed: " .. err .. _M.color("reset"))
            _M.stats.errors = _M.stats.errors + 1
            return
        end
    end

    -- 运行测试
    local stop = false
    for _, test in ipairs(suite.tests) do
        if stop then break end

        -- 检查过滤器
        if _M.config.filter then
            local pattern = _M.config.filter
            if not string.match(test.name, pattern) and not string.match(suite.name, pattern) then
                goto continue
            end
        end

        _M.stats.total = _M.stats.total + 1

        -- 检查跳过
        if test.skip then
            _M.stats.skipped = _M.stats.skipped + 1
            print(_M.color("dim") .. "  ○ " .. test.name .. " (skipped)" .. _M.color("reset"))
            goto continue
        end

        -- 显示测试名
        if _M.config.verbose then
            print(_M.color("white") .. "  ▶ " .. test.name .. _M.color("reset"))
        end

        -- 运行 before_each
        if suite.before_each then
            local ok, err = pcall(suite.before_each)
            if not ok then
                print(_M.color("red") .. "    before_each failed: " .. err .. _M.color("reset"))
                _M.stats.failed = _M.stats.failed + 1
                goto continue
            end
        end

        -- 运行测试
        local start_time = _M.get_time()
        local ok, err = pcall(test.fn)
        local elapsed = _M.get_time() - start_time

        -- 运行 after_each
        if suite.after_each then
            pcall(suite.after_each)
        end

        -- 检查结果
        if ok then
            _M.stats.passed = _M.stats.passed + 1
            if _M.config.verbose then
                print(_M.color("green") .. "    ✓ (" .. string.format("%.3fs", elapsed) .. ")" .. _M.color("reset"))
            else
                print(_M.color("green") .. "  ✓ " .. test.name .. _M.color("reset"))
            end
        else
            _M.stats.failed = _M.stats.failed + 1
            print(_M.color("red") .. "  ✗ " .. test.name .. _M.color("reset"))
            print(_M.color("dim") .. "    " .. tostring(err) .. _M.color("reset"))

            if _M.config.stop_on_fail then
                stop = true
            end
        end

        ::continue::
    end

    -- 清理环境
    if suite.after_all then
        pcall(suite.after_all)
    end

    print("")
end

function _M.show_summary()
    _M.stats.end_time = _M.get_time()
    local elapsed = _M.stats.end_time - _M.stats.start_time

    print(_M.color("bold") .. "========================================" .. _M.color("reset"))
    print(_M.color("bold") .. "  测试结果" .. _M.color("reset"))
    print(_M.color("bold") .. "========================================" .. _M.color("reset"))
    print("")

    -- 统计行
    local function stat_line(label, count, color)
        local max_count = math.max(_M.stats.total, 1)
        local bar_len = math.floor((count / max_count) * 40)
        local bar = string.rep("█", bar_len)
        print("  " .. string.format("%-10s", label) ..
              _M.color(color) .. bar .. _M.color("reset") ..
              " " .. _M.color(color) .. tostring(count) .. _M.color("reset"))
    end

    stat_line("通过", _M.stats.passed, "green")
    stat_line("失败", _M.stats.failed, "red")
    stat_line("跳过", _M.stats.skipped, "yellow")
    stat_line("错误", _M.stats.errors, "magenta")

    print("")
    print(string.format("  总计: %d  |  耗时: %.3fs",
        _M.stats.total, elapsed))
    print("")

    -- 结论
    if _M.stats.failed == 0 and _M.stats.errors == 0 then
        print(_M.color("green") .. "  ✓ 所有测试通过！" .. _M.color("reset"))
    else
        print(_M.color("red") .. "  ✗ 有测试失败" .. _M.color("reset"))
    end

    print("")
end

-- ============================================
-- 便捷方法
-- ============================================

_M.describe("Test Framework", function()
    _M.test("assert equals", function()
        Assert.equals(1, 1)
        Assert.equals("hello", "hello")
    end)

    _M.test("assert contains", function()
        Assert.contains("hello world", "world")
        Assert.contains({1, 2, 3}, 2)
    end)

    _M.test("assert matches", function()
        Assert.matches("^hello", "hello world")
    end)

    _M.test("assert error", function()
        Assert.error(function()
            error("test error")
        end)
    end)
end)

-- 导出断言到 _M
_M.assert = Assert

return _M
