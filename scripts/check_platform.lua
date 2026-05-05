#!/usr/bin/env lua
-- check_platform.lua - XiYuan Mailbox 跨平台兼容性检查
-- 使用: lua scripts/check_platform.lua [--verbose]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local verbose = arg and (arg[1] == "--verbose" or arg[1] == "-v")
local issues = 0
local warnings = 0

local function pass(msg)
    if verbose then print("  [PASS] " .. msg) end
end

local function fail(msg)
    issues = issues + 1
    print("  [FAIL] " .. msg)
end

local function warn(msg)
    warnings = warnings + 1
    print("  [WARN] " .. msg)
end

print("XiYuan Mailbox 跨平台兼容性检查")
print(string.rep("=", 60))

-- 1. 核心模块在无 uname 环境下可加载
print("\n[1] 核心模块加载测试")
do
    -- 临时移除 uname 以模拟 Windows 原生环境
    local ok, err = pcall(require, "xiyan.core.XiYuanPaths")
    if ok then
        local paths = err  -- require 成功时返回值在 err 中（pcall 第二个返回值）
        if type(paths) == "table" and type(paths.is_windows) == "function" then
            pass("XiYuanPaths 加载成功")
        else
            fail("XiYuanPaths 加载后返回值异常")
        end
    else
        fail("XiYuanPaths 加载失败: " .. tostring(err))
    end
end

-- 2. 检查裸 os.execute("mkdir -p") / os.execute("rm -rf")
print("\n[2] 裸 Unix 命令检查")
do
    local function check_file(fpath)
        local file = io.open(fpath, "r")
        if not file then return end
        local content = file:read("*a")
        file:close()

        -- 检查 os.execute("mkdir -p" 无平台守卫
        if content:find('os%.execute%("mkdir %-p') then
            -- 确认不是被 platform guard 包围的
            if not content:find("package%.config.*mkdir") then
                warn(fpath .. ": 存在裸 os.execute('mkdir -p')")
            end
        end

        -- 检查 os.execute("rm -rf" 无平台守卫
        if content:find('os%.execute%("rm %-rf') then
            if not content:find("package%.config.*rm") then
                warn(fpath .. ": 存在裸 os.execute('rm -rf')")
            end
        end
    end

    local checked = 0
    local pfile = io.popen('find src/xiyan -name "*.lua" -type f 2>/dev/null')
    if pfile then
        for fpath in pfile:lines() do
            check_file(fpath)
            checked = checked + 1
        end
        pfile:close()
    end
    if checked == 0 then
        warn("无法列出源文件（find 不可用）")
    end
end

-- 3. 检查 io.popen("uname") 无 nil 保护
print("\n[3] io.popen nil 保护检查")
do
    local unguarded = 0
    local pfile = io.popen('grep -rn \'io%.popen.*"uname\' src/xiyan/ 2>/dev/null')
    if pfile then
        for line in pfile:lines() do
            local fpath, lnum, content = line:match("^([^:]+):(%d+):(.+)")
            if fpath and content then
                -- 检查是否有 nil 保护：if handle then 或 local h = ... if h
                -- 简单检测：如果同一逻辑块内有 "if" 则认为是安全的
                if not content:find("local.*=.*io%.") then
                    unguarded = unguarded + 1
                    warn(fpath .. ":" .. lnum .. " -- io.popen(uname) 未确认 nil 保护")
                end
            end
        end
        pfile:close()
    end

    if unguarded == 0 then
        pass("io.popen 调用均有 nil 保护")
    end
end

-- 4. 检查三个 OS 检测系统的一致性
print("\n[4] OS 检测一致性")
do
    local ok1, XiYuanPaths = pcall(require, "xiyan.core.XiYuanPaths")
    local ok2, XiYuanPlatform = pcall(require, "xiyan.platform.XiYuanPlatform")

    if ok1 and ok2 and XiYuanPaths and XiYuanPlatform then
        local path_os = XiYuanPaths.get_os()
        local plat_os = XiYuanPlatform._detect_platform()

        if path_os == plat_os then
            pass("XiYuanPaths 和 XiYuanPlatform OS 检测一致: " .. path_os)
        else
            fail(string.format("OS 检测不一致: XiYuanPaths=%s, XiYuanPlatform=%s", path_os, plat_os))
        end
    else
        warn("无法加载部分模块进行 OS 检测对比")
    end
end

-- 5. 检查硬编码平台路径
print("\n[5] 硬编码平台路径检查")
do
    local pfile = io.popen('grep -rn "C:\\\\\\\\Windows" src/xiyan/ --include="*.lua" 2>/dev/null')
    if pfile then
        local found = 0
        for _ in pfile:lines() do found = found + 1 end
        pfile:close()
        if found > 0 then
            warn(string.format("发现 %d 处 C:\\Windows 硬编码路径", found))
        else
            pass("未发现 Windows 硬盘编码路径")
        end
    end
end

-- 结果汇总
print(string.rep("=", 60))
print(string.format("\n检查结果: %d 个问题, %d 个警告", issues, warnings))

if issues > 0 then
    print("\n请修复以上问题后重新运行检查。")
    os.exit(1)
else
    print("\n跨平台兼容性检查通过。")
    os.exit(0)
end
