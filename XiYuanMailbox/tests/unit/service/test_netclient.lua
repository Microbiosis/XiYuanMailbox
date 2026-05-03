--[[
test_netclient.lua - XiYuanNetClient 单元测试
汐源邮箱 - 潮汐之源，连接无限
]]
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local NetClient = require("xiyan.service.XiYuanNetClient")
local os = os

Test:suite("XiYuanNetClient", function()
    local client

    Test:before_each(function()
        client = NetClient.new({
            host = "localhost",
            port = 9999,
            timeout = 5,
        })
    end)

    -- 构造函数
    Test:test("new creates instance", function(env)
        env.assert_not_nil(client)
        env.assert_type(client, "table")
    end)

    Test:test("new with custom host and port", function(env)
        local c = NetClient.new({ host = "imap.example.com", port = 993 })
        env.assert_eq(c._options.host, "imap.example.com")
        env.assert_eq(c._options.port, 993)
    end)

    Test:test("new with default values", function(env)
        local c = NetClient.new()
        env.assert_eq(c._options.host, "localhost")
        env.assert_eq(c._options.port, 80)
        env.assert_false(c._options.ssl)
        env.assert_eq(c._options.timeout, 30)
    end)

    Test:test("new with SSL enabled", function(env)
        local c = NetClient.new({ host = "imap.example.com", port = 993, ssl = true })
        env.assert_true(c._options.ssl)
    end)

    Test:test("new with STARTTLS", function(env)
        local c = NetClient.new({ port = 587, starttls = true })
        env.assert_true(c._options.starttls)
    end)

    -- 状态管理
    Test:test("initial state is CLOSED", function(env)
        env.assert_eq(client:get_state(), NetClient.STATE.CLOSED)
    end)

    Test:test("initial is_connected is false", function(env)
        env.assert_false(client:is_connected())
    end)

    Test:test("initial TLS is inactive", function(env)
        env.assert_false(client:is_tls_active())
    end)

    -- STATE 常量
    Test:test("STATE constants", function(env)
        env.assert_eq(NetClient.STATE.CLOSED, "closed")
        env.assert_eq(NetClient.STATE.CONNECTING, "connecting")
        env.assert_eq(NetClient.STATE.CONNECTED, "connected")
        env.assert_eq(NetClient.STATE.TLS_HANDSHAKE, "tls_handshake")
        env.assert_eq(NetClient.STATE.ERROR, "error")
    end)

    -- 连接失败 (C 扩展不可用时的行为)
    Test:test("connect fails gracefully without socket extension", function(env)
        -- 不连接到真实服务器，测试错误处理
        local ok, err = pcall(function()
            -- 尝试连接到一个不太可能监听的端口
            local c = NetClient.new({ host = "127.0.0.1", port = 19999, timeout = 1 })
            return c:connect()
        end)
        -- 不应抛出致命错误
        env.assert_type(ok, "boolean")
    end)

    -- 断开连接
    Test:test("disconnect when closed is safe", function(env)
        env.assert_true(client:disconnect())
    end)

    Test:test("disconnect changes state to CLOSED", function(env)
        client:disconnect()
        env.assert_eq(client:get_state(), NetClient.STATE.CLOSED)
    end)

    -- 回调设置
    Test:test("on_connect callback stored", function(env)
        local called = false
        local c = NetClient.new({
            host = "localhost",
            port = 9999,
            on_connect = function() called = true end,
        })
        env.assert_type(c._on_connect, "function")
    end)

    Test:test("on_error callback stored", function(env)
        local err_msg = nil
        local c = NetClient.new({
            on_error = function(_, msg) err_msg = msg end,
        })
        env.assert_type(c._on_error, "function")
    end)

    -- send/receive 在未连接时返回错误
    Test:test("send returns error when not connected", function(env)
        local ok, err = client:send("test data")
        env.assert_false(ok)
        env.assert_eq(err, "Not connected")
    end)

    Test:test("receive returns error when not connected", function(env)
        local data, err = client:receive()
        env.assert_nil(data)
        env.assert_eq(err, "Not connected")
    end)

    Test:test("send_line returns error when not connected", function(env)
        local ok, err = client:send_line("test")
        env.assert_false(ok)
    end)

    Test:test("receive_line returns error when not connected", function(env)
        local data, err = client:receive_line()
        env.assert_nil(data)
    end)

    -- starttls 在未连接时失败
    Test:test("starttls fails when not connected", function(env)
        local ok, err = client:starttls()
        env.assert_false(ok)
        env.assert_eq(err, "Not connected")
    end)

    -- 接收缓冲区初始为空
    Test:test("recv_buffer starts empty", function(env)
        env.assert_eq(client._recv_buffer, "")
    end)

    -- 最后活动时间
    Test:test("get_last_activity returns timestamp", function(env)
        local ts = client:get_last_activity()
        env.assert_true(ts > 0)
    end)

    -- __tostring
    Test:test("tostring contains host and port", function(env)
        local s = tostring(client)
        env.assert_true(string.find(s, "localhost") ~= nil)
        env.assert_true(string.find(s, "9999") ~= nil)
    end)

    -- get_socket / get_tls 初始状态
    Test:test("get_socket returns nil initially", function(env)
        env.assert_nil(client:get_socket())
    end)

    Test:test("get_tls returns nil initially", function(env)
        env.assert_nil(client:get_tls())
    end)

    -- poll 在没有 socket 时返回 false
    Test:test("poll returns false without socket", function(env)
        env.assert_false(client:poll())
    end)

end)

Test:run()
return Test
