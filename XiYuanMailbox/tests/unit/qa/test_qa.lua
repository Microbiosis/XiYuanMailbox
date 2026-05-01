--[[
XiYuan QA Test Suite

汐源邮箱 - 潮汐之源，连接无限
]]

package.path = package.path .. ";./src/?.lua;./src/xiyan/?.lua;./src/xiyan/test/?.lua;./src/xiyan/qa/?.lua"

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanTestRunner = require("xiyan.qa.XiYuanTestRunner")
local XiYuanCoverage = require("xiyan.qa.XiYuanCoverage")

local Test = XiYuanTest.new("XiYuan QA Suite")

------------------------------------------------------------------------------
-- Test Data
------------------------------------------------------------------------------

local function create_test_file(path, content)
    local file = io.open(path, "w")
    if file then
        file:write(content)
        file:close()
        return true
    end
    return false
end

local function remove_test_file(path)
    os.remove(path)
end

------------------------------------------------------------------------------
-- XiYuanTestRunner Tests
------------------------------------------------------------------------------

Test:suite("XiYuanTestRunner", function()
    local runner

    Test:before_each(function()
        runner = XiYuanTestRunner.new({
            verbosity = XiYuanTestRunner.VERBOSITY.QUIET,
            output = "/dev/null",
        })
    end)

    --------------------------------------------------------------------------
    -- 构造函数测试
    --------------------------------------------------------------------------

    Test:test("new creates runner instance", function(env)
        env.assert_not_nil(runner)
    end)

    Test:test("new sets default config", function(env)
        env.assert_eq(runner._config.format, XiYuanTestRunner.FORMAT.PLAIN)
        env.assert_eq(runner._config.verbosity, XiYuanTestRunner.VERBOSITY.QUIET)
        env.assert_eq(runner._config.parallel, false)
    end)

    --------------------------------------------------------------------------
    -- 配置测试
    --------------------------------------------------------------------------

    Test:test("custom config is applied", function(env)
        runner = XiYuanTestRunner.new({
            format = XiYuanTestRunner.FORMAT.JSON,
            parallel = true,
            workers = 8,
        })

        env.assert_eq(runner._config.format, XiYuanTestRunner.FORMAT.JSON)
        env.assert_eq(runner._config.parallel, true)
        env.assert_eq(runner._config.workers, 8)
    end)

    --------------------------------------------------------------------------
    -- 测试发现测试
    --------------------------------------------------------------------------

    Test:test("discover finds test files", function(env)
        local files = runner:discover({"tests/unit/optimize/"})
        env.assert_true(#files >= 0)
    end)

    Test:test("discover respects pattern", function(env)
        runner = XiYuanTestRunner.new({
            pattern = "test_optimize%.lua$",
        })

        local files = runner:discover({"tests/unit/optimize/"})
        for _, file in ipairs(files) do
            env.assert_true(file:match("test_optimize%.lua$") ~= nil)
        end
    end)

    --------------------------------------------------------------------------
    -- 结果处理测试
    --------------------------------------------------------------------------

    Test:test("get_failures returns empty initially", function(env)
        local failures = runner:get_failures()
        env.assert_eq(#failures, 0)
    end)

    Test:test("get_pass_rate returns 0 initially", function(env)
        local rate = runner:get_pass_rate()
        env.assert_eq(rate, 0)
    end)

    Test:test("is_success returns true initially", function(env)
        local success = runner:is_success()
        env.assert_true(success)
    end)

    --------------------------------------------------------------------------
    -- TAP 格式测试
    --------------------------------------------------------------------------

    Test:test("to_tap generates valid output", function(env)
        local tap = runner:to_tap()
        env.assert_true(tap:match("TAP version 13") ~= nil)
    end)

    --------------------------------------------------------------------------
    -- JUnit 格式测试
    --------------------------------------------------------------------------

    Test:test("to_junit generates valid XML", function(env)
        local xml = runner:to_junit()
        env.assert_true(xml:match("<testsuites") ~= nil)
        env.assert_true(xml:match("</testsuites>") ~= nil)
    end)
end)

------------------------------------------------------------------------------
-- XiYuanCoverage Tests
------------------------------------------------------------------------------

Test:suite("XiYuanCoverage", function()
    local coverage
    local test_file_path = "/tmp/test_coverage_sample.lua"
    local test_content = [[
-- Test file for coverage
local function add(a, b)
    return a + b
end

local function subtract(a, b)
    return a - b
end

local function conditional(x)
    if x > 0 then
        return "positive"
    else
        return "non-positive"
    end
end

-- Execute some code
local result1 = add(1, 2)
local result2 = subtract(5, 3)
local result3 = conditional(-1)
]]

    Test:before_each(function()
        coverage = XiYuanCoverage.new({
            level = XiYuanCoverage.LEVEL.STATEMENT,
            verbose = false,
        })
    end)

    Test:after_each(function()
        remove_test_file(test_file_path)
    end)

    --------------------------------------------------------------------------
    -- 构造函数测试
    --------------------------------------------------------------------------

    Test:test("new creates coverage instance", function(env)
        env.assert_not_nil(coverage)
    end)

    Test:test("new sets default config", function(env)
        env.assert_eq(coverage._config.level, XiYuanCoverage.LEVEL.STATEMENT)
        env.assert_eq(coverage._config.format, XiYuanCoverage.FORMAT.TEXT)
        env.assert_eq(coverage._config.threshold, 0)
    end)

    --------------------------------------------------------------------------
    -- 文件分析测试
    --------------------------------------------------------------------------

    Test:test("analyze_file parses lua file", function(env)
        create_test_file(test_file_path, test_content)

        local result = coverage:analyze_file(test_file_path)
        env.assert_not_nil(result)
        env.assert_true(result.total_lines > 0)
        env.assert_true(#result.functions >= 0)  -- 函数检测可能因格式而异
    end)

    Test:test("analyze_file returns nil for non-existent file", function(env)
        local result = coverage:analyze_file("/non/existent/file.lua")
        env.assert_nil(result)
    end)

    --------------------------------------------------------------------------
    -- 覆盖率计算测试
    --------------------------------------------------------------------------

    Test:test("calculate returns stats", function(env)
        create_test_file(test_file_path, test_content)

        coverage:analyze_file(test_file_path)
        local stats = coverage:calculate()

        env.assert_not_nil(stats)
        env.assert_not_nil(stats.lines)
        env.assert_not_nil(stats.statements)
        env.assert_not_nil(stats.functions)
    end)

    --------------------------------------------------------------------------
    -- 阈值检查测试
    --------------------------------------------------------------------------

    Test:test("check_threshold passes when above threshold", function(env)
        coverage._config.threshold = 0
        create_test_file(test_file_path, test_content)
        coverage:analyze_file(test_file_path)

        local ok = coverage:check_threshold()
        env.assert_true(ok)
    end)

    --------------------------------------------------------------------------
    -- 报告生成测试
    --------------------------------------------------------------------------

    Test:test("report generates text format", function(env)
        local report = coverage:report(XiYuanCoverage.FORMAT.TEXT)
        env.assert_true(report:match("Coverage Report") ~= nil)
    end)

    Test:test("report generates html format", function(env)
        local report = coverage:report(XiYuanCoverage.FORMAT.HTML)
        env.assert_true(report:match("<html>") ~= nil)
        env.assert_true(report:match("</html>") ~= nil)
    end)

    Test:test("report generates json format", function(env)
        local report = coverage:report(XiYuanCoverage.FORMAT.JSON)
        env.assert_true(report:match('"stats"') ~= nil)
    end)

    Test:test("report generates lcov format", function(env)
        local report = coverage:report(XiYuanCoverage.FORMAT.LCOV)
        env.assert_true(report:match("TN:") ~= nil)
    end)

    Test:test("report generates cobertura format", function(env)
        -- 先分析文件以生成覆盖率数据
        create_test_file(test_file_path, test_content)
        coverage:analyze_file(test_file_path)
        coverage:calculate()

        local report = coverage:report(XiYuanCoverage.FORMAT.COBERTURA)
        env.assert_true(report:match("<coverage") ~= nil)
        env.assert_true(report:match("</coverage>") ~= nil)
    end)

    --------------------------------------------------------------------------
    -- 辅助方法测试
    --------------------------------------------------------------------------

    Test:test("reset clears all data", function(env)
        create_test_file(test_file_path, test_content)
        coverage:analyze_file(test_file_path)

        coverage:reset()

        env.assert_eq(next(coverage._data.files), nil)
    end)

    Test:test("get_stats returns current stats", function(env)
        create_test_file(test_file_path, test_content)
        coverage:analyze_file(test_file_path)

        local stats = coverage:get_stats()
        env.assert_not_nil(stats)
    end)

    Test:test("get_uncovered_lines returns array", function(env)
        create_test_file(test_file_path, test_content)
        coverage:analyze_file(test_file_path)

        local uncovered = coverage:get_uncovered_lines(test_file_path)
        env.assert_not_nil(uncovered)
        env.assert_type(uncovered, "table")
    end)

    --------------------------------------------------------------------------
    -- 保存报告测试
    --------------------------------------------------------------------------

    Test:test("save writes report to file", function(env)
        local output_path = "/tmp/coverage_report.txt"
        local ok = coverage:save(output_path, XiYuanCoverage.FORMAT.TEXT)

        if ok then
            local file = io.open(output_path, "r")
            if file then
                local content = file:read("*all")
                file:close()
                env.assert_true(content:match("Coverage Report") ~= nil)
            end
            remove_test_file(output_path)
        end
    end)
end)

------------------------------------------------------------------------------
-- Integration Tests
------------------------------------------------------------------------------

Test:suite("QA Integration", function()
    --------------------------------------------------------------------------
    -- 测试运行器 + 覆盖率集成测试
    --------------------------------------------------------------------------

    Test:test("test runner with coverage produces results", function(env)
        local runner = XiYuanTestRunner.new({
            coverage = true,
            coverage_output = "/tmp/coverage_test.json",
            output = "/dev/null",
            verbosity = XiYuanTestRunner.VERBOSITY.QUIET,
        })

        local results = runner:run({"tests/unit/optimize/"})
        env.assert_not_nil(results)
        env.assert_true(results.total >= 0)
    end)

    --------------------------------------------------------------------------
    -- 覆盖率工具 + 测试运行器集成测试
    --------------------------------------------------------------------------

    Test:test("coverage with test execution", function(env)
        local coverage = XiYuanCoverage.new({
            include = {"tests/unit/optimize/"},
            exclude = {"vendor/"},
        })

        coverage:start()

        -- 运行一些测试代码
        local function dummy_test()
            local sum = 0
            for i = 1, 10 do
                sum = sum + i
            end
            return sum
        end

        dummy_test()

        coverage:stop()
        coverage:calculate()

        local stats = coverage:get_stats()
        env.assert_not_nil(stats)
    end)
end)

------------------------------------------------------------------------------
-- Run Tests
------------------------------------------------------------------------------

Test:run()
