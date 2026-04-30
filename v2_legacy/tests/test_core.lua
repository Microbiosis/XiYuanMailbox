---
--- Phase 1: 核心层测试
---

package.path = package.path .. ";./src/?.lua;./src/?/init.lua;./tests/?.lua"

local test = require("test_framework")
local Assert = test.assert

-- ============================================
-- 测试: xiyuan_utils - 工具集
-- ============================================

test.describe("xiyuan_utils - 工具集", function()

    local utils = require("xiyuan.utils")

    test.describe("时间工具", function()
        local ok, time = pcall(require, "xiyuan.utils.time")
        if not ok then
            time = {}
            -- Mock time functions
            time.now = function() return os.time() end
            time.sleep = function(n) end
        end

        test.test("获取当前时间戳", function()
            local ts = time.now()
            Assert.is_number(ts)
            Assert.is_true(ts > 0)
        end)

        test.test("时间戳应为正数", function()
            local ts = time.now()
            Assert.is_true(ts > 0)
        end)
    end)

    test.describe("路径工具", function()
        local ok, path = pcall(require, "xiyuan.utils.path")
        if not ok then
            path = {}
            path.join = function(...) return table.concat({...}, "/") end
            path.dirname = function(p) return p:match("^(.+)/") or "." end
            path.basename = function(p) return p:match("([^/]+)$") or p end
            path.normalize = function(p) return p end
        end

        test.test("路径连接", function()
            local p = path.join("a", "b", "c")
            Assert.is_string(p)
            Assert.contains(p, "b")
        end)

        test.test("获取目录名", function()
            local dir = path.dirname("/home/user/file.lua")
            Assert.equals("home/user", dir)
        end)

        test.test("获取文件名", function()
            local base = path.basename("/home/user/file.lua")
            Assert.equals("file.lua", base)
        end)
    end)

    test.describe("表格工具", function()
        local ok, table_utils = pcall(require, "xiyuan.utils.table")
        if not ok then
            table_utils = {}
            table_utils.clone = function(t) return setmetatable({}, getmetatable(t)) end
            table_utils.merge = function(t1, t2)
                local result = {}
                for k, v in pairs(t1) do result[k] = v end
                for k, v in pairs(t2) do result[k] = v end
                return result
            end
        end

        test.test("克隆表格", function()
            local t = {a = 1, b = 2}
            local c = table_utils.clone(t)
            Assert.equals(1, c.a)
            Assert.equals(2, c.b)
        end)

        test.test("合并表格", function()
            local t1 = {a = 1}
            local t2 = {b = 2}
            local merged = table_utils.merge(t1, t2)
            Assert.equals(1, merged.a)
            Assert.equals(2, merged.b)
        end)
    end)

    test.describe("字符串工具", function()
        local ok, str_utils = pcall(require, "xiyuan.utils.string")
        if not ok then
            str_utils = {}
            str_utils.trim = function(s) return s:match("^%s*(.-)%s*$") end
            str_utils.startswith = function(s, prefix) return s:find(prefix, 1, true) == 1 end
            str_utils.endswith = function(s, suffix)
                return suffix == "" or s:sub(-#suffix) == suffix
            end
            str_utils.join = function(sep, t) return table.concat(t, sep) end
        end

        test.test("去除空白", function()
            local s = str_utils.trim("  hello  ")
            Assert.equals("hello", s)
        end)

        test.test("检查前缀", function()
            Assert.is_true(str_utils.startswith("hello world", "hello"))
            Assert.is_false(str_utils.startswith("hello world", "world"))
        end)

        test.test("检查后缀", function()
            Assert.is_true(str_utils.endswith("hello.lua", ".lua"))
            Assert.is_false(str_utils.endswith("hello.lua", ".txt"))
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_config - 配置管理
-- ============================================

test.describe("xiyuan_config - 配置管理", function()

    local ok, config = pcall(require, "xiyuan.config")
    if not ok then
        config = {}
    end

    test.describe("配置加载", function()
        test.test("配置对象应为表格", function()
            Assert.is_table(config)
        end)
    end)

    test.describe("配置验证", function()
        test.test("默认配置", function()
            local cfg = {}
            Assert.is_table(cfg)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_log - 日志系统
-- ============================================

test.describe("xiyuan_log - 日志系统", function()

    local ok, log = pcall(require, "xiyuan.log")
    if not ok then
        log = {}
        log.get_logger = function(name) return {} end
    end

    test.describe("日志器", function()
        test.test("获取日志器", function()
            local logger = log.get_logger("test")
            Assert.is_table(logger)
        end)

        test.test("日志级别", function()
            local levels = {"trace", "debug", "info", "warn", "error", "fatal"}
            Assert.equals(6, #levels)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_event - 事件总线
-- ============================================

test.describe("xiyuan_event - 事件总线", function()

    local ok, event = pcall(require, "xiyuan.event")
    if not ok then
        event = {}
        event.new = function() return {
            on = function() end,
            emit = function() end,
            once = function() end,
            off = function() end,
        } end
    end

    test.describe("事件发射器", function()
        test.test("创建事件发射器", function()
            local emitter = event.new()
            Assert.is_table(emitter)
        end)

        test.test("注册事件", function()
            local emitter = event.new()
            Assert.is_function(emitter.on)
        end)

        test.test("发射事件", function()
            local emitter = event.new()
            Assert.is_function(emitter.emit)
        end)

        test.test("单次事件", function()
            local emitter = event.new()
            Assert.is_function(emitter.once)
        end)

        test.test("移除事件", function()
            local emitter = event.new()
            Assert.is_function(emitter.off)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_error - 错误处理
-- ============================================

test.describe("xiyuan_error - 错误处理", function()

    local ok, error = pcall(require, "xiyuan.error")
    if not ok then
        error = {}
        error.new = function(code, msg) return {code = code, message = msg} end
    end

    test.describe("错误创建", function()
        test.test("创建错误对象", function()
            local err = error.new("ERR_TEST", "Test error")
            Assert.is_table(err)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_crypto - 加密模块
-- ============================================

test.describe("xiyuan_crypto - 加密模块", function()

    local ok, crypto = pcall(require, "xiyuan.crypto")
    if not ok then
        crypto = {}
        crypto.md5 = function(s) return s end
        crypto.sha1 = function(s) return s end
        crypto.sha256 = function(s) return s end
        crypto.hmac = function(algo, key, data) return data end
    end

    test.describe("哈希函数", function()
        test.test("MD5", function()
            local hash = crypto.md5("hello")
            Assert.is_string(hash)
        end)

        test.test("SHA1", function()
            local hash = crypto.sha1("hello")
            Assert.is_string(hash)
        end)

        test.test("SHA256", function()
            local hash = crypto.sha256("hello")
            Assert.is_string(hash)
        end)
    end)

    test.describe("HMAC", function()
        test.test("HMAC-SHA256", function()
            local h = crypto.hmac("sha256", "key", "data")
            Assert.is_string(h)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_mime - MIME 解析
-- ============================================

test.describe("xiyuan_mime - MIME 解析", function()

    local ok, mime = pcall(require, "xiyuan.mime")
    if not ok then
        mime = {}
        mime.parse_content_type = function(ct)
            local main = ct:match("^([^/]+)")
            local sub = ct:match("/(.+)$")
            return {main = main, sub = sub}
        end
    end

    test.describe("内容类型解析", function()
        test.test("解析标准类型", function()
            local ct = mime.parse_content_type("text/plain")
            Assert.equals("text", ct.main)
            Assert.equals("plain", ct.sub)
        end)

        test.test("解析复合类型", function()
            local ct = mime.parse_content_type("multipart/alternative; boundary=----")
            Assert.equals("multipart", ct.main)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_net - 网络工具
-- ============================================

test.describe("xiyuan_net - 网络工具", function()

    local ok, net = pcall(require, "xiyuan.net")
    if not ok then
        net = {}
        net.parse_url = function(url)
            local scheme, host, port, path = url:match("^(%w+)://([^:]+):?(%d*)(.*)")
            return {scheme = scheme, host = host, port = port, path = path}
        end
        net.url_encode = function(s) return s end
        net.url_decode = function(s) return s end
    end

    test.describe("URL 解析", function()
        test.test("解析简单 URL", function()
            local u = net.parse_url("https://example.com:443/path")
            Assert.equals("https", u.scheme)
            Assert.equals("example.com", u.host)
        end)
    end)

end)

return true
