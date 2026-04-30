#!/usr/bin/env lua
---
--- 汐源邮箱测试运行器
---

-- 添加项目路径
package.path = package.path .. ";/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;/workspace/projects/tests/?.lua"

local test = require("test_framework")

-- ============================================
-- 配置
-- ============================================

local opts = {}

for i, arg in ipairs(arg) do
    if arg == "-v" or arg == "--verbose" then
        opts.verbose = true
    elseif arg == "-c" or arg == "--no-color" then
        opts.color = false
    elseif arg == "-s" or arg == "--stop" then
        opts.stop_on_fail = true
    elseif arg == "-f" or arg == "--filter" then
        opts.filter = arg[i + 1]
    elseif arg == "-h" or arg == "--help" then
        print([[
汐源邮箱测试运行器

用法: lua tests/run.lua [选项]

选项:
  -v, --verbose      详细输出
  -c, --no-color     禁用彩色输出
  -s, --stop         失败时停止
  -f, --filter PAT   按模式过滤测试
  -h, --help         显示帮助
]])
        os.exit(0)
    end
end

-- ============================================
-- 加载测试模块
-- ============================================

local function load_tests()
    print("")
    print("Loading tests...")

    -- Phase 1: 核心层测试
    print("  Loading test_core...")
    local ok, core = pcall(require, "test_core")
    if ok then
        print("    Loaded: test_core")
    else
        print("    Failed: " .. tostring(core))
    end

    -- Phase 2: 协议层测试
    print("  Loading test_protocol...")
    local ok2, protocol = pcall(require, "test_protocol")
    if ok2 then
        print("    Loaded: test_protocol")
    else
        print("    Failed: " .. tostring(protocol))
    end

    -- Phase 3: 存储层测试
    print("  Loading test_storage...")
    local ok3, storage = pcall(require, "test_storage")
    if ok3 then
        print("    Loaded: test_storage")
    else
        print("    Failed: " .. tostring(storage))
    end

    -- Phase 4: 服务层测试
    print("  Loading test_service...")
    local ok4, service = pcall(require, "test_service")
    if ok4 then
        print("    Loaded: test_service")
    else
        print("    Failed: " .. tostring(service))
    end

    -- Phase 5-6: 界面层测试
    print("  Loading test_ui...")
    local ok5, ui = pcall(require, "test_ui")
    if ok5 then
        print("    Loaded: test_ui")
    else
        print("    Failed: " .. tostring(ui))
    end

    print("")
end

-- ============================================
-- 执行测试加载和运行
-- ============================================

load_tests()
test.run(opts)

-- ============================================
-- 退出码
-- ============================================

if test.stats.failed > 0 or test.stats.errors > 0 then
    os.exit(1)
end
