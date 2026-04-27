--[[
    XiYuan Mail - Connection Test Module
    汐源Lua邮箱 - 连接测试模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    This module provides IMAP/POP3/SMTP connection test functionality,
    used to verify if email configuration is correct.
    本模块提供 IMAP/POP3/SMTP 连接的测试功能，
    用于验证邮箱配置是否正确。
]]
local _M = {}
-- Error codes module / 错误码模块
local error_codes = require("xiyuan.core.error_codes")
-- 引用网络模块
local net = nil
--[[
    初始化网络模块
]]
local function init_net()
    if not net then
        pcall(function()
            net = require("xiyuan.core.net")
            if not net then
                net = require("xiyuan.core.net")
            end
        end)
    end
    return net ~= nil
end
--[[
    检查服务器地址是否有效

    @param host string 服务器地址
    @param err_prefix string 错误前缀
    @return boolean, string 是否有效及错误信息
]]
local function check_server(host, err_prefix)
    if not host or host == "" then
        -- CONN_001: Server address is empty / 服务器地址为空
        return false, error_codes.new("CONN_001", (err_prefix or "服务器") .. " 地址不能为空")
    end
    return true, nil
end
--[[
    测试 IMAP 连接

    @param config table 配置表，支持两种格式:
           1. 完整配置: { imap = { server, port, ssl }, smtp = {...} }
           2. 简化配置: { server, port, ssl }
    @param timeout number 超时时间(秒)
    @return boolean, string 测试结果、错误信息
]]
function _M.test_imap(config, timeout)
    local data = config.data or config

    -- 获取 IMAP 配置
    local host, port, use_ssl
    if data.imap then
        host = data.imap.server
        port = data.imap.port
        use_ssl = data.imap.ssl
    else
        host = data.server
        port = data.port
        use_ssl = data.ssl
    end

    -- 参数检查
    local ok, err = check_server(host, "IMAP")
    if not ok then
        return false, err
    end

    -- 使用 pcall 保护测试流程
    local test_ok, result = pcall(function()
        if not init_net() then
            -- CONN_002: Network module unavailable / 网络模块不可用
            return false, error_codes.new("CONN_002", "网络模块不可用")
        end

        -- 建立连接
        local conn, conn_err = net.connect(host, port or 993, use_ssl, timeout or 10)
        if not conn then
            -- CONN_001: Failed to connect to server / 无法连接到服务器
            return false, error_codes.new("CONN_001", conn_err or "无法连接到服务器")
        end

        -- 读取欢迎信息
        local welcome = net.read_line(conn)
        if not welcome or not welcome:match("^%* OK") then
            net.close(conn)
            -- CONN_003: Server response abnormal / 服务器响应异常
            return false, error_codes.new("CONN_003", "服务器响应异常: " .. (welcome or "无响应"))
        end

        -- 发送 CAPABILITY 命令
        net.send(conn, "a001 CAPABILITY\r\n")

        -- 读取响应
        local success = false
        local last_response = ""

        while true do
            local line = net.read_line(conn)
            if not line then
                break
            end
            last_response = line

            if line:match("^a001 OK") then
                success = true
                break
            end
            if line:match("^a001 BAD") or line:match("^a001 NO") then
                break
            end
        end

        net.close(conn)

        if success then
            return true, "IMAP 连接测试成功"
        else
            -- CONN_003: IMAP response abnormal / IMAP响应异常
            return false, error_codes.new("CONN_003", "IMAP 响应异常: " .. (last_response or "无响应"))
        end
    end)

    if not test_ok then
        -- CONN_004: IMAP test exception / IMAP测试异常
        return false, error_codes.new("CONN_004", "IMAP 测试异常: " .. tostring(result))
    end

    return result
end
--[[
    测试 POP3 连接

    @param config table 配置表
    @param timeout number 超时时间(秒)
    @return boolean, string 测试结果、错误信息
]]
function _M.test_pop3(config, timeout)
    local data = config.data or config

    -- 获取 POP3 配置
    local host, port, use_ssl
    if data.pop3 then
        host = data.pop3.server
        port = data.pop3.port
        use_ssl = data.pop3.ssl
    else
        host = data.server
        port = data.port
        use_ssl = data.ssl
    end

    -- 参数检查
    local ok, err = check_server(host, "POP3")
    if not ok then
        return false, err
    end

    local test_ok, result = pcall(function()
        if not init_net() then
            -- CONN_002: Network module unavailable / 网络模块不可用
            return false, error_codes.new("CONN_002", "网络模块不可用")
        end

        local conn, conn_err = net.connect(host, port or 995, use_ssl, timeout or 10)
        if not conn then
            -- CONN_001: Failed to connect to POP3 server / 无法连接到POP3服务器
            return false, error_codes.new("CONN_001", conn_err or "无法连接到服务器")
        end

        local welcome = net.read_line(conn)
        net.close(conn)

        if welcome and welcome:find("%+OK") then
            return true, "POP3 连接测试成功"
        else
            -- CONN_003: POP3 response abnormal / POP3响应异常
            return false, error_codes.new("CONN_003", "POP3 响应异常: " .. (welcome or "无响应"))
        end
    end)

    if not test_ok then
        -- CONN_005: POP3 test exception / POP3测试异常
        return false, error_codes.new("CONN_005", "POP3 测试异常: " .. tostring(result))
    end

    return result
end
--[[
    测试 SMTP 连接

    @param config table 配置表
    @param timeout number 超时时间(秒)
    @return boolean, string 测试结果、错误信息
]]
function _M.test_smtp(config, timeout)
    local data = config.data or config

    -- 获取 SMTP 配置
    local host, port, use_ssl
    if data.smtp then
        host = data.smtp.server
        port = data.smtp.port
        use_ssl = data.smtp.ssl
    else
        host = data.server
        port = data.port
        use_ssl = data.ssl
    end

    -- 参数检查
    local ok, err = check_server(host, "SMTP")
    if not ok then
        return false, err
    end

    local test_ok, result = pcall(function()
        if not init_net() then
            -- CONN_002: Network module unavailable / 网络模块不可用
            return false, error_codes.new("CONN_002", "网络模块不可用")
        end

        local conn, conn_err = net.connect(host, port or 465, use_ssl, timeout or 10)
        if not conn then
            -- CONN_001: Failed to connect to SMTP server / 无法连接到SMTP服务器
            return false, error_codes.new("CONN_001", conn_err or "无法连接到服务器")
        end

        -- 读取欢迎信息
        local welcome = net.read_line(conn)
        if not welcome or not welcome:match("^220") then
            net.close(conn)
            -- CONN_003: SMTP response abnormal / SMTP响应异常
            return false, error_codes.new("CONN_003", "SMTP 响应异常: " .. (welcome or "无响应"))
        end

        -- 发送 EHLO 命令
        net.send(conn, "EHLO localhost\r\n")

        -- 读取响应
        local success = false
        local last_response = ""

        while true do
            local line = net.read_line(conn)
            if not line then
                break
            end
            last_response = line

            if line:match("^250 ") then
                success = true
                break
            end
            if line:match("^[45]%d%d ") then
                break
            end
        end

        -- 发送 QUIT
        net.send(conn, "QUIT\r\n")
        net.close(conn)

        if success then
            return true, "SMTP 连接测试成功"
        else
            -- CONN_003: SMTP response abnormal / SMTP响应异常
            return false, error_codes.new("CONN_003", "SMTP 响应异常: " .. (last_response or "无响应"))
        end
    end)

    if not test_ok then
        -- CONN_006: SMTP test exception / SMTP测试异常
        return false, error_codes.new("CONN_006", "SMTP 测试异常: " .. tostring(result))
    end

    return result
end
--[[
    测试所有协议连接 (IMAP, POP3, SMTP)

    @param config table 完整配置表
    @param timeout number 超时时间(秒)
    @return table 测试结果汇总
]]
function _M.test_all(config, timeout)
    local results = {
        imap = { success = false, message = "" },
        pop3 = { success = false, message = "" },
        smtp = { success = false, message = "" }
    }

    -- 测试 IMAP
    if config.imap then
        results.imap.success, results.imap.message = _M.test_imap(config, timeout)
    else
        results.imap.message = "未配置 IMAP"
    end

    -- 测试 POP3
    if config.pop3 then
        results.pop3.success, results.pop3.message = _M.test_pop3(config, timeout)
    else
        results.pop3.message = "未配置 POP3"
    end

    -- 测试 SMTP
    if config.smtp then
        results.smtp.success, results.smtp.message = _M.test_smtp(config, timeout)
    else
        results.smtp.message = "未配置 SMTP"
    end

    -- 计算总体结果
    results.all_success = results.imap.success and results.pop3.success and results.smtp.success

    return results
end
--[[
    打印测试结果

    @param results table 测试结果
]]
function _M.print_results(results)
    print("")
    print("========================================")
    print("  连接测试结果")
    print("========================================")
    print("")

    print("IMAP: " .. (results.imap.success and "✓ 成功" or "✗ 失败"))
    print("  " .. results.imap.message)
    print("")

    print("POP3: " .. (results.pop3.success and "✓ 成功" or "✗ 失败"))
    print("  " .. results.pop3.message)
    print("")

    print("SMTP: " .. (results.smtp.success and "✓ 成功" or "✗ 失败"))
    print("  " .. results.smtp.message)
    print("")

    print("----------------------------------------")
    if results.all_success then
        print("  总体状态: ✓ 所有连接正常")
    else
        print("  总体状态: ✗ 部分连接失败")
    end
    print("========================================")
end
return _M
