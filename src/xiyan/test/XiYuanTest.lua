-- XiYuanTest.lua — 测试框架垫片
-- V3.5.2: 从原 src/xiyan/test/ 迁移，纯 Lua 实现，不依赖 ext.*

local XiYuanTest = {}
XiYuanTest.__index = XiYuanTest

function XiYuanTest.new(opts)
    local self = setmetatable({}, XiYuanTest)
    self.verbose = opts and opts.verbose or false
    self.suites = {}
    self.results = { passed = 0, failed = 0, skipped = 0, errors = {} }
    return self
end

function XiYuanTest:suite(name, fn)
    table.insert(self.suites, { name = name, fn = fn })
end

function XiYuanTest:test(name, fn)
    table.insert(self.suites, { name = name, fn = fn, single = true })
end

function XiYuanTest:run()
    local start = os.clock()
    for _, suite in ipairs(self.suites) do
        if self.verbose then
            print("  [RUN] " .. suite.name)
        end
        local ok, err = xpcall(suite.fn, function(e) return debug.traceback(e, 2) end, self)
        if ok then
            self.results.passed = self.results.passed + 1
            if self.verbose then
                print("  [OK]  " .. suite.name)
            end
        else
            self.results.failed = self.results.failed + 1
            table.insert(self.results.errors, { name = suite.name, error = tostring(err) })
            print("  [FAIL] " .. suite.name .. ": " .. tostring(err))
        end
    end
    self.results.duration = os.clock() - start
    self.results.success = self.results.failed == 0
    return self.results
end

-- 断言方法
function XiYuanTest:assert_true(val, msg)
    if not val then
        error(msg or "expected true, got " .. tostring(val), 2)
    end
end

function XiYuanTest:assert_false(val, msg)
    if val then
        error(msg or "expected false, got " .. tostring(val), 2)
    end
end

function XiYuanTest:assert_eq(a, b, msg)
    if a ~= b then
        error(msg or string.format("expected %q, got %q", tostring(b), tostring(a)), 2)
    end
end

function XiYuanTest:assert_ne(a, b, msg)
    if a == b then
        error(msg or string.format("expected != %q", tostring(a)), 2)
    end
end

function XiYuanTest:assert_nil(val, msg)
    if val ~= nil then
        error(msg or string.format("expected nil, got %q", tostring(val)), 2)
    end
end

function XiYuanTest:assert_not_nil(val, msg)
    if val == nil then
        error(msg or "expected non-nil value", 2)
    end
end

function XiYuanTest:assert_type(val, t, msg)
    if type(val) ~= t then
        error(msg or string.format("expected type %s, got %s", t, type(val)), 2)
    end
end

function XiYuanTest:assert_contains(str, sub, msg)
    if type(str) ~= "string" or not str:find(sub, 1, true) then
        error(msg or string.format("expected to contain %q", sub), 2)
    end
end

-- 便捷全局函数
function XiYuanTest:assert_error(fn, msg)
    local ok = pcall(fn)
    if ok then
        error(msg or "expected error, but none was raised", 2)
    end
end

-- 兼容旧版 env.assert_* 接口 (tests/compat.lua 使用 env.assert_true 等)
XiYuanTest.assert_true = XiYuanTest.assert_true
XiYuanTest.assert_false = XiYuanTest.assert_false
XiYuanTest.assert_eq = XiYuanTest.assert_eq

return XiYuanTest
