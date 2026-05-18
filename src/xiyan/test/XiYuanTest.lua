--[[
XiYuanTest - XiYuan Mailbox 测试框架

汐源邮箱 - 潮汐之源，连接无限

提供单元测试、集成测试、Mock 等测试功能。
]]

------------------------------------------------------------------------------
-- io.popen 安全包装（确保测试环境也能正常工作）
------------------------------------------------------------------------------

if io.popen then
    local _original_popen = io.popen
    io.popen = function(cmd, mode)
        local ok, result = pcall(_original_popen, cmd, mode)
        if ok and result then
            return result
        end
        return nil
    end
end

-- table.create polyfill（部分 Lua 5.4 构建未包含此函数）
if not table.create then
    table.create = function(narr, nrec)
        local t = {}
        if narr and narr > 0 then
            for i = 1, narr do
                t[i] = nrec or 0
            end
        end
        return t
    end
end

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanTest = {}
XiYuanTest.__index = XiYuanTest

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 测试状态
local TEST_STATUS = {
    PASSED = "passed",
    FAILED = "failed",
    SKIPPED = "skipped",
    ERROR = "error",
}

--- 断言类型
local ASSERT_TYPES = {
    EQ = "eq",
    NE = "ne",
    LT = "lt",
    LE = "le",
    GT = "gt",
    GE = "ge",
    TRUE = "true",
    FALSE = "false",
    NIL = "nil",
    NOT_NIL = "not_nil",
    TYPE = "type",
    MATCH = "match",
    ERROR = "error",
}

--- 默认配置
local DEFAULTS = {
    verbose = true,
    stop_on_failure = false,
    show_traceback = true,
    color_output = true,
    test_timeout = 30,
    coverage_enabled = false,
}

------------------------------------------------------------------------------
-- 测试结果
------------------------------------------------------------------------------

---@class TestResult
---@field name string 测试名称
---@field status string 状态
---@field duration number 耗时(秒)
---@field message string 错误信息
---@field traceback string 堆栈跟踪
---@field assertions number 断言数

---@class TestSuiteResult
---@field name string 测试套件名称
---@field passed number 通过数
---@field failed number 失败数
---@field skipped number 跳过数
---@field errors number 错误数
---@field duration number 总耗时
---@field tests table 测试结果列表

------------------------------------------------------------------------------
-- XiYuanTest 实现
------------------------------------------------------------------------------

--- 创建测试框架 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanTest 测试框架 @en Create new instance
function XiYuanTest.new(options)
    local self = setmetatable({}, XiYuanTest)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 测试套件
    self._suites = {}

    -- 当前测试
    self._current_suite = nil
    self._current_test = nil

    -- 结果
    self._results = {}
    self._total_passed = 0
    self._total_failed = 0
    self._total_skipped = 0
    self._total_errors = 0

    -- Mock 存储
    self._mocks = {}

    -- 钩子
    self._before_all = nil
    self._before_each = nil
    self._after_all = nil
    self._after_each = nil

    return self
end

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

--- 创建测试套件
-- @function suite
-- @tparam string name 套件名称
-- @tparam[opt] function fn 套件函数
-- @treturn XiYuanTest self
function XiYuanTest:suite(name, fn)
    local suite = {
        name = name,
        tests = {},
        before_all = nil,
        before_each = nil,
        after_all = nil,
        after_each = nil,
        results = {},
        passed = 0,
        failed = 0,
        skipped = 0,
        errors = 0,
        duration = 0,
    }

    table.insert(self._suites, suite)
    self._current_suite = suite

    if fn then
        fn()
    end

    return self
end

--- 添加测试
-- @function test
-- @tparam string name 测试名称 @en Test
-- @tparam function fn 测试函数
-- @tparam[opt] table options 选项
function XiYuanTest:test(name, fn, options)
    options = options or {}

    if not self._current_suite then
        self:suite("Default")
    end

    table.insert(self._current_suite.tests, {
        name = name,
        fn = fn,
        options = options,
        skip = options.skip or false,
        skip_reason = options.skip_reason or nil,
        timeout = options.timeout or self._options.test_timeout,
        tags = options.tags or {},
    })
end

--- 设置前置钩子
-- @function before_all
-- @tparam function fn 钩子函数
function XiYuanTest:before_all(fn)
    if self._current_suite then
        self._current_suite.before_all = fn
    end
end

--- 设置每个测试前置钩子 @en Before each
-- @function before_each
-- @tparam function fn 钩子函数
function XiYuanTest:before_each(fn)
    if self._current_suite then
        self._current_suite.before_each = fn
    end
end

--- 设置后置钩子
-- @function after_all
-- @tparam function fn 钩子函数
function XiYuanTest:after_all(fn)
    if self._current_suite then
        self._current_suite.after_all = fn
    end
end

--- 设置每个测试后置钩子 @en After each
-- @function after_each
-- @tparam function fn 钩子函数
function XiYuanTest:after_each(fn)
    if self._current_suite then
        self._current_suite.after_each = fn
    end
end

------------------------------------------------------------------------------
-- 运行测试
------------------------------------------------------------------------------

--- 运行所有测试 @en Run
-- @function run @en Run
-- @tparam[opt] table options 运行选项 @en Run
-- @treturn table 测试结果 @en Run
function XiYuanTest:run(options)
    options = options or {}

    local start_time = os.time()

    self:_print_header()

    for _, suite in ipairs(self._suites) do
        self:_run_suite(suite, options)
    end

    local duration = os.time() - start_time

    return self:_print_summary(duration)
end

--- 运行单个测试套件
function XiYuanTest:_run_suite(suite, options)
    self:_print_suite_header(suite.name)

    -- 前置钩子
    if suite.before_all then
        local ok, err = pcall(suite.before_all)
        if not ok then
            self:_print_error("before_all hook failed: " .. tostring(err))
            return
        end
    end

    local suite_start = os.time()

    for _, test in ipairs(suite.tests) do
        self:_run_test(suite, test)
    end

    suite.duration = os.time() - suite_start

    -- 后置钩子
    if suite.after_all then
        local ok, err = pcall(suite.after_all)
        if not ok then
            self:_print_error("after_all hook failed: " .. tostring(err))
        end
    end
end

--- 运行单个测试
function XiYuanTest:_run_test(suite, test)
    local result = {
        name = test.name,
        status = TEST_STATUS.PASSED,
        duration = 0,
        message = nil,
        traceback = nil,
        assertions = 0,
    }

    local start_time = os.clock()

    -- 检查跳过
    if test.skip then
        result.status = TEST_STATUS.SKIPPED
        result.message = test.skip_reason or "skipped"
        self:_print_skipped(test.name, test.skip_reason)
        table.insert(suite.results, result)
        suite.skipped = suite.skipped + 1
        self._total_skipped = self._total_skipped + 1
        return
    end

    -- 每个测试前置钩子
    if suite.before_each then
        local ok, err = pcall(suite.before_each)
        if not ok then
            result.status = TEST_STATUS.ERROR
            result.message = "before_each hook failed: " .. tostring(err)
            self:_print_error(test.name, result.message)
            table.insert(suite.results, result)
            suite.errors = suite.errors + 1
            self._total_errors = self._total_errors + 1
            return
        end
    end

    -- 运行测试
    local test_env = self:_create_test_env(suite)

    local ok, err = pcall(function()
        test.fn(test_env)
    end)

    result.duration = os.clock() - start_time
    result.assertions = test_env._assertions

    if not ok then
        -- 检查是否是 skip 信号
        if type(err) == "table" and err._skip then
            result.status = TEST_STATUS.SKIPPED
            result.message = err._reason or "skipped"
            self:_print_skipped(test.name, err._reason)
            suite.skipped = suite.skipped + 1
            self._total_skipped = self._total_skipped + 1
        else
            result.status = TEST_STATUS.FAILED
            result.message = tostring(err)
            if self._options.show_traceback then
                result.traceback = debug.traceback(err, 2)
            end

            self:_print_failure(test.name, result.message)

            suite.failed = suite.failed + 1
            self._total_failed = self._total_failed + 1

            if self._options.stop_on_failure then
                error("stop_on_failure")
            end
        end
    else
        self:_print_success(test.name, result.duration)

        suite.passed = suite.passed + 1
        self._total_passed = self._total_passed + 1
    end

    -- 每个测试后置钩子
    if suite.after_each then
        pcall(suite.after_each)
    end

    -- 清理 Mock
    self:_cleanup_mocks()

    table.insert(suite.results, result)
end

--- 创建测试环境
function XiYuanTest:_create_test_env(suite)
    local env = {
        _assertions = 0,
        _mocks = {},
    }

    -- 断言方法
    for name, func in pairs(self:_get_assertions()) do
        env[name] = function(...)
            env._assertions = env._assertions + 1
            return func(...)
        end
    end

    -- Mock 方法
    env.mock = function(target, method, implementation)
        return self:_create_mock(target, method, implementation)
    end

    env.spy = function(target, method)
        return self:_create_spy(target, method)
    end

    env.stub = function(target, method)
        return self:_create_stub(target, method)
    end

    env.restore = function()
        self:_cleanup_mocks()
    end

    -- 辅助方法
    env.skip = function(reason)
        error({ _skip = true, _reason = reason })
    end

    env.sleep = function(seconds)
        -- 简化的 sleep 实现
        local start = os.clock()
        while os.clock() - start < seconds do
            -- 空循环
        end
    end

    return env
end

------------------------------------------------------------------------------
-- 断言
------------------------------------------------------------------------------

function XiYuanTest:_get_assertions()
    return {
        -- 相等
        assert_eq = function(a, b, msg)
            msg = msg or string.format("expected %s, got %s", tostring(b), tostring(a))
            if a ~= b then
                error(msg)
            end
        end,

        assert_ne = function(a, b, msg)
            msg = msg or string.format("expected not %s", tostring(b))
            if a == b then
                error(msg)
            end
        end,

        -- 比较
        assert_lt = function(a, b, msg)
            msg = msg or string.format("expected %s < %s", tostring(a), tostring(b))
            if not (a < b) then
                error(msg)
            end
        end,

        assert_le = function(a, b, msg)
            msg = msg or string.format("expected %s <= %s", tostring(a), tostring(b))
            if not (a <= b) then
                error(msg)
            end
        end,

        assert_gt = function(a, b, msg)
            msg = msg or string.format("expected %s > %s", tostring(a), tostring(b))
            if not (a > b) then
                error(msg)
            end
        end,

        assert_ge = function(a, b, msg)
            msg = msg or string.format("expected %s >= %s", tostring(a), tostring(b))
            if not (a >= b) then
                error(msg)
            end
        end,

        -- 类型
        assert_true = function(a, msg)
            msg = msg or "expected true"
            if a ~= true then
                error(msg)
            end
        end,

        assert_false = function(a, msg)
            msg = msg or "expected false"
            if a ~= false then
                error(msg)
            end
        end,

        assert_nil = function(a, msg)
            msg = msg or "expected nil"
            if a ~= nil then
                error(msg)
            end
        end,

        assert_not_nil = function(a, msg)
            msg = msg or "expected not nil"
            if a == nil then
                error(msg)
            end
        end,

        assert_type = function(a, expected_type, msg)
            local actual_type = type(a)
            msg = msg or string.format("expected type %s, got %s", expected_type, actual_type)
            if actual_type ~= expected_type then
                error(msg)
            end
        end,

        assert_number = function(a, msg)
            msg = msg or string.format("expected number, got %s", type(a))
            if type(a) ~= "number" then
                error(msg)
            end
        end,

        -- 字符串
        assert_match = function(pattern, str, msg)
            msg = msg or string.format("expected '%s' to match '%s'", tostring(str), tostring(pattern))
            if not string.find(str, pattern) then
                error(msg)
            end
        end,

        assert_not_match = function(pattern, str, msg)
            msg = msg or string.format("expected '%s' not to match '%s'", tostring(str), tostring(pattern))
            if string.find(str, pattern) then
                error(msg)
            end
        end,

        -- 表
        assert_table_eq = function(a, b, msg)
            msg = msg or "tables are not equal"
            if type(a) ~= "table" or type(b) ~= "table" then
                error(msg)
            end

            -- 检查键
            for k, v in pairs(a) do
                if b[k] ~= v then
                    error(string.format("%s: expected %s, got %s", tostring(k), tostring(v), tostring(b[k])))
                end
            end

            for k, v in pairs(b) do
                if a[k] ~= v then
                    error(string.format("%s: expected %s, got %s", tostring(k), tostring(v), tostring(a[k])))
                end
            end
        end,

        assert_count = function(expected, tbl, msg)
            msg = msg or "count mismatch"
            local count = 0
            for _ in pairs(tbl) do
                count = count + 1
            end
            if count ~= expected then
                error(string.format("%s: expected %d, got %d", msg, expected, count))
            end
        end,

        -- 错误
        assert_error = function(fn, msg)
            msg = msg or "expected error"
            local ok, err = pcall(fn)
            if ok then
                error(msg)
            end
        end,

        assert_no_error = function(fn, msg)
            msg = msg or "unexpected error"
            local ok, err = pcall(fn)
            if not ok then
                error(msg .. ": " .. tostring(err))
            end
        end,

        -- 浮点
        assert_almost_eq = function(a, b, epsilon, msg)
            epsilon = epsilon or 0.0001
            msg = msg or string.format("expected ~%s, got %s", tostring(b), tostring(a))
            if math.abs(a - b) > epsilon then
                error(msg)
            end
        end,

        -- 自定义
        assert = function(condition, msg)
            msg = msg or "assertion failed"
            if not condition then
                error(msg)
            end
        end,
    }
end

------------------------------------------------------------------------------
-- Mock/Spy/Stub
------------------------------------------------------------------------------

--- 创建 Mock
function XiYuanTest:_create_mock(target, method, implementation)
    local mock = {
        target = target,
        method = method,
        original = target[method],
        calls = {},
        implementation = implementation,
    }

    target[method] = function(...)
        local args = {...}
        table.insert(mock.calls, args)

        if mock.implementation then
            return mock.implementation(table.unpack(args))
        else
            return mock.returns
        end
    end

    table.insert(self._mocks, mock)
    return mock
end

--- 创建 Spy
function XiYuanTest:_create_spy(target, method)
    local original = target[method]
    local calls = {}

    target[method] = function(...)
        local args = {...}
        table.insert(calls, args)
        return original(table.unpack(args))
    end

    local spy = {
        target = target,
        method = method,
        original = original,
        calls = calls,
    }

    table.insert(self._mocks, spy)
    return spy
end

--- 创建 Stub
function XiYuanTest:_create_stub(target, method)
    local stub = self:_create_mock(target, method)
    stub.returns = nil
    return stub
end

--- 清理 Mock
function XiYuanTest:_cleanup_mocks()
    for _, mock in ipairs(self._mocks) do
        mock.target[mock.method] = mock.original
    end
    self._mocks = {}
end

------------------------------------------------------------------------------
-- 输出
------------------------------------------------------------------------------

function XiYuanTest:_print_header()
    if self._options.verbose then
        print("\n========================================")
        print("  XiYuan Mailbox Test Suite")
        print("========================================\n")
    end
end

function XiYuanTest:_print_suite_header(name)
    if self._options.verbose then
        print(string.format("\n%s\n", name))
    end
end

function XiYuanTest:_print_success(name, duration)
    if self._options.verbose then
        local icon = self._options.color_output and "\027[32m✓\027[0m" or "✓"
        print(string.format("  %s %s (%.3fs)", icon, name, duration))
    end
end

function XiYuanTest:_print_failure(name, message)
    local icon = self._options.color_output and "\027[31m✗\027[0m" or "✗"
    print(string.format("  %s %s", icon, name))
    print(string.format("    %s", message))
end

function XiYuanTest:_print_skipped(name, reason)
    if self._options.verbose then
        local icon = self._options.color_output and "\027[33m⊘\027[0m" or "⊘"
        print(string.format("  %s %s (skipped%s)", icon, name, reason and ": " .. reason or ""))
    end
end

function XiYuanTest:_print_error(name, message)
    local icon = self._options.color_output and "\027[35m!\027[0m" or "!"
    print(string.format("  %s %s", icon, name))
    print(string.format("    %s", message))
end

function XiYuanTest:_print_summary(duration)
    local total = self._total_passed + self._total_failed + self._total_skipped + self._total_errors

    print("\n========================================")
    print(string.format("  Results: %d tests, %d passed, %d failed, %d skipped, %d errors",
        total, self._total_passed, self._total_failed, self._total_skipped, self._total_errors))
    print(string.format("  Duration: %.3fs", duration))
    print("========================================\n")

    local result = {
        passed = self._total_passed,
        failed = self._total_failed,
        skipped = self._total_skipped,
        errors = self._total_errors,
        total = total,
        duration = duration,
        success = (self._total_failed == 0 and self._total_errors == 0),
    }

    return result
end

------------------------------------------------------------------------------
-- 便捷方法
------------------------------------------------------------------------------

--- 简洁断言
local function setup_short_assertions(t)
    for name, func in pairs(t._assertions) do
        local short_name = name:gsub("assert_", "")
        t[short_name] = func
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

-- 返回一个新实例
return XiYuanTest.new({
    verbose = true,
    color_output = true,
})
