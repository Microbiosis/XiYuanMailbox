--[[
    POP3 Client Module
    POP3 客户端模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Implements POP3 protocol, supports email receiving
    实现 POP3 协议，支持邮件接收
]]
local _M = {}
-- Error codes module / 错误码模块
local error_codes = require("xiyuan.core.error_codes")
-- 依赖模块
local net = nil
local ssl = nil
local config = nil
-- 连接状态
local socket = nil
local is_connected = false
-- POP3 响应码
local pop3_codes = {
    OK = "+OK",
    ERR = "-ERR"
}
--[[
    初始化 POP3 模块
    @param pop3_config table POP3 配置
]]
function _M.init(pop3_config)
    net = require("xiyuan.core.net")
    ssl = require("xiyuan.core.ssl")
    require("xiyuan.core.config.config")

    if pop3_config then
        for k, v in pairs(pop3_config) do
            config.set(k, v)
        end
    end
end
--[[
    连接到 POP3 服务器
    @return boolean 是否成功
]]
function _M.connect()
    local host = config.get("pop3_host")
    local port = config.get("pop3_port")
    local use_ssl = config.get("pop3_ssl")
    local timeout = config.get("pop3_timeout") or 30

    socket = net.create_connection(host, port, timeout)

    if not socket then
        -- POP3_001: Failed to establish connection / 无法建立连接
        return false, error_codes.new("POP3_001", "无法建立连接")
    end

    -- 读取服务器问候
    local response, err = net.read_line(socket)
    if not response then
        net.close(socket)
        socket = nil
        -- POP3_002: Failed to read server response / 读取服务器响应失败
        return false, error_codes.new("POP3_002", "读取服务器响应失败: " .. tostring(err))
    end

    if not response:find("^" .. pop3_codes.OK) then
        net.close(socket)
        socket = nil
        -- POP3_003: Server response abnormal / 服务器响应异常
        return false, error_codes.new("POP3_003", "服务器响应异常: " .. response)
    end

    -- SSL/TLS 加密
    if use_ssl then
        local ssl_ok, ssl_err = ssl.wrap_socket(socket, host)
        if not ssl_ok then
            net.close(socket)
            socket = nil
            -- POP3_004: SSL encryption failed / SSL加密失败
            return false, error_codes.new("POP3_004", "SSL 加密失败: " .. tostring(ssl_err))
        end
    end

    is_connected = true
    return true
end
--[[
    断开连接
]]
function _M.disconnect()
    if socket then
        pcall(function()
            _M.send_command("QUIT")
        end)
        net.close(socket)
        socket = nil
    end
    is_connected = false
end
--[[
    发送 POP3 命令
    @param command string 命令字符串
    @param multiline boolean 是否多行响应
    @return boolean 是否成功
    @return string 响应内容
]]
function _M.send_command(command, multiline)
    if not is_connected then
        -- POP3_005: Not connected to server / 未连接服务器
        return false, error_codes.new("POP3_005", "未连接服务器")
    end

    local cmd = command .. "\r\n"
    local success, err = net.write(socket, cmd)
    if not success then
        -- POP3_006: Failed to send command / 发送命令失败
        return false, error_codes.new("POP3_006", "发送命令失败: " .. tostring(err))
    end

    if multiline then
        -- 多行响应
        local lines = {}
        while true do
            local line, read_err = net.read_line(socket)
            if not line then
                -- POP3_007: Failed to read response / 读取响应失败
                return false, error_codes.new("POP3_007", "读取响应失败: " .. tostring(read_err))
            end

            if line == "." then
                break
            end

            -- 去除结束标记
            line = line:gsub("^%.", "")
            table.insert(lines, line)
        end

        return true, lines
    else
        -- 单行响应
        local response, resp_err = net.read_line(socket)
        if not response then
            -- POP3_007: Failed to read response / 读取响应失败
            return false, error_codes.new("POP3_007", "读取响应失败: " .. tostring(resp_err))
        end

        local ok = response:find("^" .. pop3_codes.OK) ~= nil
        return ok, response
    end
end
--[[
    用户认证
    @param username string 用户名
    @param password string 密码
    @return boolean 是否成功
]]
function _M.user(username)
    local user = username or config.get("username")

    if not user then
        -- POP3_008: Missing username / 缺少用户名
        return false, error_codes.new("POP3_008", "缺少用户名")
    end

    return _M.send_command("USER " .. user)
end
--[[
    密码认证
    @param password string 密码
    @return boolean 是否成功
]]
function _M.pass(password)
    local pass = password or config.get("password")

    if not pass then
        -- POP3_009: Missing password / 缺少密码
        return false, error_codes.new("POP3_009", "缺少密码")
    end

    return _M.send_command("PASS " .. pass)
end
--[[
    登录 (USER + PASS)
    @param username string 用户名
    @param password string 密码
    @return boolean 是否成功
]]
function _M.login(username, password)
    local user = username or config.get("username")
    local pass = password or config.get("password")

    if not user or not pass then
        -- POP3_010: Missing authentication information / 缺少认证信息
        return false, error_codes.new("POP3_010", "缺少认证信息")
    end

    local success, err = _M.user(user)
    if not success then
        return false, "USER 命令失败: " .. tostring(err)
    end

    success, err = _M.pass(pass)
    if not success then
        return false, "PASS 命令失败: " .. tostring(err)
    end

    return true
end
--[[
    获取邮件统计信息
    @return number 邮件数量
    @return number 邮件总大小
]]
function _M.stat()
    local success, response = _M.send_command("STAT")

    if not success then
        return 0, 0
    end

    local count, size = response:match("^" .. pop3_codes.OK .. " (%d+) (%d+)")
    return tonumber(count) or 0, tonumber(size) or 0
end
--[[
    获取邮件列表
    @return table 邮件列表
]]
function _M.list()
    local success, lines = _M.send_command("LIST", true)

    if not success then
        return {}
    end

    local messages = {}
    for _, line in ipairs(lines) do
        local num, size = line:match("(%d+) (%d+)")
        if num then
            table.insert(messages, {
                number = tonumber(num),
                size = tonumber(size)
            })
        end
    end

    return messages
end
--[[
    获取单个邮件列表项
    @param num number 邮件编号
    @return number 邮件大小
]]
function _M.list_one(num)
    local success, response = _M.send_command("LIST " .. num)

    if not success then
        return nil
    end

    local size = response:match("^" .. pop3_codes.OK .. " %d+ (%d+)")
    return tonumber(size)
end
--[[
    获取邮件内容
    @param num number 邮件编号
    @return string 邮件内容
]]
function _M.retr(num)
    local success, lines = _M.send_command("RETR " .. num, true)

    if not success then
        return nil
    end

    return table.concat(lines, "\r\n")
end
--[[
    获取邮件的前 N 行
    @param num number 邮件编号
    @param lines number 行数
    @return string 邮件内容
]]
function _M.top(num, lines)
    lines = lines or 10

    local success, response = _M.send_command("TOP " .. num .. " " .. lines, true)

    if not success then
        return nil
    end

    return table.concat(response, "\r\n")
end
--[[
    删除邮件
    @param num number 邮件编号
    @return boolean 是否成功
]]
function _M.dele(num)
    return _M.send_command("DELE " .. num)
end
--[[
    重置删除标记
    @return boolean 是否成功
]]
function _M.rset()
    return _M.send_command("RSET")
end
--[[
    获取唯一ID列表
    @return table UID 列表
]]
function _M.uidl()
    local success, lines = _M.send_command("UIDL", true)

    if not success then
        return {}
    end

    local uids = {}
    for _, line in ipairs(lines) do
        local num, uid = line:match("(%d+) (.+)")
        if num then
            uids[tonumber(num)] = uid
        end
    end

    return uids
end
--[[
    获取单个邮件的 UID
    @param num number 邮件编号
    @return string UID
]]
function _M.uidl_one(num)
    local success, response = _M.send_command("UIDL " .. num)

    if not success then
        return nil
    end

    local uid = response:match("^" .. pop3_codes.OK .. " %d+ (.+)")
    return uid
 end
--[[
    检查连接状态
    @return boolean 是否已连接
]]
function _M.is_connected()
    return is_connected
end
--[[
    保持连接活跃 (noop)
    @return boolean 是否成功
]]
function _M.noop()
    return _M.send_command("NOOP")
end
return _M
