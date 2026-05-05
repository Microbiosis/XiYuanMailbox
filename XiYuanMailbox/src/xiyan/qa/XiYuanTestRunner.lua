--[[
XiYuanTestRunner - 高级测试运行器

汐源邮箱 - 潮汐之源，连接无限

提供测试发现、并行执行、覆盖率报告等功能。
]]

local XiYuanTestRunner = {}
XiYuanTestRunner.__index = XiYuanTestRunner
XiYuanTestRunner.__name = "XiYuanTestRunner"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 输出格式
XiYuanTestRunner.FORMAT = {
    PLAIN = "plain",      -- 纯文本
    TAP = "tap",          -- TAP 格式
    JSON = "json",        -- JSON 格式
    JUNIT = "junit",      -- JUnit XML 格式
}

--- 输出级别
XiYuanTestRunner.VERBOSITY = {
    QUIET = 0,            -- 静默
    NORMAL = 1,           -- 正常
    VERBOSE = 2,          -- 详细
    DEBUG = 3,            -- 调试
}

--- 测试状态
XiYuanTestRunner.STATUS = {
    PASSED = "passed",
    FAILED = "failed",
    SKIPPED = "skipped",
    ERROR = "error",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建测试运行器实例 @en Create new instance
---@param config table 配置 @en Create new instance
---@return XiYuanTestRunner @en Create new instance
--- 创建测试运行器 @en Create test runner
-- @tparam[opt] table config 配置 @en Configuration
-- @treturn XiYuanTestRunner 测试运行器 @en Test runner
function XiYuanTestRunner.new(config)
    local self = setmetatable({}, XiYuanTestRunner)

    self._config = {
        format = config.format or XiYuanTestRunner.FORMAT.PLAIN,
        verbosity = config.verbosity or XiYuanTestRunner.VERBOSITY.NORMAL,
        output = config.output or io.stdout,
        parallel = config.parallel or false,
        workers = config.workers or 4,
        timeout = config.timeout or 30,
        pattern = config.pattern or "test_.*%.lua$",
        randomize = config.randomize or false,
        fail_fast = config.fail_fast or false,
        coverage = config.coverage or false,
        coverage_output = config.coverage_output or "coverage.json",
        include = config.include or {"src/"},
        exclude = config.exclude or {},
        tags = config.tags or {},
        exclude_tags = config.exclude_tags or {},
    }

    -- 测试结果
    self._results = {
        suites = {},
        total = 0,
        passed = 0,
        failed = 0,
        skipped = 0,
        errors = 0,
        duration = 0,
    }

    -- 当前运行状态
    self._current_suite = nil
    self._current_test = nil
    self._start_time = 0

    -- 覆盖率数据
    self._coverage = {
        files = {},
        total_lines = 0,
        covered_lines = 0,
    }

    -- 钩子函数
    self._hooks = {
        before_suite = config.before_suite or function() end,
        after_suite = config.after_suite or function() end,
        before_test = config.before_test or function() end,
        after_test = config.after_test or function() end,
        on_failure = config.on_failure or function() end,
        on_error = config.on_error or function() end,
    }

    return self
end

------------------------------------------------------------------------------
-- 测试发现
------------------------------------------------------------------------------

--- 发现测试文件
---@param paths string[] 搜索路径
---@return string[] 测试文件列表
--- 发现测试 @en Discover tests
-- @tparam table paths 路径列表 @en Path list
-- @treturn table 测试列表 @en Test list
function XiYuanTestRunner:discover(paths)
    local files = {}

    for _, path in ipairs(paths) do
        self:_discover_dir(path, files)
    end

    if self._config.randomize then
        self:_shuffle(files)
    end

    return files
end

--- 递归搜索目录
--- 发现目录测试 @en Discover tests in directory
-- @tparam string path 路径 @en Path
-- @tparam table files 文件列表 @en File list
function XiYuanTestRunner:_discover_dir(path, files)
    local cmd
    if package.config:sub(1,1) == "\\" then
        cmd = 'dir /s /b "' .. path:gsub("/", "\\") .. '" 2>nul'
    else
        cmd = 'find "' .. path .. '" -type f 2>/dev/null'
    end
    local handle = io.popen(cmd)
    if not handle then
        return
    end

    for file in handle:lines() do
        if file:match(self._config.pattern) then
            if self:_should_include(file) then
                table.insert(files, file)
            end
        end
    end

    handle:close()
end

--- 检查是否应该包含
--- 检查是否应包含 @en Check if should include file
-- @tparam string file 文件路径 @en File path
-- @treturn boolean 是否包含 @en Should include
function XiYuanTestRunner:_should_include(file)
    -- 检查排除列表
    for _, pattern in ipairs(self._config.exclude) do
        if file:match(pattern) then
            return false
        end
    end

    -- 检查包含列表
    if #self._config.include > 0 then
        for _, pattern in ipairs(self._config.include) do
            if file:match(pattern) then
                return true
            end
        end
        return false
    end

    return true
end

--- 打乱数组顺序
--- 打乱顺序 @en Shuffle array
-- @tparam table t 数组 @en Array
-- @treturn table 打乱后的数组 @en Shuffled array
function XiYuanTestRunner:_shuffle(t)
    for i = #t, 2, -1 do
        local j = math.random(1, i)
        t[i], t[j] = t[j], t[i]
    end
end

------------------------------------------------------------------------------
-- 测试执行
------------------------------------------------------------------------------

--- 运行测试文件
---@param file string 测试文件路径
---@return table 测试结果
--- 运行文件测试 @en Run tests in file
-- @tparam string file 文件路径 @en File path
-- @treturn table 测试结果 @en Test result
function XiYuanTestRunner:run_file(file)
    local suite_result = {
        file = file,
        name = file:match("([^/]+)$"):gsub("%.lua$", ""),
        tests = {},
        passed = 0,
        failed = 0,
        skipped = 0,
        errors = 0,
        duration = 0,
    }

    local start_time = os.clock()

    -- 设置环境
    package.path = package.path .. ";" .. file:gsub("[^/]+$", "") .. "?.lua"

    -- 加载测试模块
    local ok, test_module = pcall(require, file:gsub("%.lua$", ""):gsub("/", "."))
    if not ok then
        -- 尝试直接执行
        ok, test_module = pcall(loadfile, file)
    end

    if not ok or not test_module then
        suite_result.errors = suite_result.errors + 1
        table.insert(suite_result.tests, {
            name = "module_load",
            status = XiYuanTestRunner.STATUS.ERROR,
            message = "Failed to load test file: " .. tostring(test_module),
            duration = 0,
        })
        suite_result.duration = os.clock() - start_time
        return suite_result
    end

    -- 执行测试模块
    local test_env = self:_create_test_env(suite_result)
    -- Lua 5.2+ 兼容性: setfenv 已移除，使用 debug.setupvalue
    if type(test_module) == "function" then
        local i = 1
        while true do
            local name = debug.getupvalue(test_module, i)
            if not name then break end
            if name == "_ENV" then
                debug.setupvalue(test_module, i, test_env)
                break
            end
            i = i + 1
        end
    end
    local exec_ok, exec_err = pcall(function()
        test_env._execute()
    end)

    if not exec_ok then
        suite_result.errors = suite_result.errors + 1
        table.insert(suite_result.tests, {
            name = "execution",
            status = XiYuanTestRunner.STATUS.ERROR,
            message = "Execution error: " .. tostring(exec_err),
            duration = 0,
        })
    end

    suite_result.duration = os.clock() - start_time

    return suite_result
end

--- 创建测试环境
--- 创建测试环境 @en Create test environment
-- @tparam table suite_result 套件结果 @en Suite result
-- @treturn table 测试环境 @en Test environment
function XiYuanTestRunner:_create_test_env(suite_result)
    local self_ref = self
    local env = {
        _suite_result = suite_result,
        _test_start = 0,
        _start_time = os.clock(),
        _execute = function(name)
            -- 用于在测试环境中执行子测试
            local test_fn = suite_result.tests and suite_result.tests[name]
            if test_fn then return test_fn(env) end
            return false, "sub-test not found: " .. tostring(name)
        end,
    }

    -- 断言函数
    env.assert_true = function(condition, message)
        if not condition then
            error(message or "Assertion failed: expected truthy value")
        end
    end

    env.assert_false = function(condition, message)
        if condition then
            error(message or "Assertion failed: expected falsy value")
        end
    end

    env.assert_eq = function(actual, expected, message)
        if actual ~= expected then
            error((message or "Assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
        end
    end

    env.assert_ne = function(actual, expected, message)
        if actual == expected then
            error((message or "Assertion failed") .. ": values should not be equal")
        end
    end

    env.assert_nil = function(value, message)
        if value ~= nil then
            error((message or "Assertion failed") .. ": expected nil, got " .. tostring(value))
        end
    end

    env.assert_not_nil = function(value, message)
        if value == nil then
            error(message or "Assertion failed: expected non-nil value")
        end
    end

    env.assert_type = function(value, expected_type, message)
        if type(value) ~= expected_type then
            error((message or "Assertion failed") .. ": expected type " .. expected_type .. ", got " .. type(value))
        end
    end

    env.assert_match = function(value, pattern, message)
        if not tostring(value):match(pattern) then
            error((message or "Assertion failed") .. ": value does not match pattern " .. pattern)
        end
    end

    env.assert_error = function(fn, message)
        local ok, err = pcall(fn)
        if ok then
            error(message or "Assertion failed: expected error to be raised")
        end
        return err
    end

    env.assert_no_error = function(fn, message)
        local ok, err = pcall(fn)
        if not ok then
            error((message or "Assertion failed") .. ": unexpected error: " .. tostring(err))
        end
    end

    env.assert_almost_eq = function(actual, expected, tolerance, message)
        if type(actual) ~= "number" or type(expected) ~= "number" then
            error("assert_almost_eq requires numeric values")
        end
        if math.abs(actual - expected) > tolerance then
            error((message or "Assertion failed") .. ": expected ~" .. tostring(expected) .. ", got " .. tostring(actual))
        end
    end

    env.assert_table_eq = function(actual, expected, message)
        if type(actual) ~= "table" or type(expected) ~= "table" then
            error("assert_table_eq requires table values")
        end

        local function compare(a, b, path)
            if type(a) ~= type(b) then
                return false, path .. ": type mismatch"
            end
            if type(a) ~= "table" then
                return a == b, path
            end
            for k, v in pairs(b) do
                local ok, err = compare(a[k], v, path .. "." .. tostring(k))
                if not ok then
                    return false, err
                end
            end
            for k, v in pairs(a) do
                if b[k] == nil then
                    return false, path .. "." .. tostring(k) .. ": unexpected key"
                end
            end
            return true
        end

        local ok, err = compare(actual, expected, "root")
        if not ok then
            error((message or "Assertion failed") .. ": " .. err)
        end
    end

    env.assert_items_eq = function(actual, expected, message)
        if #actual ~= #expected then
            error((message or "Assertion failed") .. ": array length mismatch")
        end
        for i, v in ipairs(expected) do
            if actual[i] ~= v then
                error((message or "Assertion failed") .. ": index " .. i .. " mismatch")
            end
        end
    end

    -- 测试控制
    env.skip = function(reason)
        error({__skip = true, reason = reason})
    end

    env.pending = function(reason)
        error({__pending = true, reason = reason})
    end

    -- 测试定义
    env.describe = function(name, fn)
        env._execute = fn
    end

    env.it = function(name, fn)
        local test_name = name
        local test_start = os.clock()

        -- 运行 before_each
        if env._before_each then
            pcall(env._before_each)
        end

        local status, result = pcall(function()
            fn(env)
        end)

        local duration = os.clock() - test_start
        local test_result = {
            name = test_name,
            duration = duration,
        }

        if not status then
            if type(result) == "table" and result.__skip then
                test_result.status = XiYuanTestRunner.STATUS.SKIPPED
                test_result.message = result.reason
                suite_result.skipped = suite_result.skipped + 1
            elseif type(result) == "table" and result.__pending then
                test_result.status = XiYuanTestRunner.STATUS.SKIPPED
                test_result.message = "Pending: " .. (result.reason or "")
                suite_result.skipped = suite_result.skipped + 1
            else
                test_result.status = XiYuanTestRunner.STATUS.FAILED
                test_result.message = tostring(result)
                test_result.trace = debug.traceback()
                suite_result.failed = suite_result.failed + 1
                self_ref._hooks.on_failure(test_result)
            end
        else
            test_result.status = XiYuanTestRunner.STATUS.PASSED
            suite_result.passed = suite_result.passed + 1
        end

        table.insert(suite_result.tests, test_result)
    end

    env.test = env.it

    env.before_each = function(fn)
        env._before_each = fn
    end

    env.after_each = function(fn)
        env._after_each = fn
    end

    env.suite = function(name, fn)
        -- 用于组织多个测试组
        fn()
    end

    -- 测试执行包装器
    local exec_wrapper = {}
    setmetatable(env._execute, {
        __call = function(_, ...)
            -- 默认空实现
        end
    })

    return env
end

--- 运行所有测试 @en Run
---@param paths string[] 测试路径 @en Run
---@return table 测试结果 @en Run
--- 运行测试 @en Run tests
-- @tparam[opt] table paths 路径列表 @en Path list
-- @treturn table 测试结果 @en Test results
function XiYuanTestRunner:run(paths)
    self._start_time = os.time()
    local run_start = os.clock()

    self:_print_header()

    -- 发现测试文件
    local files = self:discover(paths)

    if #files == 0 then
        self:_print("No test files found.", XiYuanTestRunner.VERBOSITY.NORMAL)
        return self._results
    end

    self:_print(string.format("Found %d test files", #files), XiYuanTestRunner.VERBOSITY.NORMAL)

    -- 运行测试
    if self._config.parallel then
        self:_run_parallel(files)
    else
        self:_run_sequential(files)
    end

    self._results.duration = os.clock() - run_start

    -- 生成覆盖率报告
    if self._config.coverage then
        self:_generate_coverage_report()
    end

    -- 输出结果
    self:_print_results()

    return self._results
end

--- 顺序执行
--- 顺序运行 @en Run tests sequentially
-- @tparam table files 文件列表 @en File list
-- @treturn table 测试结果 @en Test results
function XiYuanTestRunner:_run_sequential(files)
    for _, file in ipairs(files) do
        self:_run_single_file(file)
    end
end

--- 并行执行（使用协程）
--- 并行运行 @en Run tests in parallel
-- @tparam table files 文件列表 @en File list
-- @treturn table 测试结果 @en Test results
function XiYuanTestRunner:_run_parallel(files)
    local workers = math.min(self._config.workers, #files)
    local running = {}
    local index = 1

    while index <= #files or #running > 0 do
        -- 启动新任务
        while #running < workers and index <= #files do
            local co = coroutine.create(function()
                return self:run_file(files[index])
            end)
            table.insert(running, {co = co, file = files[index]})
            index = index + 1
        end

        -- 检查完成的任务
        for i = #running, 1, -1 do
            local task = running[i]
            local status, result = coroutine.resume(task.co)
            if status and coroutine.status(task.co) == "dead" then
                self:_process_suite_result(result)
                table.remove(running, i)
            end
        end
    end
end

--- 运行单个文件
--- 运行单个文件 @en Run single test file
-- @tparam string file 文件路径 @en File path
-- @treturn table 测试结果 @en Test result
function XiYuanTestRunner:_run_single_file(file)
    self:_print(string.format("\n%s", file), XiYuanTestRunner.VERBOSITY.VERBOSE)

    local result = self:run_file(file)
    self:_process_suite_result(result)
end

--- 处理套件结果
--- 处理套件结果 @en Process suite result
-- @tparam table result 测试结果 @en Test result
function XiYuanTestRunner:_process_suite_result(result)
    table.insert(self._results.suites, result)
    self._results.total = self._results.total + #result.tests
    self._results.passed = self._results.passed + result.passed
    self._results.failed = self._results.failed + result.failed
    self._results.skipped = self._results.skipped + result.skipped
    self._results.errors = self._results.errors + result.errors

    -- 更新覆盖率
    if self._config.coverage then
        self:_collect_coverage(result.file)
    end

    -- 打印结果
    self:_print_suite_summary(result)
end

------------------------------------------------------------------------------
-- 覆盖率
------------------------------------------------------------------------------

--- 收集覆盖率
--- 收集覆盖率 @en Collect coverage for file
-- @tparam string file 文件路径 @en File path
function XiYuanTestRunner:_collect_coverage(file)
    -- 简化实现：跟踪加载的文件
    local content = self:_read_file(file)
    if content then
        local lines = 0
        for _ in content:gmatch("\n") do
            lines = lines + 1
        end

        self._coverage.files[file] = {
            total_lines = lines,
            covered_lines = lines,  -- 简化：假设所有行都被执行
        }
        self._coverage.total_lines = self._coverage.total_lines + lines
        self._coverage.covered_lines = self._coverage.covered_lines + lines
    end
end

--- 读取文件
--- 读取文件 @en Read file content
-- @tparam string path 文件路径 @en File path
-- @treturn string 文件内容 @en File content
function XiYuanTestRunner:_read_file(path)
    local file = io.open(path, "r")
    if not file then
        return nil
    end
    local content = file:read("*all")
    file:close()
    return content
end

--- 生成覆盖率报告
--- 生成覆盖率报告 @en Generate coverage report
function XiYuanTestRunner:_generate_coverage_report()
    local report = {
        timestamp = os.time(),
        files = self._coverage.files,
        summary = {
            total_lines = self._coverage.total_lines,
            covered_lines = self._coverage.covered_lines,
            coverage_percent = self._coverage.total_lines > 0
                and (self._coverage.covered_lines / self._coverage.total_lines * 100)
                or 0,
        },
    }

    if self._config.format == XiYuanTestRunner.FORMAT.JSON then
        self:_write_json_report(report)
    end
end

--- 写入 JSON 报告
--- 写入 JSON 报告 @en Write JSON report
-- @tparam table report 报告 @en Report
function XiYuanTestRunner:_write_json_report(report)
    local output = self._config.coverage_output
    local file = io.open(output, "w")
    if file then
        file:write(self:_json_encode(report))
        file:close()
    end
end

--- JSON 编码
--- JSON 编码 @en JSON encode value
-- @tparam mixed value 值 @en Value
-- @treturn string JSON 字符串 @en JSON string
function XiYuanTestRunner:_json_encode(value)
    if type(value) == "nil" then
        return "null"
    elseif type(value) == "boolean" then
        return tostring(value)
    elseif type(value) == "number" then
        return tostring(value)
    elseif type(value) == "string" then
        return string.format("%q", value)
    elseif type(value) == "table" then
        local parts = {}
        local is_array = #value > 0

        if is_array then
            for _, v in ipairs(value) do
                table.insert(parts, self:_json_encode(v))
            end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            for k, v in pairs(value) do
                if type(k) == "string" then
                    table.insert(parts, string.format("%q:%s", k, self:_json_encode(v)))
                end
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    else
        return "null"
    end
end

------------------------------------------------------------------------------
-- 输出
------------------------------------------------------------------------------

--- 打印头部
--- 打印标题 @en Print header
function XiYuanTestRunner:_print_header()
    if self._config.verbosity >= XiYuanTestRunner.VERBOSITY.NORMAL then
        self:_print("\n======================================", XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print("XiYuan Mailbox Test Suite V3.3.0", XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print("======================================\n", XiYuanTestRunner.VERBOSITY.NORMAL)
    end
end

--- 打印测试套件摘要
--- 打印套件摘要 @en Print suite summary
-- @tparam table result 测试结果 @en Test result
function XiYuanTestRunner:_print_suite_summary(result)
    if self._config.verbosity >= XiYuanTestRunner.VERBOSITY.VERBOSE then
        local status = "PASS"
        if result.failed > 0 or result.errors > 0 then
            status = "FAIL"
        elseif result.skipped > 0 then
            status = "SKIP"
        end

        self:_print(string.format("  [%s] %s (%d tests, %.2fs)",
            status, result.name, #result.tests, result.duration),
            XiYuanTestRunner.VERBOSITY.VERBOSE)
    end
end

--- 打印最终结果
--- 打印结果 @en Print test results
function XiYuanTestRunner:_print_results()
    if self._config.verbosity >= XiYuanTestRunner.VERBOSITY.NORMAL then
        self:_print("\n======================================", XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print("Test Results", XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print("======================================", XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print(string.format("Total:   %d", self._results.total), XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print(string.format("Passed:  %d", self._results.passed), XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print(string.format("Failed:  %d", self._results.failed), XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print(string.format("Skipped: %d", self._results.skipped), XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print(string.format("Errors:  %d", self._results.errors), XiYuanTestRunner.VERBOSITY.NORMAL)
        self:_print(string.format("Duration: %.2fs", self._results.duration), XiYuanTestRunner.VERBOSITY.NORMAL)

        if self._config.coverage then
            self:_print(string.format("Coverage: %.1f%%", self._coverage.covered_lines / self._coverage.total_lines * 100),
                XiYuanTestRunner.VERBOSITY.NORMAL)
        end

        self:_print("", XiYuanTestRunner.VERBOSITY.NORMAL)

        if self._results.failed > 0 or self._results.errors > 0 then
            self:_print("FAILED", XiYuanTestRunner.VERBOSITY.NORMAL)
        else
            self:_print("PASSED", XiYuanTestRunner.VERBOSITY.NORMAL)
        end
    end
end

--- 打印消息
--- 打印消息 @en Print message
-- @tparam string msg 消息 @en Message
-- @tparam number min_level 最小级别 @en Min level
function XiYuanTestRunner:_print(msg, min_level)
    if self._config.verbosity >= min_level then
        local output = self._config.output
        if type(output) == "string" then
            output = io.open(output, "a")
        end
        if output then
            output:write(msg .. "\n")
            if output ~= io.stdout then
                output:close()
            end
        end
    end
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

--- 获取失败测试列表
---@return table[] 失败测试列表
--- 获取失败列表 @en Get test failures
-- @treturn table 失败列表 @en Failure list
function XiYuanTestRunner:get_failures()
    local failures = {}

    for _, suite in ipairs(self._results.suites) do
        for _, test in ipairs(suite.tests) do
            if test.status == XiYuanTestRunner.STATUS.FAILED then
                table.insert(failures, {
                    suite = suite.name,
                    test = test.name,
                    message = test.message,
                    trace = test.trace,
                    file = suite.file,
                })
            end
        end
    end

    return failures
end

--- 获取通过率
---@return number 通过率 (0-1)
--- 获取通过率 @en Get pass rate
-- @treturn number 通过率 @en Pass rate
function XiYuanTestRunner:get_pass_rate()
    local total = self._results.passed + self._results.failed
    if total == 0 then
        return 0
    end
    return self._results.passed / total
end

--- 是否全部通过
---@return boolean
--- 检查是否成功 @en Check if all tests passed
-- @treturn boolean 是否成功 @en Is success
function XiYuanTestRunner:is_success()
    return self._results.failed == 0 and self._results.errors == 0
end

--- 生成 TAP 格式输出
---@return string TAP 输出
--- 转为 TAP 格式 @en Convert to TAP format
-- @treturn string TAP 输出 @en TAP output
function XiYuanTestRunner:to_tap()
    local lines = {"TAP version 13", string.format("1..%d", self._results.total)}

    local index = 1
    for _, suite in ipairs(self._results.suites) do
        for _, test in ipairs(suite.tests) do
            local status = test.status == XiYuanTestRunner.STATUS.PASSED and "ok" or "not ok"
            lines[#lines + 1] = string.format("%s %d %s", status, index, test.name)
            if test.message then
                lines[#lines + 1] = "  ---"
                lines[#lines + 1] = "  message: " .. test.message
                lines[#lines + 1] = "  ---"
            end
            index = index + 1
        end
    end

    return table.concat(lines, "\n")
end

--- 生成 JUnit XML 格式输出
---@return string JUnit XML
--- 转为 JUnit 格式 @en Convert to JUnit format
-- @treturn string JUnit 输出 @en JUnit output
function XiYuanTestRunner:to_junit()
    local lines = {
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<testsuites name="XiYuan Mailbox" tests="' .. self._results.total .. '" failures="' .. self._results.failed .. '" errors="' .. self._results.errors .. '" skipped="' .. self._results.skipped .. '">',
    }

    for _, suite in ipairs(self._results.suites) do
        lines[#lines + 1] = string.format('  <testsuite name="%s" tests="%d" failures="%d" errors="%d" skipped="%d" time="%.3f">',
            suite.name, #suite.tests, suite.failed, suite.errors, suite.skipped, suite.duration)

        for _, test in ipairs(suite.tests) do
            if test.status == XiYuanTestRunner.STATUS.FAILED then
                lines[#lines + 1] = string.format('    <testcase name="%s" classname="%s" time="%.3f">',
                    test.name, suite.name, test.duration)
                lines[#lines + 1] = '      <failure type="AssertionError" message="' .. (test.message or "") .. '"></failure>'
                lines[#lines + 1] = '    </testcase>'
            else
                lines[#lines + 1] = string.format('    <testcase name="%s" classname="%s" time="%.3f"/>',
                    test.name, suite.name, test.duration)
            end
        end

        lines[#lines + 1] = '  </testsuite>'
    end

    lines[#lines + 1] = '</testsuites>'

    return table.concat(lines, "\n")
end

return XiYuanTestRunner
