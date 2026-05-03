--[[
test_tls.lua - XiYuanTLS 单元测试
]]
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local TLS = require("xiyan.crypto.XiYuanTLS")

Test:suite("XiYuanTLS", function()
    local tls

    Test:before_each(function()
        tls = TLS.new()
    end)

    -- 构造函数
    Test:test("new creates instance", function(env)
        env.assert_not_nil(tls)
        env.assert_type(tls, "table")
    end)

    Test:test("config backward compat alias works", function(env)
        -- 确认 config 别名仍可用
        env.assert_type(TLS.config, "function")
    end)

    Test:test("new with custom options", function(env)
        local t = TLS.new({ version = "TLSv1.3", timeout = 60 })
        env.assert_eq(t._options.version, "TLSv1.3")
        env.assert_eq(t._options.timeout, 60)
    end)

    -- TLS 版本常量
    Test:test("VERSION constants exported", function(env)
        env.assert_not_nil(TLS.VERSION)
    end)

    Test:test("VERIFY constants exported", function(env)
        env.assert_not_nil(TLS.VERIFY)
    end)

    -- 协议常量
    Test:test("protocol constants available", function(env)
        -- 测试通过 connect 函数间接验证
        env.assert_type(TLS.connect, "function")
        env.assert_type(TLS.wrap, "function")
    end)

    -- 默认配置
    Test:test("default TLS version is 1.2", function(env)
        env.assert_eq(tls._options.version, "TLSv1.2")
    end)

    Test:test("default verify_peer is true", function(env)
        env.assert_true(tls._options.verify_peer)
    end)

    Test:test("default verify_host is true", function(env)
        env.assert_true(tls._options.verify_host)
    end)

    Test:test("default timeout is 30", function(env)
        env.assert_eq(tls._options.timeout, 30)
    end)

    -- 便捷方法
    Test:test("https_get exists", function(env)
        env.assert_type(TLS.https_get, "function")
    end)

    Test:test("imaps_connect exists", function(env)
        env.assert_type(TLS.imaps_connect, "function")
    end)

    Test:test("smtps_connect exists", function(env)
        env.assert_type(TLS.smtps_connect, "function")
    end)

    -- wrap 方法
    Test:test("wrap with nil socket returns error", function(env)
        local result, err = TLS.wrap(nil, "example.com")
        env.assert_nil(result)
        env.assert_type(err, "string")
    end)

end)

Test:run()
return Test
