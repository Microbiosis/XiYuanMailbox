#!/usr/bin/env lua
-- verify_docs.lua - XiYuan Mailbox 文档数字验证
-- 自动对比文档中声明的数字与代码实际情况
-- 使用: lua scripts/verify_docs.lua

local SRC_DIR = "src/xiyan"
local TESTS_DIR = "tests"

local function count_lines(cmd)
    local p = io.popen(cmd .. " 2>/dev/null")
    if not p then return 0 end
    local result = p:read("*all")
    p:close()
    return tonumber(result:match("%d+")) or 0
end

local function count_files(cmd)
    local p = io.popen(cmd .. " 2>/dev/null")
    if not p then return 0 end
    local count = 0
    for _ in p:lines() do count = count + 1 end
    p:close()
    return count
end

print("XiYuan Mailbox 文档一致性检查")
print(string.rep("=", 60))

-- 实际统计
local actual_files = count_files('find "' .. SRC_DIR .. '" -name "*.lua" -type f')
local actual_lines = count_lines('wc -l $(find "' .. SRC_DIR .. '" -name "*.lua" -type f) 2>/dev/null | tail -1')
local actual_dirs = count_files('find "' .. SRC_DIR .. '" -maxdepth 1 -type d')
local actual_test_files = count_files('find "' .. TESTS_DIR .. '" -name "*.lua" -type f')
local actual_test_cases = count_lines(
    'grep -r "function.*:test_" "' .. TESTS_DIR .. '" --include="*.lua" 2>/dev/null'
)

-- 合并测试: run.lua 中通常包含 run() 但不是测试用例
local runner_cases = count_lines(
    'grep "function.*:test_" "' .. TESTS_DIR .. '/run.lua" 2>/dev/null'
)
if runner_cases > 0 then
    actual_test_cases = actual_test_cases - runner_cases
end

print("\n代码实际情况:")
print(string.format("  源码文件: %d 个", actual_files))
print(string.format("  代码行数: %d 行", actual_lines))
print(string.format("  源码目录: %d 个", actual_dirs - 1)) -- 减掉自身
print(string.format("  测试文件: %d 个", actual_test_files))
print(string.format("  测试用例: %d 个", actual_test_cases))

-- 读取 AGENTS.md 中声明的数字
print("\n文档声明检查 (AGENTS.md):")

local function extract_doc_number(filepath, pattern)
    local file = io.open(filepath, "r")
    if not file then return nil end
    local content = file:read("*all")
    file:close()
    local num = content:match(pattern)
    return num and tonumber(num:gsub("[^%d]", "")) or nil
end

local checks = {
    { label = "源码文件数", actual = actual_files, pattern = "|%s-源码文件数%s-|%s-(%d+)" },
    { label = "代码总行数", actual = actual_lines, pattern = "|%s-代码总行数%s-|%s-(%d+)" },
    { label = "测试文件数", actual = actual_test_files, pattern = "|%s-测试文件数%s-|%s-(%d+)" },
    { label = "测试用例数", actual = actual_test_cases, pattern = "|%s-测试用例数%s-|%s-(%d+)" },
}

local failures = 0
for _, check in ipairs(checks) do
    local doc_value = extract_doc_number("AGENTS.md", check.pattern)
    if doc_value then
        if doc_value == check.actual then
            print(string.format("  ✅ %s: %d (一致)", check.label, doc_value))
        else
            failures = failures + 1
            print(string.format("  ❌ %s: 文档=%d 实际=%d (不一致)", check.label, doc_value, check.actual))
        end
    else
        print(string.format("  ⚠️  %s: 未在文档中找到", check.label))
    end
end

print(string.rep("=", 60))
if failures > 0 then
    print(string.format("\n发现 %d 处不一致，请更新文档。", failures))
    os.exit(1)
else
    print("\n所有文档数字与代码实际情况一致。")
    os.exit(0)
end
