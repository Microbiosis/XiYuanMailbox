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
        -- 核心模块 (Phase 1 重构后)
        "tests/unit/core/test_strings.lua",
        "tests/unit/core/test_paths.lua",
        "tests/unit/core/test_utils.lua",
        "tests/unit/core/test_config.lua",
        -- 密码学
        "tests/unit/crypto/test_base64.lua",
        "tests/unit/crypto/test_oauth.lua",
        -- test_tls.lua 需 Rust 后端, 跳过独立 Lua 测试
        -- 插件
        "tests/unit/plugin/test_plugin.lua",
        -- 主题
        "tests/unit/theme/test_theme.lua",
        -- 搜索
        "tests/unit/search/test_search.lua",
        -- 模板
        "tests/unit/template/test_template.lua",
        -- 拼写检查
        "tests/unit/spell/test_spell.lua",
        -- UI
        "tests/unit/ui/test_ui.lua",
        "tests/unit/ui/test_xiyuan_notify.lua",
        -- 平台
        "tests/unit/platform/test_platform.lua",
        -- 协议
        "tests/unit/protocol/test_protocol.lua",
        -- 安全
        "tests/unit/security/test_security.lua",
        -- 导入导出
        "tests/unit/io/test_mbox_parser.lua",
        "tests/unit/io/test_eml_parser.lua",
        "tests/unit/io/test_io.lua",
        -- 服务
        "tests/unit/service/test_account.lua",
        "tests/unit/service/test_batch.lua",
        "tests/unit/service/test_netclient.lua",
        -- 组织
        "tests/unit/org/test_rule.lua",
        "tests/unit/org/test_smartfolder.lua",
        "tests/unit/org/test_tag.lua",
        -- 国际化
        "tests/unit/i18n/test_i18n.lua",
        -- 市场
        "tests/unit/market/test_market.lua",
        -- 优化
        "tests/unit/optimize/test_optimize.lua",
        -- QA
        "tests/unit/qa/test_qa.lua",
        -- 缓存
        "tests/unit/cache/test_offline.lua",
        -- 存储
        "tests/unit/storage/test_maildir.lua",
        -- 工具
        "tests/unit/tools/test_cleanup.lua",
    }

    for _, file in ipairs(test_files) do
        local chunk, err = loadfile(file)
        if chunk then
            local success = xpcall(chunk, function(e)
                print("Test file error: " .. tostring(e))
                print(debug.traceback())
            end)
            if not success then
                print("Warning: " .. file .. " failed to load")
            end
        else
            print("Skip: " .. file .. " (" .. tostring(err) .. ")")
        end
    end
end

------------------------------------------------------------------------------
-- 主函数
------------------------------------------------------------------------------

local function main(args)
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

-- 运行 (Lua 5.4+ 无全局 arg, 用 ... 兼容)
local args = arg or {...}
os.exit(main(args))
