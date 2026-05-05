#!/usr/bin/env lua
-- check_duplicates.lua - XiYuan Mailbox 模块唯一性检查
-- 检查 src/xiyan/ 下是否存在同名模块
-- 使用: lua scripts/check_duplicates.lua [--dir=src/xiyan]

local SRC_DIR = "src/xiyan"

for _, arg in ipairs(arg or {}) do
    local dir = arg:match("%-%-dir=(.+)")
    if dir then SRC_DIR = dir end
end

local function find_lua_files(dir)
    local files = {}
    local pfile = io.popen('find "' .. dir .. '" -name "*.lua" -type f 2>/dev/null')
    if pfile then
        for fpath in pfile:lines() do
            table.insert(files, fpath)
        end
        pfile:close()
    end
    return files
end

print("XiYuan Mailbox 模块唯一性检查")
print("检查目录: " .. SRC_DIR)
print(string.rep("-", 60))

local files = find_lua_files(SRC_DIR)
local basename_map = {}

for _, fpath in ipairs(files) do
    local basename = fpath:match("([^/]+)%.lua$")
    if basename then
        if not basename_map[basename] then
            basename_map[basename] = {}
        end
        table.insert(basename_map[basename], fpath)
    end
end

local duplicates = 0
for name, paths in pairs(basename_map) do
    if #paths > 1 then
        duplicates = duplicates + 1
        print(string.format("\n[错误] 模块 '%s' 存在 %d 个副本:", name, #paths))
        for _, p in ipairs(paths) do
            print("  " .. p)
        end
    end
end

-- 检查空目录
local empty_dirs = {}
local pdir = io.popen('find "' .. SRC_DIR .. '" -type d -empty 2>/dev/null')
if pdir then
    for d in pdir:lines() do
        table.insert(empty_dirs, d)
    end
    pdir:close()
end

if #empty_dirs > 0 then
    print("\n[警告] 空目录:")
    for _, d in ipairs(empty_dirs) do
        print("  " .. d)
    end
end

print(string.rep("-", 60))
print(string.format("总计: %d 个 .lua 文件", #files))
print(string.format("唯一模块名: %d 个", #basename_map - duplicates))
print(string.format("重复模块: %d 组", duplicates))
print(string.format("空目录: %d 个", #empty_dirs))

if duplicates > 0 or #empty_dirs > 0 then
    os.exit(1)
else
    print("\n检查通过")
    os.exit(0)
end
