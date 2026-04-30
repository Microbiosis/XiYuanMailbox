--[[
XiYuan Test Runner

汐源邮箱 - 潮汐之源，连接无限

测试运行器入口。
]]

package.path = package.path .. ";./src/?.lua;./src/?/init.lua"

local Test = require("xiyan.test").Test

------------------------------------------------------------------------------
-- 测试运行器
------------------------------------------------------------------------------

local runner = Test.new({
    verbose = true,
    color_output = true,
    stop_on_failure = false,
})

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

    for _, file in ipairs(test_files) do
        local ok, err = loadfile(file)
        if ok then
            ok()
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
    local result = runner:run()

    -- 输出结果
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
