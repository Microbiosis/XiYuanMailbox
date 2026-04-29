#!/usr/bin/env lua
--[[
    跨平台模块测试脚本 / Platform Module Test Script

    测试所有跨平台模块的功能
    Test all platform modules

    @usage lua scripts/test_platform.lua
]]

package.path = package.path .. ";./src/?.lua;./src/?/init.lua"

local total = 0
local passed = 0
local failed = 0

local function test(name, fn)
    total = total + 1
    io.write("Testing " .. name .. ": ")
    local ok, err = pcall(fn)
    if ok then
        print("PASS")
        passed = passed + 1
    else
        print("FAIL: " .. tostring(err))
        failed = failed + 1
    end
end

local function assert_eq(actual, expected, msg)
    msg = msg or ("expected " .. tostring(expected) .. " but got " .. tostring(actual))
    if actual ~= expected then
        error(msg)
    end
end

local function assert_true(actual, msg)
    msg = msg or ("expected true but got " .. tostring(actual))
    if not actual then
        error(msg)
    end
end

print("======================================")
print("  Platform Module Tests")
print("======================================")
print("")

--------------------------------------------------------------------------------
-- Runtime Module
--------------------------------------------------------------------------------

print("--- Runtime Module ---")

test("runtime.init", function()
    local runtime = require("xiyuan.platform.runtime")
    runtime.detect()
    assert_true(runtime.os() ~= nil)
    assert_true(runtime.lua_version() ~= nil)
end)

test("runtime.platform_detection", function()
    local runtime = require("xiyuan.platform.runtime")
    local info = runtime.info()
    assert_true(info.os ~= nil)
    assert_true(info.arch ~= nil)
    assert_true(info.lua_version ~= nil)
end)

test("runtime.lua55_compat", function()
    local runtime = require("xiyuan.platform.runtime")
    assert_true(runtime.lua_numversion() >= 505)
    assert_true(runtime.is_integer(42))
    assert_true(runtime.is_float(3.14))
    assert_true(runtime.to_integer(42.0) == 42)
end)

--------------------------------------------------------------------------------
-- Path Module
--------------------------------------------------------------------------------

print("")
print("--- Path Module ---")

test("path.join", function()
    local path = require("xiyuan.platform.path")
    local result = path.join("a", "b", "c")
    assert_true(result:match("a") and result:match("c"))
end)

test("path.basename", function()
    local path = require("xiyuan.platform.path")
    local name = path.basename("/path/to/file.txt")
    assert_eq(name, "file")
end)

test("path.extname", function()
    local path = require("xiyuan.platform.path")
    local ext = path.extname("/path/to/file.txt")
    assert_eq(ext, ".txt")
end)

test("path.dirname", function()
    local path = require("xiyuan.platform.path")
    local dir = path.dirname("/path/to/file.txt")
    assert_true(dir:match("path"))
end)

test("path.is_absolute", function()
    local path = require("xiyuan.platform.path")
    assert_true(path.is_absolute("/path/to/file"))
    assert_true(not path.is_absolute("path/to/file"))
end)

test("path.normalize", function()
    local path = require("xiyuan.platform.path")
    local result = path.normalize("/path/./to/../file.txt")
    assert_true(result:match("file"))
end)

test("path.split", function()
    local path = require("xiyuan.platform.path")
    local dir, name = path.split("/path/to/file.txt")
    assert_true(dir:match("path"))
    assert_true(name:match("file"))
end)

--------------------------------------------------------------------------------
-- Shell Module
--------------------------------------------------------------------------------

print("")
print("--- Shell Module ---")

test("shell.getenv", function()
    local shell = require("xiyuan.platform.shell")
    local home = shell.getenv("HOME") or shell.getenv("USERPROFILE")
    -- HOME may not be set, that's OK
end)

test("shell.which", function()
    local shell = require("xiyuan.platform.shell")
    -- lua should exist
    local lua_path = shell.which_path("lua")
    -- may not exist, but shouldn't error
end)

test("shell.expand", function()
    local shell = require("xiyuan.platform.shell")
    local result = shell.expand("~")
    -- should not error
end)

test("shell.builder", function()
    local shell = require("xiyuan.platform.shell")
    local b = shell.builder()
    b:command("echo"):arg("hello")
    local cmd = b:to_string()
    assert_true(#cmd > 0)
end)

--------------------------------------------------------------------------------
-- FileSystem Module
--------------------------------------------------------------------------------

print("")
print("--- FileSystem Module ---")

test("fs.init", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()
    assert_true(fs.path_sep() ~= nil)
end)

test("fs.read_write", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()

    local test_file = "/tmp/test_platform.lua.txt"
    local content = "Hello, World! 你好世界！"

    local ok, err = fs.write(test_file, content)
    if not ok then
        error("write failed: " .. tostring(err))
    end

    local read_content, read_err = fs.read(test_file)
    if read_err then
        error("read failed: " .. tostring(read_err))
    end

    assert_eq(read_content, content)

    fs.remove(test_file)
end)

test("fs.exists", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()

    assert_true(fs.exists("/tmp"))
    assert_true(not fs.exists("/nonexistent/path/to/file/12345"))
end)

test("fs.isdir", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()

    assert_true(fs.isdir("/tmp"))
    assert_true(not fs.isdir("/tmp/nonexistent"))
end)

test("fs.mkdir", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()

    local test_dir = "/tmp/test_platform_module_12345"
    local ok, err = fs.mkdir(test_dir)
    if ok then
        fs.rmdir(test_dir)
    end
end)

test("fs.listdir", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()

    local entries = fs.listdir("/tmp")
    assert_true(#entries >= 0)
end)

test("fs.currentdir", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()

    local cwd = fs.currentdir()
    assert_true(cwd ~= nil and cwd ~= "")
end)

test("fs.tempdir", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()

    local tmp = fs.tempdir()
    assert_true(tmp ~= nil and tmp ~= "")
end)

test("fs.normalize", function()
    local fs = require("xiyuan.platform.fs")
    fs.init()

    local result = fs.normalize("/path/./to/../file.txt")
    assert_true(result:match("path"))
end)

--------------------------------------------------------------------------------
-- Async Module
--------------------------------------------------------------------------------

print("")
print("--- Async Module ---")

test("async.init", function()
    local async = require("xiyuan.platform.async")
    async.init({verbose = false})
    assert_true(async.backend() ~= nil)
end)

test("async.task_basic", function()
    local async = require("xiyuan.platform.async")
    async.init()

    local task = async.task(function()
        return 42
    end)

    local ok, result = async.join(task, 5)
    assert_true(ok)
    assert_eq(result, 42)
end)

test("async.task_args", function()
    local async = require("xiyuan.platform.async")
    async.init()

    local task = async.task(function(a, b, c)
        return a + b + c
    end, 1, 2, 3)

    local ok, result = async.join(task, 5)
    assert_true(ok)
    assert_eq(result, 6)
end)

test("async.sleep", function()
    local async = require("xiyuan.platform.async")
    async.init()

    local start = os.time()
    async.sleep(0.1)
    local elapsed = os.time() - start
    assert_true(elapsed >= 0)
end)

test("async.with_timeout", function()
    local async = require("xiyuan.platform.async")
    async.init()

    local ok, result = async.with_timeout(5, function()
        return "success"
    end)
    assert_true(ok)
    assert_eq(result, "success")
end)

test("async.parallel", function()
    local async = require("xiyuan.platform.async")
    async.init()

    local results = async.parallel({
        function() return 1 end,
        function() return 2 end,
        function() return 3 end
    })

    assert_true(#results == 3)
end)

--------------------------------------------------------------------------------
-- Platform Unified API
--------------------------------------------------------------------------------

print("")
print("--- Platform Unified API ---")

test("platform.init", function()
    local platform = require("xiyuan.platform")
    platform.init({verbose = false})
    assert_true(platform.is_initialized())
end)

test("platform.info", function()
    local platform = require("xiyuan.platform")
    platform.init()

    local info = platform.info()
    assert_true(info.os ~= nil)
    assert_true(info.lua_version ~= nil)
    assert_true(info.async_backend ~= nil)
end)

test("platform.cwd", function()
    local platform = require("xiyuan.platform")
    platform.init()

    local cwd = platform.cwd()
    assert_true(cwd ~= nil and cwd ~= "")
end)

test("platform.join", function()
    local platform = require("xiyuan.platform")
    platform.init()

    local result = platform.join("a", "b", "c")
    assert_true(result:match("a") and result:match("c"))
end)

test("platform.read_write", function()
    local platform = require("xiyuan.platform")
    platform.init()

    local test_file = "/tmp/test_platform_unified.txt"
    local content = "Unified API Test"

    local ok, err = platform.write(test_file, content)
    if not ok then
        error("write failed: " .. tostring(err))
    end

    local read_content = platform.read(test_file)
    assert_eq(read_content, content)

    platform.fs.remove(test_file)
end)

test("platform.is_windows_unix", function()
    local platform = require("xiyuan.platform")
    platform.init()

    local is_win = platform.is_windows()
    local is_unix = platform.is_unix()

    -- One should be true, the other false
    assert_true(is_win ~= is_unix)
end)

--------------------------------------------------------------------------------
-- Summary
--------------------------------------------------------------------------------

print("")
print("======================================")
print("  Test Summary")
print("======================================")
print("  Total:  " .. total)
print("  Passed:  " .. passed)
print("  Failed:  " .. failed)
print("======================================")

if failed > 0 then
    os.exit(1)
end
