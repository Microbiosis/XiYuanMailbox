#!/usr/bin/env lua
-- check_module_sizes.lua - XiYuan Mailbox 模块大小合规检查
-- 检查所有模块是否超过 AGENTS.md 定义的大小阈值
-- 使用: lua scripts/check_module_sizes.lua [--max=1500] [--warn=1000] [--dir=src/xiyan]

local MAX_LINES = 1500   -- 超过此值必须拆分
local WARN_LINES = 1000  -- 超过此值建议拆分
local SRC_DIR = "src/xiyan"

-- 解析命令行参数
for _, arg in ipairs(arg or {}) do
    local max = arg:match("%-%-max=(%d+)")
    if max then MAX_LINES = tonumber(max) end
    local warn = arg:match("%-%-warn=(%d+)")
    if warn then WARN_LINES = tonumber(warn) end
    local dir = arg:match("%-%-dir=(.+)")
    if dir then SRC_DIR = dir end
end

local function count_lines(filepath)
    local file = io.open(filepath, "r")
    if not file then return 0 end
    local count = 0
    for _ in file:lines() do count = count + 1 end
    file:close()
    return count
end

local function scan_directory(dir)
    local results = {}
    local pfile = io.popen('ls "' .. dir .. '"/*.lua 2>/dev/null')
    if pfile then
        for fname in pfile:lines() do
            if fname:match("%.lua$") then
                local lines = count_lines(fname)
                local name = fname:match("([^/]+)%.lua$")
                table.insert(results, { name = name, path = fname, lines = lines })
            end
        end
        pfile:close()
    end

    -- 递归子目录
    local pdir = io.popen('ls -d "' .. dir .. '"/*/ 2>/dev/null')
    if pdir then
        for subdir_raw in pdir:lines() do
            local subdir = subdir_raw:gsub("/$", "")
            if not subdir:match("^%.") then
                local sub_results = scan_directory(subdir)
                for _, r in ipairs(sub_results) do
                    table.insert(results, r)
                end
            end
        end
        pdir:close()
    end

    return results
end

-- 执行检查
print("XiYuan Mailbox 模块大小合规检查")
print("警告阈值: " .. WARN_LINES .. " 行 | 必须拆分: " .. MAX_LINES .. " 行")
print("检查目录: " .. SRC_DIR)
print(string.rep("-", 60))

local modules = scan_directory(SRC_DIR)
table.sort(modules, function(a, b) return a.lines > b.lines end)

local must_split = {}
local should_split = {}
local ok_count = 0

for _, mod in ipairs(modules) do
    if mod.lines > MAX_LINES then
        table.insert(must_split, mod)
    elseif mod.lines > WARN_LINES then
        table.insert(should_split, mod)
    else
        ok_count = ok_count + 1
    end
end

-- 输出必须拆分的模块
if #must_split > 0 then
    print("\n[错误] 超过 " .. MAX_LINES .. " 行，必须拆分:")
    for _, mod in ipairs(must_split) do
        print(string.format("  %s (%d 行)", mod.path, mod.lines))
    end
end

-- 输出建议拆分的模块
if #should_split > 0 then
    print("\n[警告] 超过 " .. WARN_LINES .. " 行，建议拆分:")
    for _, mod in ipairs(should_split) do
        print(string.format("  %s (%d 行)", mod.path, mod.lines))
    end
end

-- 统计
print(string.rep("-", 60))
print(string.format("总计: %d 个模块", #modules))
print(string.format("  合规 (< %d 行): %d", WARN_LINES, ok_count))
print(string.format("  警告 (%d-%d 行): %d", WARN_LINES, MAX_LINES, #should_split))
print(string.format("  违规 (> %d 行): %d", MAX_LINES, #must_split))

-- 退出码: 有违规模块时返回非零
if #must_split > 0 then
    os.exit(1)
else
    os.exit(0)
end
