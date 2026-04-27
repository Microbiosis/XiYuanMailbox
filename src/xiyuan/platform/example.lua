--[[
    xiyuan.platform.example
    使用示例

    运行: lua example.lua
]]
package.path = package.path .. ";./src/?.lua"
local platform = require("xiyuan.platform")
print("\n=== 1. 环境诊断 ===")
platform.diagnose()
local fs = platform.fs
local async = platform.async
local runtime = platform.runtime
--------------------------------------------------
-- 2. 文件系统操作示例
--------------------------------------------------
print("\n=== 2. 文件系统操作 ===")
-- 写入文件
local ok, err = fs.write("/tmp/xiyuan_test.txt", "Hello, 汐源!\n第二行")
print("写入文件:", ok and "成功" or "失败: " .. tostring(err))
-- 读取文件
local content = fs.read("/tmp/xiyuan_test.txt")
print("读取文件:", content and "成功，内容: " .. content:gsub("\n", "\\n") or "失败")
-- 检查存在
print("文件存在:", fs.exists("/tmp/xiyuan_test.txt"))
-- 目录操作
fs.mkdir("/tmp/xiyuan_test/subdir")
fs.write("/tmp/xiyuan_test/subdir/nested.txt", "嵌套文件")
-- 遍历目录
print("\n目录 /tmp/xiyuan_test 内容:")
for name, attr in fs.listdir("/tmp/xiyuan_test") do
    local type_str = attr.mode == "directory" and "[目录]" or "[文件]"
    print("  " .. type_str .. " " .. name)
end
-- 递归遍历
print("\n递归遍历 /tmp/xiyuan_test:")
fs.walkdir("/tmp/xiyuan_test", function(_, name,_, type, depth)
    local indent = string.rep("  ", depth - 1)
    print(indent .. type .. ": " .. name)
end)
-- 文件锁示例
print("\n文件锁测试:")
local lock, lock_err = fs.lock("/tmp/xiyuan_test.lock", 5)
if lock then
    print("  获取锁成功")
    fs.unlock(lock)
    print("  释放锁成功")
else
    print("  获取锁失败:", lock_err)
end
--------------------------------------------------
-- 3. 路径处理示例
--------------------------------------------------
print("\n=== 3. 路径处理 ===")
local path = platform.path or require("xiyuan.platform.utils.path")
print("路径拼接:", path.join("a", "b", "c"))
print("获取目录:", path.dirname("/home/user/file.txt"))
print("获取文件名:", path.basename("/home/user/file.txt"))
print("获取扩展名:", path.extname("/home/user/file.txt"))
print("展开用户目录:", path.expand_user("~/documents"))
--------------------------------------------------
-- 4. 异步IO示例 (协程)
--------------------------------------------------
if async then
    print("\n=== 4. 异步IO任务 (协程) ===")

    -- IO密集任务：批量文件读取
    async.io(function()
        local files = {
            "/tmp/xiyuan_test.txt",
            "/tmp/xiyuan_test/subdir/nested.txt",
        }

        for _, f in ipairs(files) do
            if fs.exists(f) then
                local c = fs.read(f)
                print("  读取 " .. f .. ": " .. #c .. " 字节")
            end
        end

        return "IO任务完成"
    end, function(task_err, result)
        print("  回调结果:", result or task_err)
    end)

    -- 使用 run 接口
    local task_id = async.run("io", function()
        local count = 0
        for _ in fs.listdir("/tmp") do
            count = count + 1
        end
        return "扫描到 " .. count .. " 个项目"
    end)
    print("  任务ID:", task_id)
end
--------------------------------------------------
-- 5. 异步CPU示例 (Lanes)
--------------------------------------------------
if runtime.has_lanes() and async then
    print("\n=== 5. 异步CPU任务 (Lanes) ===")

    -- CPU密集任务：复杂计算
    async.cpu(function()
        local sum = 0
        for i = 1, 1000000 do
            sum = sum + math.sqrt(i)
        end
        return "计算完成: " .. sum
    end, function(callback_err, result)
        print("  回调结果:", result or callback_err)
    end)

    -- 等待任务
    print("  等待CPU任务完成...")
end
--------------------------------------------------
-- 6. 批量处理示例
--------------------------------------------------
if async then
    print("\n=== 6. 批量处理 ===")

    local tasks = {
        function() return fs.read("/etc/hostname") or "default" end,
        function() return fs.read("/etc/hosts") or "empty" end,
        function() return "simple task" end,
    }

    async.io_parallel(tasks, function(results)
        print("  完成 " .. #results .. " 个任务")
        for i, r in ipairs(results) do
            print("  任务" .. i .. ": " .. (r.err and "错误" or #tostring(r.result) .. " 字节"))
        end
    end)
end
--------------------------------------------------
-- 7. 清理
--------------------------------------------------
print("\n=== 7. 清理测试文件 ===")
fs.remove("/tmp/xiyuan_test.txt")
fs.remove("/tmp/xiyuan_test/subdir/nested.txt")
fs.rmdir("/tmp/xiyuan_test/subdir")
fs.rmdir("/tmp/xiyuan_test")
fs.remove("/tmp/xiyuan_test.lock")
print("  清理完成")
print("\n=== 示例运行完毕 ===\n")
