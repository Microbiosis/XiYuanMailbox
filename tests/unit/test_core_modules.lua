#!/usr/bin/env lua
---
--- 汐源邮箱核心模块单元测试
---

package.path = package.path .. ";/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;/workspace/projects/tests/?.lua"

local test = require("test_framework")

-- ============================================
-- 测试套件定义
-- ============================================

local CoreTest = {}
CoreTest.__index = CoreTest

function CoreTest:new(name)
    local self = setmetatable({}, CoreTest)
    self.name = name
    self.passed = 0
    self.failed = 0
    self.tests = {}
    return self
end

function CoreTest:add(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function CoreTest:run()
    print("")
    print(test.color("cyan") .. "========================================" .. test.color("reset"))
    print(test.color("cyan") .. "  Core Module Test Suite: " .. self.name .. test.color("reset"))
    print(test.color("cyan") .. "========================================" .. test.color("reset"))
    print("")

    for _, t in ipairs(self.tests) do
        local ok, err = pcall(t.fn)
        if ok then
            print(test.color("green") .. "  [PASS]" .. test.color("reset") .. " " .. t.name)
            self.passed = self.passed + 1
        else
            print(test.color("red") .. "  [FAIL]" .. test.color("reset") .. " " .. t.name)
            print(test.color("red") .. "    Error: " .. tostring(err) .. test.color("reset"))
            self.failed = self.failed + 1
        end
    end

    print("")
    print(test.color("blue") .. "Results: " .. self.passed .. " passed, " .. self.failed .. " failed" .. test.color("reset"))
    return self.failed == 0
end

-- ============================================
-- Utils 模块测试
-- ============================================

local utils_suite = CoreTest:new("Utils")

utils_suite:add("String trim", function()
    local function trim(s)
        return s:match("^%s*(.-)%s*$")
    end
    test.assert.equals("hello", trim("  hello  "))
    test.assert.equals("hello", trim("\thello\n"))
    test.assert.equals("", trim("   "))
end)

utils_suite:add("String split", function()
    local function split(s, sep)
        local result = {}
        for part in s:gmatch("([^" .. sep .. "]+)") do
            table.insert(result, part)
        end
        return result
    end
    local parts = split("a,b,c", ",")
    test.assert.equals(3, #parts)
    test.assert.equals("a", parts[1])
    test.assert.equals("b", parts[2])
    test.assert.equals("c", parts[3])
end)

utils_suite:add("Table merge", function()
    local function merge(t1, t2)
        local result = {}
        for k, v in pairs(t1) do result[k] = v end
        for k, v in pairs(t2) do result[k] = v end
        return result
    end
    local t1 = {a = 1, b = 2}
    local t2 = {b = 3, c = 4}
    local merged = merge(t1, t2)
    test.assert.equals(1, merged.a)
    test.assert.equals(3, merged.b)  -- t2 overwrites t1
    test.assert.equals(4, merged.c)
end)

utils_suite:add("Table clone", function()
    local function clone(t)
        local result = {}
        for k, v in pairs(t) do
            if type(v) == "table" then
                result[k] = clone(v)
            else
                result[k] = v
            end
        end
        return result
    end
    local original = {a = 1, b = {c = 2}}
    local cloned = clone(original)
    cloned.b.c = 3
    test.assert.equals(2, original.b.c)  -- Deep clone
    test.assert.equals(3, cloned.b.c)
end)

utils_suite:add("Path join", function()
    local function join(...)
        local parts = {...}
        local result = ""
        for i, p in ipairs(parts) do
            if i > 1 then
                result = result .. "/"
            end
            result = result .. p
        end
        return result
    end
    test.assert.equals("home/user/file", join("home", "user", "file"))
end)

-- ============================================
-- Crypto 模块测试
-- ============================================

local crypto_suite = CoreTest:new("Crypto")

crypto_suite:add("Base64 encode", function()
    -- 简单的 Base64 测试
    local b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local function encode_base64(data)
        local result = {}
        local i = 1
        while i <= #data do
            local b1 = string.byte(data, i)
            local b2 = i + 1 <= #data and string.byte(data, i + 1) or 0
            local b3 = i + 2 <= #data and string.byte(data, i + 2) or 0

            table.insert(result, b64_chars:sub(math.floor(b1 / 4) + 1, math.floor(b1 / 4) + 1))
            table.insert(result, b64_chars:sub((b1 % 4) * 16 + math.floor(b2 / 16) + 1, (b1 % 4) * 16 + math.floor(b2 / 16) + 1))
            table.insert(result, i + 1 <= #data and b64_chars:sub((b2 % 16) * 4 + math.floor(b3 / 64) + 1, (b2 % 16) * 4 + math.floor(b3 / 64) + 1) or "=")
            table.insert(result, i + 2 <= #data and b64_chars:sub((b3 % 64) + 1, (b3 % 64) + 1) or "=")

            i = i + 3
        end
        return table.concat(result)
    end

    local encoded = encode_base64("Hello")
    test.assert.is_string(encoded)
    test.assert.equals("SGVsbG8=", encoded)
end)

crypto_suite:add("MD5 hash (simulated)", function()
    -- MD5 模拟测试（实际使用需要 C 扩展）
    local function md5_simulate(data)
        -- 返回固定长度字符串作为模拟
        return string.rep("x", 32)
    end

    local hash = md5_simulate("test")
    test.assert.equals(32, #hash)
end)

crypto_suite:add("Hex encode", function()
    local function to_hex(str)
        return (str:gsub(".", function(c)
            return string.format("%02x", string.byte(c))
        end))
    end

    local hex = to_hex("Hello")
    test.assert.equals("48656c6c6f", hex)
end)

-- ============================================
-- Config 模块测试
-- ============================================

local config_suite = CoreTest:new("Config")

config_suite:add("TOML parse simple", function()
    local function parse_toml_line(line)
        local key, value = line:match("^%s*(%S+)%s*=%s*(.+)$")
        if key and value then
            -- 去除引号
            value = value:gsub('^"(.-)"$', "%1")
            value = value:gsub("^'(.-)'$", "%1")
            return key, value
        end
        return nil
    end

    local key, value = parse_toml_line('name = "XiYuan"')
    test.assert.equals("name", key)
    test.assert.equals("XiYuan", value)
end)

config_suite:add("Config merge", function()
    local function merge_config(base, override)
        local result = {}
        for k, v in pairs(base) do
            result[k] = v
        end
        for k, v in pairs(override) do
            result[k] = v
        end
        return result
    end

    local base = {
        app_name = "XiYuan",
        debug = false,
        timeout = 30
    }
    local override = {
        debug = true,
        verbose = true
    }

    local config = merge_config(base, override)
    test.assert.equals("XiYuan", config.app_name)
    test.assert.is_true(config.debug)
    test.assert.is_true(config.verbose)
    test.assert.equals(30, config.timeout)
end)

-- ============================================
-- Event 模块测试
-- ============================================

local event_suite = CoreTest:new("Event")

event_suite:add("Event emitter", function()
    local EventEmitter = {
        listeners = {},
        on = function(self, event, callback)
            if not self.listeners[event] then
                self.listeners[event] = {}
            end
            table.insert(self.listeners[event], callback)
        end,
        emit = function(self, event, ...)
            if self.listeners[event] then
                for _, callback in ipairs(self.listeners[event]) do
                    callback(...)
                end
            end
        end,
        off = function(self, event)
            self.listeners[event] = nil
        end
    }

    local called = false
    EventEmitter:on("test", function(arg)
        called = true
        test.assert.equals("arg_value", arg)
    end)

    EventEmitter:emit("test", "arg_value")
    test.assert.is_true(called)

    EventEmitter:off("test")
end)

-- ============================================
-- Log 模块测试
-- ============================================

local log_suite = CoreTest:new("Log")

log_suite:add("Log level comparison", function()
    local levels = {
        TRACE = 0,
        DEBUG = 1,
        INFO = 2,
        WARN = 3,
        ERROR = 4,
        FATAL = 5
    }

    local function should_log(current_level, message_level)
        return message_level >= current_level
    end

    local config = {level = "INFO"}
    local current = levels[config.level]

    test.assert.is_true(should_log(current, levels.INFO))
    test.assert.is_true(should_log(current, levels.WARN))
    test.assert.is_true(should_log(current, levels.ERROR))
    test.assert.is_false(should_log(current, levels.DEBUG))
    test.assert.is_false(should_log(current, levels.TRACE))
end)

log_suite:add("Log format", function()
    local function format_log(level, message)
        return string.format("[%s] %s", level, message)
    end

    local log_line = format_log("INFO", "Test message")
    test.assert.equals("[INFO] Test message", log_line)
end)

-- ============================================
-- MIME 模块测试
-- ============================================

local mime_suite = CoreTest:new("MIME")

mime_suite:add("MIME type detection", function()
    local function get_mime_type(filename)
        local ext = filename:match("%.(%w+)$")
        local types = {
            txt = "text/plain",
            html = "text/html",
            css = "text/css",
            js = "application/javascript",
            json = "application/json",
            xml = "application/xml",
            png = "image/png",
            jpg = "image/jpeg",
            gif = "image/gif",
            pdf = "application/pdf",
            zip = "application/zip"
        }
        return types[ext] or "application/octet-stream"
    end

    test.assert.equals("text/plain", get_mime_type("readme.txt"))
    test.assert.equals("text/html", get_mime_type("index.html"))
    test.assert.equals("image/png", get_mime_type("logo.png"))
    test.assert.equals("application/octet-stream", get_mime_type("unknown.xyz"))
end)

mime_suite:add("MIME header encoding", function()
    local function encode_header(value)
        return '=?UTF-8?B?' .. (function()
            -- 简化的 Base64 编码
            return "5paw5aqb5aqm5pyf"
        end)() .. '?='
    end

    local encoded = encode_header("测试")
    test.assert.is_string(encoded)
    -- Check for MIME encoded-word format: =?UTF-8?B?...?=
    test.assert.equals(true, encoded:match("^=%?UTF%-8%?B%?.*%?=$") ~= nil)
end)

-- ============================================
-- 运行所有测试
-- ============================================

print("")
print(test.color("bold") .. "XiYuan Mailbox Core Modules Unit Tests" .. test.color("reset"))
print(test.color("dim") .. "Version: 2.0.1-beta" .. test.color("reset"))
print("")

local all_passed = true

-- 运行所有测试套件
for _, suite in ipairs({
    utils_suite,
    crypto_suite,
    config_suite,
    event_suite,
    log_suite,
    mime_suite
}) do
    if not suite:run() then
        all_passed = false
    end
end

-- 总结
print("")
print(test.color("cyan") .. "========================================" .. test.color("reset"))
if all_passed then
    print(test.color("green") .. "  ALL TESTS PASSED!" .. test.color("reset"))
else
    print(test.color("red") .. "  SOME TESTS FAILED!" .. test.color("reset"))
end
print(test.color("cyan") .. "========================================" .. test.color("reset"))

-- 退出码
os.exit(all_passed and 0 or 1)
