#!/usr/bin/env lua
--[[
    check_coverage.lua - 注释覆盖率检查脚本

    在 pre-commit hook 中使用，确保代码注释覆盖率不低于阈值。
    用法: lua scripts/check_coverage.lua [--min=50] [--verbose]
]]

local lfs = require("lfs")

-- 配置
local MIN_COVERAGE = 50  -- 最低覆盖率要求
local SRC_DIR = "src/xiyan"

-- 解析参数
local args = {...}
for _, arg in ipairs(args) do
    if arg:match("^--min=") then
        MIN_COVERAGE = tonumber(arg:match("^--min=(%d+)")) or MIN_COVERAGE
    end
end

-- 统计模块的注释覆盖率
local function count_module_coverage(module_path)
    local comment_count = 0
    local function_count = 0

    for file in lfs.dir(module_path) do
        if file:match("%.lua$") and file ~= "index.lua" then
            local filepath = module_path .. "/" .. file
            local f = io.open(filepath, "r")
            if f then
                local content = f:read("*all")
                f:close()

                -- 统计 @en 翻译数量
                local en_count = 0
                for _ in content:gmatch("@en%s+[%w%s]+") do
                    en_count = en_count + 1
                end

                -- 统计函数定义数量（粗略）
                local func_count = 0
                for _ in content:gmatch("function%s+[%w%:%.%_]+") do
                    func_count = func_count + 1
                end

                comment_count = comment_count + en_count
                function_count = function_count + func_count
            end
        end
    end

    return function_count, comment_count
end

-- 主流程
print("=== 注释覆盖率检查 ===")
print("最低要求: " .. MIN_COVERAGE .. "%")
print()

local modules = {
    "cache", "core", "crypto", "i18n", "io", "market",
    "offline", "optimize", "org", "platform", "plugin",
    "protocol", "qa", "search", "service", "spell",
    "storage", "template", "test", "theme", "tools", "ui"
}

local total_funcs = 0
local total_comments = 0
local failed_modules = {}

for _, module in ipairs(modules) do
    local module_path = SRC_DIR .. "/" .. module
    local attr = lfs.attributes(module_path)
    if attr and attr.mode == "directory" then
        local funcs, comments = count_module_coverage(module_path)
        local coverage = funcs > 0 and math.floor(comments * 100 / funcs) or 0

        total_funcs = total_funcs + funcs
        total_comments = total_comments + comments

        local status = coverage >= MIN_COVERAGE and "✓" or "✗"
        print(string.format("%s %-12s %3d%% (%d/%d)", status, module .. "/", coverage, comments, funcs))

        if coverage < MIN_COVERAGE then
            table.insert(failed_modules, {module = module, coverage = coverage})
        end
    end
end

print()
print(string.format("总计: %d 翻译 / %d 函数 = %d%%",
    total_comments, total_funcs,
    total_funcs > 0 and math.floor(total_comments * 100 / total_funcs) or 0))

-- 检查结果
if #failed_modules > 0 then
    print()
    print("=== 检查失败 ===")
    print("以下模块覆盖率低于 " .. MIN_COVERAGE .. "%:")
    for _, m in ipairs(failed_modules) do
        print("  - " .. m.module .. ": " .. m.coverage .. "%")
    end
    print()
    print("请运行以下命令补充注释:")
    print("  lua scripts/batch_add_en.lua")
    os.exit(1)
else
    print()
    print("=== 检查通过 ===")
    os.exit(0)
end
