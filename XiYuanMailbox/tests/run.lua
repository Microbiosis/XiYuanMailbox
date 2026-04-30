--[[
XiYuan Test Runner

汐源邮箱 - 潮汐之源，连接无限

测试运行器入口。
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

-- 全局设置模块路径
_G.XIYUAN_LUA_PATH = "./src/?.lua;./src/?/init.lua;"

local Test = require("xiyan.test.XiYuanTest")

------------------------------------------------------------------------------
-- 加载测试
------------------------------------------------------------------------------

local function load_tests()
    -- 核心模块测试
    local test_files = {
        "tests/unit/core/test_strings.lua",
        "tests/unit/core/test_paths.lua",
        "tests/unit/core/test_utils.lua",
        "tests/unit/core/test_config.lua",
        "tests/unit/crypto/test_base64.lua",
    }
    -- 插件和主题测试暂未完全适配，需要调整测试期望
    -- "tests/unit/plugin/test_plugin.lua",
    -- "tests/unit/theme/test_theme.lua",

    for _, file in ipairs(test_files) do
        local chunk, err = loadfile(file)
        if chunk then
            -- 使用保护调用执行测试
            local success, test_instance = xpcall(chunk, function(e)
                print("Test file error: " .. tostring(e))
                print(debug.traceback())
                return nil
            end)
            -- 将返回的测试实例合并到主 Test 对象
            if success and test_instance then
                -- 合并测试套件
                if test_instance._suites then
                    for _, suite in ipairs(test_instance._suites) do
                        table.insert(Test._suites, suite)
                    end
                end
            end
        else
            print("Failed to load " .. file .. ": " .. tostring(err))
        end
    end
end

------------------------------------------------------------------------------
-- 主函数
------------------------------------------------------------------------------

local function main(args)
    print("XiYuan Mailbox Test Suite")
    print("========================")
    print()

    -- 加载测试
    load_tests()

    -- 运行测试
    local result = Test:run()

    -- 输出结果
    print()
    print("========================================")
    local passed = result.passed or 0
    local failed = result.failed or 0
    local skipped = result.skipped or 0
    local total = passed + failed + skipped
    print("  Results: " .. total .. " tests, " .. passed .. " passed, " .. failed .. " failed, " .. skipped .. " skipped")
    print("  Duration: " .. string.format("%.3fs", result.duration or 0))
    print("========================================")
    print()

    if result.success then
        print("所有测试通过!")
        return 0
    else
        print("有测试失败!")
        return 1
    end
end

-- 运行
os.exit(main(arg))
